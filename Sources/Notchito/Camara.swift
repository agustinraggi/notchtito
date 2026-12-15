import AppKit
import AVFoundation
import SwiftUI

enum AccesoCamara {
	case sinPedir
	case concedido
	case denegado
}

final class ControlCamara: NSObject, ObservableObject, AVCapturePhotoCaptureDelegate {
	@Published private(set) var acceso: AccesoCamara = .sinPedir
	@Published private(set) var activa = false
	@Published private(set) var sinCamara = false
	@Published private(set) var cuentaRegresiva: Int?
	@Published private(set) var destello = false
	@Published private(set) var ultimaFoto: URL?
	@Published private(set) var miniatura: NSImage?
	@Published var temporizador: Bool { didSet { UserDefaults.standard.set(temporizador, forKey: "camaraTemporizador") } }
	@Published var espejo: Bool { didSet { UserDefaults.standard.set(espejo, forKey: "camaraEspejo") } }

	let sesion = AVCaptureSession()
	var alGuardar: ((URL) -> Void)?
	private let salida = AVCapturePhotoOutput()
	private let cola = DispatchQueue(label: "notchito.camara", qos: .userInitiated)
	private var configurada = false
	private var quiereEncendida = false
	private var espejoPorFoto: [Int64: Bool] = [:]
	private let cerrojoEspejo = NSLock()
	private var turnoCuenta = 0

	var ocupada: Bool { cuentaRegresiva != nil }

	let carpeta: URL = {
		let imagenes = FileManager.default.urls(for: .picturesDirectory, in: .userDomainMask)[0]
		return imagenes.appendingPathComponent("Notchito", isDirectory: true)
	}()

	override init() {
		temporizador = UserDefaults.standard.object(forKey: "camaraTemporizador") as? Bool ?? false
		espejo = UserDefaults.standard.object(forKey: "camaraEspejo") as? Bool ?? true
		super.init()
		actualizarAcceso()
	}

	func encender() {
		actualizarAcceso()
		guard acceso == .concedido else { return }
		cola.async { [weak self] in
			guard let self else { return }
			self.quiereEncendida = true
			if !self.configurada { self.configurar() }
			guard self.configurada else { return }
			if !self.sesion.isRunning { self.sesion.startRunning() }
			DispatchQueue.main.async { self.activa = self.sesion.isRunning }
		}
	}

	func apagar() {
		turnoCuenta += 1
		cuentaRegresiva = nil
		activa = false
		cola.async { [weak self] in
			guard let self else { return }
			self.quiereEncendida = false
			guard self.sesion.isRunning else { return }
			self.sesion.stopRunning()
		}
	}

	func pedirAcceso() {
		if acceso == .denegado {
			NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")!)
			return
		}
		AVCaptureDevice.requestAccess(for: .video) { [weak self] _ in
			DispatchQueue.main.async {
				self?.actualizarAcceso()
				self?.encender()
			}
		}
	}

	func disparar() {
		guard activa, cuentaRegresiva == nil else { return }
		guard temporizador else {
			capturar()
			return
		}
		turnoCuenta += 1
		contar(3, turno: turnoCuenta)
	}

	func cancelarCuenta() {
		turnoCuenta += 1
		cuentaRegresiva = nil
	}

	func abrirCarpeta() {
		try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
		NSWorkspace.shared.open(carpeta)
	}

	func abrirUltima() {
		guard let ultimaFoto else { return }
		NSWorkspace.shared.open(ultimaFoto)
	}

	private func contar(_ numero: Int, turno: Int) {
		guard turno == turnoCuenta else { return }
		if numero == 0 {
			cuentaRegresiva = nil
			capturar()
			return
		}
		cuentaRegresiva = numero
		NSSound(named: "Tink")?.play()
		DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
			self?.contar(numero - 1, turno: turno)
		}
	}

	private func capturar() {
		destello = true
		NSSound(named: "Pop")?.play()
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in self?.destello = false }
		let espejar = espejo
		cola.async { [weak self] in
			guard let self, self.quiereEncendida, self.sesion.isRunning else { return }
			let ajustes = self.salida.availablePhotoCodecTypes.contains(.jpeg)
				? AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
				: AVCapturePhotoSettings()
			self.cerrojoEspejo.withLock { self.espejoPorFoto[ajustes.uniqueID] = espejar }
			self.salida.capturePhoto(with: ajustes, delegate: self)
		}
	}

	func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
		let espejar = cerrojoEspejo.withLock { espejoPorFoto.removeValue(forKey: photo.resolvedSettings.uniqueID) } ?? true
		guard error == nil, let datos = photo.fileDataRepresentation() else { return }
		let formato = DateFormatter()
		formato.locale = Locale(identifier: "es_AR")
		formato.dateFormat = "yyyy-MM-dd 'a las' HH.mm.ss"
		try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
		let destino = carpeta.appendingPathComponent("Foto \(formato.string(from: Date())).jpg")
		let final = espejar ? (Self.espejar(datos) ?? datos) : datos
		guard (try? final.write(to: destino)) != nil else { return }
		let miniatura = NSImage(data: final).map(Self.reducir)
		DispatchQueue.main.async { [weak self] in
			self?.ultimaFoto = destino
			self?.miniatura = miniatura
			self?.alGuardar?(destino)
		}
	}

	private func configurar() {
		guard let dispositivo = AVCaptureDevice.default(for: .video),
			  let entrada = try? AVCaptureDeviceInput(device: dispositivo) else {
			DispatchQueue.main.async { self.sinCamara = true }
			return
		}
		sesion.beginConfiguration()
		sesion.sessionPreset = .high
		if sesion.canAddInput(entrada) { sesion.addInput(entrada) }
		if sesion.canAddOutput(salida) { sesion.addOutput(salida) }
		sesion.commitConfiguration()
		configurada = true
		DispatchQueue.main.async { self.sinCamara = false }
	}

	private func actualizarAcceso() {
		switch AVCaptureDevice.authorizationStatus(for: .video) {
		case .authorized: acceso = .concedido
		case .notDetermined: acceso = .sinPedir
		default: acceso = .denegado
		}
	}

	private static func espejar(_ datos: Data) -> Data? {
		guard let imagen = NSBitmapImageRep(data: datos), let original = imagen.cgImage else { return nil }
		let ancho = original.width
		let alto = original.height
		guard let contexto = CGContext(
			data: nil, width: ancho, height: alto, bitsPerComponent: 8, bytesPerRow: 0,
			space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
		) else { return nil }
		contexto.translateBy(x: CGFloat(ancho), y: 0)
		contexto.scaleBy(x: -1, y: 1)
		contexto.draw(original, in: CGRect(x: 0, y: 0, width: ancho, height: alto))
		guard let espejada = contexto.makeImage() else { return nil }
		return NSBitmapImageRep(cgImage: espejada).representation(using: .jpeg, properties: [.compressionFactor: 0.92])
	}

	private static func reducir(_ imagen: NSImage) -> NSImage {
		let lado: CGFloat = 160
		let proporcion = imagen.size.width / max(1, imagen.size.height)
		let tamano = NSSize(width: lado * proporcion, height: lado)
		guard let mapa = NSBitmapImageRep(
			bitmapDataPlanes: nil, pixelsWide: Int(tamano.width), pixelsHigh: Int(tamano.height), bitsPerSample: 8,
			samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
		), let contexto = NSGraphicsContext(bitmapImageRep: mapa) else { return imagen }
		NSGraphicsContext.saveGraphicsState()
		NSGraphicsContext.current = contexto
		imagen.draw(in: NSRect(origin: .zero, size: tamano))
		NSGraphicsContext.restoreGraphicsState()
		let reducida = NSImage(size: tamano)
		reducida.addRepresentation(mapa)
		return reducida
	}
}

final class VistaCapaCamara: NSView {
	let capa: AVCaptureVideoPreviewLayer

	init(sesion: AVCaptureSession) {
		capa = AVCaptureVideoPreviewLayer(session: sesion)
		super.init(frame: .zero)
		capa.videoGravity = .resizeAspectFill
		layer = capa
		wantsLayer = true
	}

	required init?(coder: NSCoder) { nil }

	func espejar(_ valor: Bool) {
		guard let conexion = capa.connection, conexion.isVideoMirroringSupported else { return }
		conexion.automaticallyAdjustsVideoMirroring = false
		if conexion.isVideoMirrored != valor { conexion.isVideoMirrored = valor }
	}
}

struct VistaPreviaCamara: NSViewRepresentable {
	let sesion: AVCaptureSession
	let espejo: Bool

	func makeNSView(context: Context) -> VistaCapaCamara { VistaCapaCamara(sesion: sesion) }

	func updateNSView(_ vista: VistaCapaCamara, context: Context) {
		vista.espejar(espejo)
	}
}

struct VistaCamara: View {
	@ObservedObject var camara: ControlCamara
	@ObservedObject var estado: EstadoNotch

	var body: some View {
		if camara.acceso != .concedido {
			mensaje(
				simbolo: "camera.fill",
				titulo: camara.acceso == .denegado ? "Notchito no tiene permiso para usar la cámara" : "Sacá fotos desde el notch",
				boton: camara.acceso == .denegado ? "Abrir Ajustes" : "Permitir cámara"
			) { camara.pedirAcceso() }
		} else if camara.sinCamara {
			mensaje(simbolo: "video.slash", titulo: "No encontré ninguna cámara conectada", boton: nil) {}
		} else {
			HStack(alignment: .center, spacing: 18) {
				visor
				controles
			}
		}
	}

	private var visor: some View {
		ZStack {
			Color(white: 0.08)
			if camara.activa {
				VistaPreviaCamara(sesion: camara.sesion, espejo: camara.espejo)
					.transition(.opacity)
			} else {
				ProgressView()
					.controlSize(.small)
			}
			if let numero = camara.cuentaRegresiva {
				Text("\(numero)")
					.font(.system(size: 64, weight: .bold, design: .rounded))
					.foregroundStyle(.white)
					.shadow(color: .black.opacity(0.6), radius: 8)
					.id(numero)
					.transition(.scale(scale: 1.6).combined(with: .opacity))
			}
			Color.white
				.opacity(camara.destello ? 0.9 : 0)
		}
		.frame(width: 236, height: 177)
		.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
		.overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.white.opacity(0.1)))
		.animation(.spring(response: 0.3, dampingFraction: 0.7), value: camara.cuentaRegresiva)
		.animation(.easeOut(duration: 0.18), value: camara.destello)
		.animation(.easeOut(duration: 0.3), value: camara.activa)
	}

	private var controles: some View {
		HStack(spacing: 18) {
			Button {
				if camara.ocupada { camara.cancelarCuenta() } else { camara.disparar() }
			} label: {
				ZStack {
					Circle()
						.strokeBorder(Color.white, lineWidth: 3.5)
						.frame(width: 64, height: 64)
					Circle()
						.fill(camara.ocupada ? Color(red: 1, green: 0.3, blue: 0.3) : Color.white)
						.frame(width: camara.ocupada ? 26 : 52, height: camara.ocupada ? 26 : 52)
						.clipShape(RoundedRectangle(cornerRadius: camara.ocupada ? 6 : 26, style: .continuous))
				}
				.animation(.spring(response: 0.3, dampingFraction: 0.7), value: camara.ocupada)
				.contentShape(Circle())
			}
			.buttonStyle(.plain)
			.disabled(!camara.activa)
			.opacity(camara.activa ? 1 : 0.4)
			.help(camara.ocupada ? "Cancelar" : "Sacar foto")
			VStack(alignment: .leading, spacing: 8) {
				opcion(simbolo: "timer", texto: "Temporizador 3 s", activa: camara.temporizador) { camara.temporizador.toggle() }
				opcion(simbolo: "arrow.left.and.right.righttriangle.left.righttriangle.right", texto: "Espejo", activa: camara.espejo) { camara.espejo.toggle() }
				Spacer(minLength: 0)
				ultima
			}
			.frame(maxHeight: .infinity, alignment: .top)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}

	@ViewBuilder private var ultima: some View {
		if let miniatura = camara.miniatura, let url = camara.ultimaFoto {
			HStack(spacing: 10) {
				Image(nsImage: miniatura)
					.resizable()
					.aspectRatio(contentMode: .fill)
					.frame(width: 54, height: 40)
					.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
					.onTapGesture { camara.abrirUltima() }
					.onDrag { NSItemProvider(object: url as NSURL) }
					.help("Tocá para abrirla o arrastrala a donde quieras")
				VStack(alignment: .leading, spacing: 2) {
					Text("Guardada en Imágenes")
						.font(.system(size: 11, weight: .semibold))
						.foregroundStyle(.white.opacity(0.85))
					Text("También quedó en la bandeja")
						.font(.system(size: 10))
						.foregroundStyle(.white.opacity(0.45))
					Button(action: camara.abrirCarpeta) {
						Text("Ver todas")
							.font(.system(size: 10.5, weight: .semibold))
							.foregroundStyle(EstadoNotch.verde)
					}
					.buttonStyle(.plain)
				}
			}
			.transition(.move(edge: .bottom).combined(with: .opacity))
		} else {
			Button(action: camara.abrirCarpeta) {
				Label("Ver fotos", systemImage: "photo.on.rectangle")
					.font(.system(size: 11, weight: .medium))
					.foregroundStyle(.white.opacity(0.6))
			}
			.buttonStyle(.plain)
		}
	}

	private func opcion(simbolo: String, texto: String, activa: Bool, accion: @escaping () -> Void) -> some View {
		Button(action: accion) {
			Label(texto, systemImage: simbolo)
				.font(.system(size: 11, weight: .semibold))
				.foregroundStyle(activa ? Color.black : Color.white.opacity(0.75))
				.padding(.horizontal, 10)
				.padding(.vertical, 5)
				.background(Capsule().fill(activa ? EstadoNotch.verde : Color.white.opacity(0.1)))
		}
		.buttonStyle(.plain)
	}

	private func mensaje(simbolo: String, titulo: String, boton: String?, accion: @escaping () -> Void) -> some View {
		VStack(spacing: 10) {
			Spacer()
			Image(systemName: simbolo)
				.font(.system(size: 26))
				.foregroundStyle(EstadoNotch.verde)
			Text(titulo)
				.font(.system(size: 13, weight: .semibold))
				.foregroundStyle(.white.opacity(0.9))
			if let boton {
				BotonTexto(texto: boton, destacado: true, accion: accion)
			}
			Spacer()
		}
		.frame(maxWidth: .infinity)
	}
}
