import AppKit

enum Reproductor {
	case spotify
	case musica

	var bundle: String { self == .spotify ? "com.spotify.client" : "com.apple.Music" }
	var nombreScript: String { self == .spotify ? "Spotify" : "Music" }
	var nombre: String { self == .spotify ? "Spotify" : "Música" }

	var scriptEstado: String {
		switch self {
		case .spotify:
			return """
			tell application "Spotify"
				set estado to player state as string
				if estado is "stopped" then return {estado}
				set t to current track
				return {estado, id of t, name of t, artist of t, album of t, duration of t, player position}
			end tell
			"""
		case .musica:
			return """
			tell application "Music"
				set estado to player state as string
				if estado is "stopped" then return {estado}
				set t to current track
				return {estado, persistent ID of t, name of t, artist of t, album of t, (duration of t) * 1000, player position}
			end tell
			"""
		}
	}

	var abierto: Bool {
		!NSRunningApplication.runningApplications(withBundleIdentifier: bundle).isEmpty
	}
}

struct Cancion: Equatable {
	let id: String
	let titulo: String
	let artista: String
	let album: String
	let duracion: Double

	var clave: String { id.isEmpty ? [titulo, artista, album].joined(separator: "\n") : id }
}

final class ControlMusica: ObservableObject {
	@Published private(set) var cancion: Cancion?
	@Published private(set) var reproduciendo = false
	@Published private(set) var portada: NSImage?
	@Published private(set) var reproductor: Reproductor?
	private var posicion: Double = 0
	private var fechaPosicion = Date()
	private var solicitudPortada: UUID?
	private var revision = 0
	private let cola = DispatchQueue(label: "notchify.musica", qos: .userInitiated)

	init() {
		let centro = DistributedNotificationCenter.default()
		centro.addObserver(forName: .init("com.spotify.client.PlaybackStateChanged"), object: nil, queue: .main) { [weak self] aviso in
			self?.recibir(aviso.userInfo, de: .spotify)
		}
		centro.addObserver(forName: .init("com.apple.Music.playerInfo"), object: nil, queue: .main) { [weak self] aviso in
			self?.recibir(aviso.userInfo, de: .musica)
		}
		NSWorkspace.shared.notificationCenter.addObserver(
			forName: NSWorkspace.didTerminateApplicationNotification,
			object: nil,
			queue: .main
		) { [weak self] aviso in
			guard let app = aviso.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
				  app.bundleIdentifier == self?.reproductor?.bundle else { return }
			self?.limpiar()
		}
		refrescar()
	}

	func posicionActual(_ ahora: Date = Date()) -> Double {
		guard let cancion else { return 0 }
		let valor = reproduciendo ? posicion + ahora.timeIntervalSince(fechaPosicion) : posicion
		return min(max(0, valor), cancion.duracion)
	}

	func refrescar() {
		let candidatos = [Reproductor.spotify, .musica].filter { $0.abierto }
		guard !candidatos.isEmpty else {
			if cancion != nil { limpiar() }
			return
		}
		let revisionActual = revision
		cola.async { [weak self] in
			guard let self else { return }
			var elegido: (Reproductor, NSAppleEventDescriptor)?
			for reproductor in candidatos {
				guard let respuesta = self.correr(reproductor.scriptEstado) else { continue }
				let estado = respuesta.atIndex(1)?.stringValue?.lowercased() ?? ""
				if estado == "playing" {
					elegido = (reproductor, respuesta)
					break
				}
				if elegido == nil && estado != "stopped" { elegido = (reproductor, respuesta) }
			}
			DispatchQueue.main.async { [weak self] in
				guard let self, self.revision == revisionActual else { return }
				self.aplicar(elegido)
			}
		}
	}

	func alternar() {
		revision += 1
		posicion = posicionActual()
		fechaPosicion = Date()
		reproduciendo.toggle()
		enviar("playpause")
	}

	func siguiente() { enviar("next track") }

	func anterior() { enviar("previous track") }

	func ir(a segundos: Double) {
		guard let cancion else { return }
		revision += 1
		let destino = min(max(0, segundos), cancion.duracion)
		posicion = destino
		fechaPosicion = Date()
		objectWillChange.send()
		enviar("set player position to \(destino)", reutilizar: false)
	}

	func abrir(_ reproductor: Reproductor) {
		guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: reproductor.bundle) else { return }
		NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
	}

	private func recibir(_ info: [AnyHashable: Any]?, de origen: Reproductor) {
		guard let info else { return }
		let estado = (info["Player State"] as? String ?? "").lowercased()
		if estado == "stopped" {
			if reproductor == nil || reproductor == origen { limpiar() }
			return
		}
		if let reproductor, reproductor != origen, reproduciendo, estado != "playing" { return }
		guard estado == "playing" || estado == "paused" else { return }
		let id = (info["Track ID"] as? String) ?? Self.idPersistente(info["PersistentID"]) ?? ""
		let duracion = ((info["Duration"] as? NSNumber) ?? (info["Total Time"] as? NSNumber))?.doubleValue ?? 0
		let nueva = Cancion(
			id: id,
			titulo: info["Name"] as? String ?? "",
			artista: info["Artist"] as? String ?? "",
			album: info["Album"] as? String ?? "",
			duracion: duracion / 1000
		)
		let actual = (info["Playback Position"] as? NSNumber)?.doubleValue
		actualizarCancion(nueva, origen: origen, estado: estado, posicionNueva: actual)
		if actual == nil { leerPosicion(origen) }
	}

	private func aplicar(_ elegido: (Reproductor, NSAppleEventDescriptor)?) {
		guard let (origen, respuesta) = elegido,
			  respuesta.numberOfItems >= 7,
			  let estado = respuesta.atIndex(1)?.stringValue?.lowercased() else {
			limpiar()
			return
		}
		let nueva = Cancion(
			id: respuesta.atIndex(2)?.stringValue ?? "",
			titulo: respuesta.atIndex(3)?.stringValue ?? "",
			artista: respuesta.atIndex(4)?.stringValue ?? "",
			album: respuesta.atIndex(5)?.stringValue ?? "",
			duracion: (respuesta.atIndex(6)?.doubleValue ?? 0) / 1000
		)
		actualizarCancion(nueva, origen: origen, estado: estado, posicionNueva: respuesta.atIndex(7)?.doubleValue)
	}

	private func actualizarCancion(_ nueva: Cancion, origen: Reproductor, estado: String, posicionNueva: Double?) {
		revision += 1
		let cambio = reproductor != origen || cancion?.clave != nueva.clave
		posicion = posicionNueva ?? (cambio ? 0 : posicionActual())
		fechaPosicion = Date()
		if reproductor != origen { reproductor = origen }
		let sonando = estado == "playing"
		if reproduciendo != sonando { reproduciendo = sonando }
		if cambio { cargarPortada(nueva.id, de: origen) }
		if cancion != nueva { cancion = nueva } else { objectWillChange.send() }
	}

	private func limpiar() {
		revision += 1
		cancion = nil
		reproduciendo = false
		portada = nil
		reproductor = nil
		solicitudPortada = nil
	}

	private func leerPosicion(_ origen: Reproductor) {
		let revisionActual = revision
		cola.async { [weak self] in
			guard let self, origen.abierto,
				  let valor = self.correr("tell application \"\(origen.nombreScript)\" to return player position")?.doubleValue else { return }
			DispatchQueue.main.async { [weak self] in
				guard let self, self.revision == revisionActual else { return }
				self.posicion = valor
				self.fechaPosicion = Date()
				self.objectWillChange.send()
			}
		}
	}

	private func cargarPortada(_ id: String, de origen: Reproductor) {
		let solicitud = UUID()
		solicitudPortada = solicitud
		portada = nil
		cola.async { [weak self] in
			guard let self, origen.abierto else { return }
			switch origen {
			case .spotify:
				guard let respuesta = self.correr("tell application \"Spotify\" to tell current track to return {id, artwork url}"),
					  id.isEmpty || respuesta.atIndex(1)?.stringValue == id,
					  let texto = respuesta.atIndex(2)?.stringValue,
					  let url = URL(string: texto) else { return }
				URLSession.shared.dataTask(with: url) { [weak self] datos, _, _ in
					guard let datos, let imagen = NSImage(data: datos) else { return }
					self?.publicarPortada(Self.reducir(imagen), solicitud: solicitud)
				}.resume()
			case .musica:
				guard let respuesta = self.correr("tell application \"Music\" to tell current track to return {persistent ID, data of artwork 1}"),
					  id.isEmpty || respuesta.atIndex(1)?.stringValue == id,
					  let datos = respuesta.atIndex(2)?.data,
					  let imagen = NSImage(data: datos) else { return }
				self.publicarPortada(Self.reducir(imagen), solicitud: solicitud)
			}
		}
	}

	private func publicarPortada(_ imagen: NSImage, solicitud: UUID) {
		DispatchQueue.main.async { [weak self] in
			guard self?.solicitudPortada == solicitud else { return }
			self?.portada = imagen
		}
	}

	private func enviar(_ orden: String, reutilizar: Bool = true) {
		guard let reproductor, reproductor.abierto else { return }
		cola.async { [weak self] in
			_ = self?.correr("tell application \"\(reproductor.nombreScript)\" to \(orden)", reutilizar: reutilizar)
		}
	}

	private var compilados: [String: NSAppleScript] = [:]

	private func correr(_ fuente: String, reutilizar: Bool = true) -> NSAppleEventDescriptor? {
		let script: NSAppleScript
		if reutilizar, let guardado = compilados[fuente] {
			script = guardado
		} else {
			guard let nuevo = NSAppleScript(source: fuente) else { return nil }
			var errorCompilar: NSDictionary?
			guard nuevo.compileAndReturnError(&errorCompilar) else { return nil }
			if reutilizar { compilados[fuente] = nuevo }
			script = nuevo
		}
		var error: NSDictionary?
		let respuesta = script.executeAndReturnError(&error)
		return error == nil ? respuesta : nil
	}

	private static func idPersistente(_ valor: Any?) -> String? {
		guard let numero = valor as? NSNumber else { return valor.map { "\($0)" } }
		return String(format: "%016llX", UInt64(bitPattern: numero.int64Value))
	}

	private static func reducir(_ imagen: NSImage) -> NSImage {
		guard let mapa = NSBitmapImageRep(
			bitmapDataPlanes: nil, pixelsWide: 256, pixelsHigh: 256, bitsPerSample: 8, samplesPerPixel: 4,
			hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
		), let contexto = NSGraphicsContext(bitmapImageRep: mapa) else { return imagen }
		NSGraphicsContext.saveGraphicsState()
		NSGraphicsContext.current = contexto
		contexto.imageInterpolation = .high
		imagen.draw(in: NSRect(x: 0, y: 0, width: 256, height: 256))
		NSGraphicsContext.restoreGraphicsState()
		let reducida = NSImage(size: NSSize(width: 128, height: 128))
		reducida.addRepresentation(mapa)
		return reducida
	}
}
