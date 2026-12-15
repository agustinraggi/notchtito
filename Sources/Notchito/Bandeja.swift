import AppKit
import QuickLookThumbnailing
import SwiftUI
import UniformTypeIdentifiers

final class Bandeja: ObservableObject {
	@Published private(set) var archivos: [URL] = []
	@Published private(set) var miniaturas: [URL: NSImage] = [:]

	private let registro: URL = {
		let carpeta = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
			.appendingPathComponent("Notchito", isDirectory: true)
		try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
		return carpeta.appendingPathComponent("bandeja.json")
	}()

	init() {
		guard let datos = try? Data(contentsOf: registro),
			  let rutas = try? JSONDecoder().decode([String].self, from: datos) else { return }
		archivos = rutas.map { URL(fileURLWithPath: $0) }.filter { FileManager.default.fileExists(atPath: $0.path) }
		archivos.forEach(generarMiniatura)
	}

	func agregar(_ nuevos: [URL]) {
		let limpios = nuevos.map(\.standardizedFileURL).filter { url in !archivos.contains(url) }
		guard !limpios.isEmpty else { return }
		archivos.insert(contentsOf: limpios, at: 0)
		limpios.forEach(generarMiniatura)
		guardar()
	}

	func quitar(_ url: URL) {
		archivos.removeAll { $0 == url }
		miniaturas[url] = nil
		guardar()
	}

	func vaciar() {
		archivos = []
		miniaturas = [:]
		guardar()
	}

	func revisarExistentes() {
		let vivos = archivos.filter { FileManager.default.fileExists(atPath: $0.path) }
		if vivos.count != archivos.count {
			archivos = vivos
			miniaturas = miniaturas.filter { vivos.contains($0.key) }
			guardar()
		}
	}

	func abrir(_ url: URL) { NSWorkspace.shared.open(url) }

	func mostrarEnFinder(_ urls: [URL]) { NSWorkspace.shared.activateFileViewerSelecting(urls) }

	func copiar(_ urls: [URL]) {
		NSPasteboard.general.clearContents()
		NSPasteboard.general.writeObjects(urls as [NSURL])
	}

	func airDrop(_ urls: [URL]) {
		NSSharingService(named: .sendViaAirDrop)?.perform(withItems: urls)
	}

	func icono(_ url: URL) -> NSImage {
		miniaturas[url] ?? NSWorkspace.shared.icon(forFile: url.path)
	}

	private func generarMiniatura(_ url: URL) {
		let pedido = QLThumbnailGenerator.Request(
			fileAt: url,
			size: CGSize(width: 64, height: 64),
			scale: NSScreen.main?.backingScaleFactor ?? 2,
			representationTypes: .thumbnail
		)
		QLThumbnailGenerator.shared.generateBestRepresentation(for: pedido) { [weak self] miniatura, _ in
			guard let imagen = miniatura?.nsImage else { return }
			DispatchQueue.main.async { self?.miniaturas[url] = imagen }
		}
	}

	private func guardar() {
		try? JSONEncoder().encode(archivos.map(\.path)).write(to: registro)
	}
}

struct SoltarArchivos: DropDelegate {
	let estado: EstadoNotch
	let bandeja: Bandeja
	let alSalir: () -> Void

	func validateDrop(info: DropInfo) -> Bool {
		info.hasItemsConforming(to: [.fileURL])
	}

	func dropEntered(info: DropInfo) {
		estado.soltando = true
		if estado.seccion != .atajos { estado.seccion = .bandeja }
	}

	func dropExited(info: DropInfo) {
		estado.soltando = false
		alSalir()
	}

	func dropUpdated(info: DropInfo) -> DropProposal? {
		DropProposal(operation: .copy)
	}

	func performDrop(info: DropInfo) -> Bool {
		estado.soltando = false
		let proveedores = info.itemProviders(for: [.fileURL])
		guard !proveedores.isEmpty else { return false }
		let grupo = DispatchGroup()
		var urls: [URL] = []
		let cerrojo = NSLock()
		for proveedor in proveedores {
			grupo.enter()
			proveedor.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
				defer { grupo.leave() }
				let url: URL?
				if let datos = item as? Data {
					url = URL(dataRepresentation: datos, relativeTo: nil)
				} else {
					url = item as? URL
				}
				guard let url else { return }
				cerrojo.lock()
				urls.append(url)
				cerrojo.unlock()
			}
		}
		grupo.notify(queue: .main) {
			bandeja.agregar(urls)
			estado.reaccionar(.comer)
		}
		return true
	}
}

struct VistaBandeja: View {
	@ObservedObject var bandeja: Bandeja
	@ObservedObject var estado: EstadoNotch

	var body: some View {
		VStack(spacing: 8) {
			if bandeja.archivos.isEmpty {
				zonaVacia
			} else {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 8) {
						ForEach(bandeja.archivos, id: \.self) { url in
							TarjetaArchivo(url: url, bandeja: bandeja, estado: estado)
						}
					}
					.padding(.vertical, 4)
				}
				HStack(spacing: 8) {
					Text(bandeja.archivos.count == 1 ? "1 archivo" : "\(bandeja.archivos.count) archivos")
						.font(.system(size: 11, weight: .medium))
						.foregroundStyle(.white.opacity(0.5))
					Text("Arrastralos a donde quieras")
						.font(.system(size: 11))
						.foregroundStyle(.white.opacity(0.35))
					Spacer()
					BotonTexto(texto: "AirDrop", destacado: false) { bandeja.airDrop(bandeja.archivos) }
					BotonTexto(texto: "Copiar todo", destacado: false) { bandeja.copiar(bandeja.archivos) }
					BotonTexto(texto: "Vaciar", destacado: false) { bandeja.vaciar() }
				}
			}
		}
		.overlay {
			if estado.soltando {
				RoundedRectangle(cornerRadius: 16, style: .continuous)
					.fill(EstadoNotch.verde.opacity(0.12))
					.overlay(
						RoundedRectangle(cornerRadius: 16, style: .continuous)
							.strokeBorder(EstadoNotch.verde, style: StrokeStyle(lineWidth: 2, dash: [7, 5]))
					)
					.overlay(
						Label("Soltá para guardar en la bandeja", systemImage: "tray.and.arrow.down.fill")
							.font(.system(size: 13, weight: .semibold))
							.foregroundStyle(EstadoNotch.verde)
					)
			}
		}
	}

	private var zonaVacia: some View {
		RoundedRectangle(cornerRadius: 16, style: .continuous)
			.strokeBorder(Color.white.opacity(0.18), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
			.overlay(
				VStack(spacing: 8) {
					Image(systemName: "tray.and.arrow.down")
						.font(.system(size: 26, weight: .medium))
						.foregroundStyle(.white.opacity(0.5))
					Text("Arrastrá archivos al notch")
						.font(.system(size: 13, weight: .semibold))
						.foregroundStyle(.white.opacity(0.85))
					Text("Quedan acá mientras cambiás de app o de escritorio, y después los arrastrás a donde quieras.")
						.font(.system(size: 11))
						.foregroundStyle(.white.opacity(0.45))
						.multilineTextAlignment(.center)
						.frame(maxWidth: 360)
				}
			)
	}
}

struct TarjetaArchivo: View {
	let url: URL
	@ObservedObject var bandeja: Bandeja
	@ObservedObject var estado: EstadoNotch

	var body: some View {
		let clave = "archivo-\(url.path)"
		let encima = estado.encima == clave
		VStack(spacing: 5) {
			Image(nsImage: bandeja.icono(url))
				.resizable()
				.aspectRatio(contentMode: .fit)
				.frame(width: 54, height: 54)
				.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
			Text(url.lastPathComponent)
				.font(.system(size: 10, weight: .medium))
				.foregroundStyle(.white.opacity(0.85))
				.lineLimit(2)
				.multilineTextAlignment(.center)
				.frame(height: 26, alignment: .top)
		}
		.frame(width: 88, height: 104)
		.background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.white.opacity(encima ? 0.12 : 0.05)))
		.overlay(alignment: .topTrailing) {
			if encima {
				Button { bandeja.quitar(url) } label: {
					Image(systemName: "xmark.circle.fill")
						.font(.system(size: 14))
						.foregroundStyle(.white.opacity(0.8), .black.opacity(0.6))
				}
				.buttonStyle(.plain)
				.padding(4)
			}
		}
		.contentShape(Rectangle())
		.onTapGesture(count: 2) { bandeja.abrir(url) }
		.onDrag { NSItemProvider(object: url as NSURL) }
		.onHover { valor in
			if valor {
				estado.encima = clave
			} else if estado.encima == clave {
				estado.encima = nil
			}
		}
		.contextMenu {
			Button("Abrir") { bandeja.abrir(url) }
			Button("Mostrar en Finder") { bandeja.mostrarEnFinder([url]) }
			Button("Copiar") { bandeja.copiar([url]) }
			Button("Enviar por AirDrop") { bandeja.airDrop([url]) }
			Divider()
			Button("Quitar de la bandeja") { bandeja.quitar(url) }
		}
		.help(url.path)
	}
}
