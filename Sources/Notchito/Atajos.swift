import AppKit

enum TipoAtajo: String, Codable {
	case app
	case carpeta
	case url
	case comando
	case atajo
}

struct Atajo: Codable {
	let nombre: String
	let tipo: TipoAtajo
	let valor: String
	let icono: String?

	var urlApp: URL? {
		guard tipo == .app else { return nil }
		if valor.hasPrefix("/") { return URL(fileURLWithPath: valor) }
		return NSWorkspace.shared.urlForApplication(withBundleIdentifier: valor)
	}

	func crearIcono() -> IconoAtajo {
		if let urlApp {
			return IconoAtajo(imagen: NSWorkspace.shared.icon(forFile: urlApp.path), esSimbolo: false)
		}
		if tipo == .carpeta && icono == nil {
			return IconoAtajo(imagen: NSWorkspace.shared.icon(forFile: (valor as NSString).expandingTildeInPath), esSimbolo: false)
		}
		let simbolo: String
		switch tipo {
		case .app: simbolo = icono ?? "app"
		case .carpeta: simbolo = icono ?? "folder"
		case .url: simbolo = icono ?? "globe"
		case .comando: simbolo = icono ?? "terminal"
		case .atajo: simbolo = icono ?? "square.2.layers.3d"
		}
		let imagen = NSImage(systemSymbolName: simbolo, accessibilityDescription: nombre)
			?? NSImage(systemSymbolName: "questionmark.square", accessibilityDescription: nombre)!
		return IconoAtajo(imagen: imagen, esSimbolo: true)
	}

	func ejecutar() {
		switch tipo {
		case .app:
			guard let urlApp else { return }
			NSWorkspace.shared.openApplication(at: urlApp, configuration: NSWorkspace.OpenConfiguration())
		case .carpeta:
			NSWorkspace.shared.open(URL(fileURLWithPath: (valor as NSString).expandingTildeInPath))
		case .url:
			guard let url = URL(string: valor) else { return }
			NSWorkspace.shared.open(url)
		case .comando:
			correr("/bin/zsh", ["-lc", valor])
		case .atajo:
			correr("/usr/bin/shortcuts", ["run", valor])
		}
	}

	private func correr(_ programa: String, _ argumentos: [String]) {
		let proceso = Process()
		proceso.executableURL = URL(fileURLWithPath: programa)
		proceso.arguments = argumentos
		try? proceso.run()
	}
}

struct IconoAtajo {
	let imagen: NSImage
	let esSimbolo: Bool
}

final class Atajos: ObservableObject {
	@Published private(set) var lista: [Atajo] = []
	private(set) var iconos: [IconoAtajo] = []
	private var fechaLeida: Date?

	let archivo: URL = {
		let carpeta = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
			.appendingPathComponent("Notchito", isDirectory: true)
		try? FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true)
		return carpeta.appendingPathComponent("atajos.json")
	}()

	func cargarSiCambio() {
		if !FileManager.default.fileExists(atPath: archivo.path) { escribirEjemplo() }
		let fecha = (try? FileManager.default.attributesOfItem(atPath: archivo.path))?[.modificationDate] as? Date
		if fecha != nil && fecha == fechaLeida { return }
		fechaLeida = fecha
		guard let datos = try? Data(contentsOf: archivo),
			  let leidos = try? JSONDecoder().decode([Atajo].self, from: datos) else {
			iconos = []
			lista = []
			return
		}
		iconos = leidos.map { $0.crearIcono() }
		lista = leidos
	}

	func agregar(_ atajo: Atajo) {
		guardar(lista + [atajo], iconos: iconos + [atajo.crearIcono()])
	}

	func reemplazar(_ indice: Int, con atajo: Atajo) {
		guard lista.indices.contains(indice) else { return }
		var nueva = lista
		var nuevosIconos = iconos
		nueva[indice] = atajo
		nuevosIconos[indice] = atajo.crearIcono()
		guardar(nueva, iconos: nuevosIconos)
	}

	func quitar(_ indice: Int) {
		guard lista.indices.contains(indice) else { return }
		var nueva = lista
		var nuevosIconos = iconos
		nueva.remove(at: indice)
		nuevosIconos.remove(at: indice)
		guardar(nueva, iconos: nuevosIconos)
	}

	func mover(desde: Int, hasta: Int) {
		guard desde != hasta, lista.indices.contains(desde), lista.indices.contains(hasta) else { return }
		var nueva = lista
		var nuevosIconos = iconos
		nueva.insert(nueva.remove(at: desde), at: hasta)
		nuevosIconos.insert(nuevosIconos.remove(at: desde), at: hasta)
		guardar(nueva, iconos: nuevosIconos)
	}

	static func desde(_ url: URL) -> Atajo {
		guard url.isFileURL else {
			return Atajo(nombre: url.host?.replacingOccurrences(of: "www.", with: "") ?? "Página", tipo: .url, valor: url.absoluteString, icono: "globe")
		}
		let nombre = (FileManager.default.displayName(atPath: url.path) as NSString).deletingPathExtension
		if url.pathExtension == "app" {
			return Atajo(nombre: nombre, tipo: .app, valor: Bundle(url: url)?.bundleIdentifier ?? url.path, icono: nil)
		}
		return Atajo(nombre: nombre, tipo: .carpeta, valor: url.path.replacingOccurrences(of: NSHomeDirectory(), with: "~"), icono: nil)
	}

	private func guardar(_ nueva: [Atajo], iconos nuevosIconos: [IconoAtajo]) {
		iconos = nuevosIconos
		lista = nueva
		let codificador = JSONEncoder()
		codificador.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
		try? codificador.encode(nueva).write(to: archivo)
		fechaLeida = (try? FileManager.default.attributesOfItem(atPath: archivo.path))?[.modificationDate] as? Date
	}

	private func escribirEjemplo() {
		let ejemplo: [Atajo] = [
			Atajo(nombre: "Finder", tipo: .app, valor: "com.apple.finder", icono: nil),
			Atajo(nombre: "Spotify", tipo: .app, valor: "com.spotify.client", icono: nil),
			Atajo(nombre: "Terminal", tipo: .app, valor: "com.apple.Terminal", icono: nil),
			Atajo(nombre: "Safari", tipo: .app, valor: "com.apple.Safari", icono: nil),
			Atajo(nombre: "Descargas", tipo: .carpeta, valor: "~/Downloads", icono: nil),
			Atajo(nombre: "Escritorio", tipo: .carpeta, valor: "~/Desktop", icono: nil),
			Atajo(nombre: "Captura", tipo: .comando, valor: "screencapture -i -c", icono: "camera.viewfinder"),
			Atajo(nombre: "Modo oscuro", tipo: .comando, valor: "osascript -e 'tell application \"System Events\" to tell appearance preferences to set dark mode to not dark mode'", icono: "circle.lefthalf.filled"),
			Atajo(nombre: "Apagar pantalla", tipo: .comando, valor: "pmset displaysleepnow", icono: "moon.zzz")
		]
		let codificador = JSONEncoder()
		codificador.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
		try? codificador.encode(ejemplo).write(to: archivo)
	}
}
