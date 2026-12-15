import AppKit
import SwiftUI
import UniformTypeIdentifiers

final class EditorAtajos: ObservableObject {
	@Published var editando = false
	@Published var formularioAbierto = false
	@Published var indice: Int?
	@Published var tipo: TipoAtajo = .app
	@Published var nombre = ""
	@Published var valor = ""
	@Published var icono: String?
	@Published private(set) var atajosMacOS: [String] = []
	var arrastrando: Int?

	static let tipos: [TipoAtajo] = [.app, .carpeta, .url, .comando, .atajo]

	static let simbolos = [
		"globe", "link", "star.fill", "bolt.fill", "sparkles", "terminal", "hammer.fill", "doc.text.fill",
		"folder.fill", "camera.viewfinder", "moon.zzz.fill", "circle.lefthalf.filled", "music.note", "envelope.fill",
		"message.fill", "cart.fill", "house.fill", "gamecontroller.fill", "paintbrush.fill", "chart.bar.fill",
		"lock.fill", "sun.max.fill", "cup.and.saucer.fill", "heart.fill"
	]

	var fijado: Bool { editando || formularioAbierto }

	var necesitaSimbolo: Bool { tipo == .url || tipo == .comando || tipo == .atajo }

	var valorFinal: String {
		let limpio = valor.trimmingCharacters(in: .whitespacesAndNewlines)
		if tipo == .url && !limpio.isEmpty && !limpio.contains("://") { return "https://" + limpio }
		return limpio
	}

	var valido: Bool {
		guard !nombre.trimmingCharacters(in: .whitespaces).isEmpty, !valorFinal.isEmpty else { return false }
		if tipo == .url { return URL(string: valorFinal)?.host?.isEmpty == false }
		return true
	}

	var resultado: Atajo {
		Atajo(
			nombre: nombre.trimmingCharacters(in: .whitespaces),
			tipo: tipo,
			valor: valorFinal,
			icono: necesitaSimbolo ? icono : nil
		)
	}

	var vistaPrevia: Atajo {
		Atajo(nombre: nombre.isEmpty ? "Nombre" : nombre, tipo: tipo, valor: valorFinal, icono: necesitaSimbolo ? icono : nil)
	}

	func nuevo() {
		indice = nil
		tipo = .app
		nombre = ""
		valor = ""
		icono = nil
		formularioAbierto = true
	}

	func editar(_ atajo: Atajo, en posicion: Int) {
		indice = posicion
		tipo = atajo.tipo
		nombre = atajo.nombre
		valor = atajo.valor
		icono = atajo.icono ?? simboloPorDefecto(atajo.tipo)
		formularioAbierto = true
		if atajo.tipo == .atajo { cargarAtajosMacOS() }
	}

	func cerrar() {
		formularioAbierto = false
	}

	func terminar() {
		formularioAbierto = false
		editando = false
		arrastrando = nil
	}

	func cambiarTipo(_ nuevo: TipoAtajo) {
		guard nuevo != tipo else { return }
		tipo = nuevo
		valor = ""
		icono = simboloPorDefecto(nuevo)
		if nuevo == .atajo { cargarAtajosMacOS() }
	}

	func elegirArchivo() {
		let panel = NSOpenPanel()
		panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
		panel.canChooseFiles = true
		panel.canChooseDirectories = tipo == .carpeta
		panel.allowsMultipleSelection = false
		if tipo == .app {
			panel.directoryURL = URL(fileURLWithPath: "/Applications")
			panel.allowedContentTypes = [.application]
			panel.prompt = "Elegir app"
		} else {
			panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
			panel.prompt = "Elegir"
		}
		NSApp.activate(ignoringOtherApps: true)
		panel.begin { [weak self] respuesta in
			guard respuesta == .OK, let url = panel.url, let self else { return }
			let atajo = Atajos.desde(url)
			self.valor = atajo.valor
			if self.nombre.isEmpty { self.nombre = atajo.nombre }
		}
	}

	func elegirAtajoMacOS(_ nombreAtajo: String) {
		valor = nombreAtajo
		if nombre.isEmpty { nombre = nombreAtajo }
	}

	func cargarAtajosMacOS() {
		DispatchQueue.global(qos: .userInitiated).async { [weak self] in
			let proceso = Process()
			let salida = Pipe()
			proceso.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
			proceso.arguments = ["list"]
			proceso.standardOutput = salida
			proceso.standardError = Pipe()
			guard (try? proceso.run()) != nil else { return }
			let datos = salida.fileHandleForReading.readDataToEndOfFile()
			proceso.waitUntilExit()
			let nombres = String(decoding: datos, as: UTF8.self)
				.split(separator: "\n")
				.map { $0.trimmingCharacters(in: .whitespaces) }
				.filter { !$0.isEmpty }
			DispatchQueue.main.async { self?.atajosMacOS = nombres }
		}
	}

	func nombreTipo(_ tipo: TipoAtajo) -> String {
		switch tipo {
		case .app: return "App"
		case .carpeta: return "Archivo o carpeta"
		case .url: return "Página web"
		case .comando: return "Comando"
		case .atajo: return "Atajo de macOS"
		}
	}

	func simboloTipo(_ tipo: TipoAtajo) -> String {
		switch tipo {
		case .app: return "app.badge"
		case .carpeta: return "folder"
		case .url: return "globe"
		case .comando: return "terminal"
		case .atajo: return "square.2.layers.3d"
		}
	}

	private func simboloPorDefecto(_ tipo: TipoAtajo) -> String? {
		switch tipo {
		case .app, .carpeta: return nil
		case .url: return "globe"
		case .comando: return "terminal"
		case .atajo: return "square.2.layers.3d"
		}
	}
}

struct SoltarAtajo: DropDelegate {
	let atajos: Atajos
	let estado: EstadoNotch

	func validateDrop(info: DropInfo) -> Bool {
		info.hasItemsConforming(to: [.url])
	}

	func dropUpdated(info: DropInfo) -> DropProposal? {
		DropProposal(operation: .copy)
	}

	func performDrop(info: DropInfo) -> Bool {
		estado.soltando = false
		let proveedores = info.itemProviders(for: [.url])
		guard !proveedores.isEmpty else { return false }
		for proveedor in proveedores {
			proveedor.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { item, _ in
				let url = (item as? Data).flatMap { URL(dataRepresentation: $0, relativeTo: nil) } ?? (item as? URL)
				guard let url else { return }
				DispatchQueue.main.async {
					withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
						atajos.agregar(Atajos.desde(url))
					}
					estado.reaccionar(.comer)
				}
			}
		}
		return true
	}
}

struct ReordenarAtajo: DropDelegate {
	let destino: Int
	let atajos: Atajos
	let editor: EditorAtajos

	func validateDrop(info: DropInfo) -> Bool { editor.arrastrando != nil }

	func dropEntered(info: DropInfo) {
		guard let desde = editor.arrastrando, desde != destino else { return }
		withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
			atajos.mover(desde: desde, hasta: destino)
		}
		editor.arrastrando = destino
	}

	func dropUpdated(info: DropInfo) -> DropProposal? {
		DropProposal(operation: .move)
	}

	func performDrop(info: DropInfo) -> Bool {
		editor.arrastrando = nil
		return true
	}
}

struct VistaAtajos: View {
	@ObservedObject var atajos: Atajos
	@ObservedObject var editor: EditorAtajos
	@ObservedObject var estado: EstadoNotch
	let alEjecutar: (Atajo) -> Void

	var body: some View {
		Group {
			if editor.formularioAbierto {
				VistaFormularioAtajo(atajos: atajos, editor: editor)
					.transition(.move(edge: .bottom).combined(with: .opacity))
			} else if atajos.lista.isEmpty {
				vacio
					.transition(.opacity)
			} else {
				grilla
					.transition(.opacity)
			}
		}
		.animation(.spring(response: 0.38, dampingFraction: 0.85), value: editor.formularioAbierto)
	}

	private var grilla: some View {
		ScrollView(.vertical, showsIndicators: false) {
			LazyVGrid(columns: [GridItem(.adaptive(minimum: 78, maximum: 86), spacing: 8)], spacing: 8) {
				ForEach(Array(atajos.lista.enumerated()), id: \.offset) { indice, atajo in
					if editor.editando {
						TarjetaEditable(atajo: atajo, icono: atajos.iconos[indice], indice: indice, atajos: atajos, editor: editor)
					} else {
						BotonAtajo(atajo: atajo, icono: atajos.iconos[indice], clave: "atajo-\(indice)", estado: estado) {
							alEjecutar(atajo)
						}
						.contextMenu {
							Button("Editar…") {
								editor.editando = true
								editor.editar(atajo, en: indice)
							}
							Button("Quitar") { atajos.quitar(indice) }
						}
					}
				}
				TarjetaAgregar(estado: estado) { editor.nuevo() }
			}
			.padding(.top, 4)
		}
		.onDrop(of: [.url], delegate: SoltarAtajo(atajos: atajos, estado: estado))
	}

	private var vacio: some View {
		HStack(spacing: 18) {
			TarjetaAgregar(estado: estado) { editor.nuevo() }
			VStack(alignment: .leading, spacing: 5) {
				Text("Tus atajos van acá")
					.font(.system(size: 14, weight: .semibold))
					.foregroundStyle(.white)
				Text("Apps, carpetas, páginas, comandos o atajos de macOS. También podés arrastrar una app o carpeta hasta acá.")
					.font(.system(size: 11.5))
					.foregroundStyle(.white.opacity(0.5))
					.fixedSize(horizontal: false, vertical: true)
				BotonTexto(texto: "Agregar atajo", destacado: true) { editor.nuevo() }
					.padding(.top, 4)
			}
			.frame(maxWidth: 340, alignment: .leading)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.onDrop(of: [.url], delegate: SoltarAtajo(atajos: atajos, estado: estado))
	}
}

struct TarjetaAgregar: View {
	@ObservedObject var estado: EstadoNotch
	let accion: () -> Void

	var body: some View {
		let encima = estado.encima == "agregar-atajo"
		Button(action: accion) {
			VStack(spacing: 5) {
				Image(systemName: "plus")
					.font(.system(size: 16, weight: .semibold))
					.foregroundStyle(EstadoNotch.verde)
					.frame(width: 38, height: 38)
					.background(Circle().fill(EstadoNotch.verde.opacity(encima ? 0.22 : 0.12)))
				Text("Agregar")
					.font(.system(size: 10.5, weight: .medium))
					.foregroundStyle(.white.opacity(0.7))
			}
			.frame(width: 78, height: 72)
			.background(
				RoundedRectangle(cornerRadius: 13, style: .continuous)
					.strokeBorder(Color.white.opacity(encima ? 0.3 : 0.16), style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
			)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.onHover { valor in
			if valor {
				estado.encima = "agregar-atajo"
			} else if estado.encima == "agregar-atajo" {
				estado.encima = nil
			}
		}
	}
}

struct TarjetaEditable: View {
	let atajo: Atajo
	let icono: IconoAtajo
	let indice: Int
	@ObservedObject var atajos: Atajos
	@ObservedObject var editor: EditorAtajos

	var body: some View {
		VStack(spacing: 5) {
			IconoAtajoVista(icono: icono)
				.frame(width: 38, height: 38)
			Text(atajo.nombre)
				.font(.system(size: 10.5, weight: .medium))
				.foregroundStyle(.white.opacity(0.9))
				.lineLimit(1)
		}
		.frame(width: 78, height: 72)
		.background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.white.opacity(0.07)))
		.phaseAnimator([-1.6, 1.6]) { contenido, angulo in
			contenido.rotationEffect(.degrees(indice.isMultiple(of: 2) ? angulo : -angulo))
		} animation: { _ in
			.easeInOut(duration: 0.13)
		}
		.overlay(alignment: .topLeading) {
			Button {
				withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { atajos.quitar(indice) }
			} label: {
				Image(systemName: "minus.circle.fill")
					.font(.system(size: 17))
					.foregroundStyle(.white, Color(red: 1, green: 0.27, blue: 0.27))
					.background(Circle().fill(Color.black).padding(2))
			}
			.buttonStyle(.plain)
			.offset(x: -5, y: -5)
			.help("Quitar")
		}
		.contentShape(Rectangle())
		.onTapGesture { editor.editar(atajo, en: indice) }
		.onDrag {
			editor.arrastrando = indice
			return NSItemProvider(object: String(indice) as NSString)
		}
		.onDrop(of: [.text], delegate: ReordenarAtajo(destino: indice, atajos: atajos, editor: editor))
		.help("Tocá para editar · Arrastrá para mover")
	}
}

struct IconoAtajoVista: View {
	let icono: IconoAtajo

	var body: some View {
		if icono.esSimbolo {
			Image(nsImage: icono.imagen)
				.resizable()
				.renderingMode(.template)
				.aspectRatio(contentMode: .fit)
				.foregroundStyle(.white)
				.padding(8)
				.background(Circle().fill(Color.white.opacity(0.12)))
		} else {
			Image(nsImage: icono.imagen)
				.resizable()
				.aspectRatio(contentMode: .fit)
		}
	}
}

struct VistaFormularioAtajo: View {
	@ObservedObject var atajos: Atajos
	@ObservedObject var editor: EditorAtajos

	var body: some View {
		VStack(alignment: .leading, spacing: 9) {
			HStack(spacing: 8) {
				Text(editor.indice == nil ? "Nuevo atajo" : "Editar atajo")
					.font(.system(size: 13, weight: .semibold))
					.foregroundStyle(.white)
				Spacer()
				if let indice = editor.indice {
					Button {
						withAnimation { atajos.quitar(indice) }
						editor.cerrar()
					} label: {
						Text("Eliminar")
							.font(.system(size: 11.5, weight: .semibold))
							.foregroundStyle(Color(red: 1, green: 0.4, blue: 0.4))
							.padding(.horizontal, 10)
					}
					.buttonStyle(.plain)
				}
				BotonTexto(texto: "Cancelar", destacado: false) { editor.cerrar() }
				BotonTexto(texto: "Guardar", destacado: true) { guardar() }
					.opacity(editor.valido ? 1 : 0.4)
					.disabled(!editor.valido)
			}
			HStack(alignment: .top, spacing: 16) {
				vistaPrevia
				VStack(alignment: .leading, spacing: 8) {
					selectorTipo
					campoValor
					CampoTexto(titulo: "Nombre", texto: $editor.nombre, monoespaciado: false, alEnviar: guardar)
					if editor.necesitaSimbolo { selectorSimbolo }
				}
			}
		}
	}

	private var vistaPrevia: some View {
		VStack(spacing: 5) {
			IconoAtajoVista(icono: editor.vistaPrevia.crearIcono())
				.frame(width: 44, height: 44)
			Text(editor.vistaPrevia.nombre)
				.font(.system(size: 10.5, weight: .medium))
				.foregroundStyle(.white.opacity(editor.nombre.isEmpty ? 0.35 : 0.9))
				.lineLimit(1)
		}
		.frame(width: 86, height: 84)
		.background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.07)))
	}

	private var selectorTipo: some View {
		HStack(spacing: 5) {
			ForEach(EditorAtajos.tipos, id: \.self) { tipo in
				let elegido = editor.tipo == tipo
				Button { editor.cambiarTipo(tipo) } label: {
					Label(editor.nombreTipo(tipo), systemImage: editor.simboloTipo(tipo))
						.font(.system(size: 10.5, weight: .semibold))
						.foregroundStyle(elegido ? Color.black : Color.white.opacity(0.75))
						.padding(.horizontal, 9)
						.padding(.vertical, 4)
						.background(Capsule().fill(elegido ? Color.white : Color.white.opacity(0.09)))
				}
				.buttonStyle(.plain)
			}
		}
	}

	@ViewBuilder private var campoValor: some View {
		switch editor.tipo {
		case .app, .carpeta:
			HStack(spacing: 8) {
				BotonTexto(texto: editor.tipo == .app ? "Elegir app…" : "Elegir archivo o carpeta…", destacado: editor.valor.isEmpty) {
					editor.elegirArchivo()
				}
				Text(editor.valor.isEmpty ? "o arrastralo a la pestaña de atajos" : editor.valor)
					.font(.system(size: 11))
					.foregroundStyle(.white.opacity(editor.valor.isEmpty ? 0.4 : 0.6))
					.lineLimit(1)
					.truncationMode(.middle)
			}
		case .url:
			CampoTexto(titulo: "Dirección, ej. github.com", texto: $editor.valor, monoespaciado: false, alEnviar: guardar)
		case .comando:
			CampoTexto(titulo: "Comando, ej. open -a Terminal ~/Desktop", texto: $editor.valor, monoespaciado: true, alEnviar: guardar)
		case .atajo:
			if editor.atajosMacOS.isEmpty {
				CampoTexto(titulo: "Nombre del atajo en la app Atajos", texto: $editor.valor, monoespaciado: false, alEnviar: guardar)
			} else {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 5) {
						ForEach(editor.atajosMacOS, id: \.self) { nombre in
							let elegido = editor.valor == nombre
							Button { editor.elegirAtajoMacOS(nombre) } label: {
								Text(nombre)
									.font(.system(size: 10.5, weight: .medium))
									.foregroundStyle(elegido ? Color.black : Color.white.opacity(0.8))
									.padding(.horizontal, 9)
									.padding(.vertical, 4)
									.background(Capsule().fill(elegido ? EstadoNotch.verde : Color.white.opacity(0.09)))
							}
							.buttonStyle(.plain)
						}
					}
				}
			}
		}
	}

	private var selectorSimbolo: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 4) {
				ForEach(EditorAtajos.simbolos, id: \.self) { simbolo in
					let elegido = editor.icono == simbolo
					Button { editor.icono = simbolo } label: {
						Image(systemName: simbolo)
							.font(.system(size: 11, weight: .semibold))
							.foregroundStyle(elegido ? Color.black : Color.white.opacity(0.75))
							.frame(width: 24, height: 24)
							.background(Circle().fill(elegido ? EstadoNotch.verde : Color.white.opacity(0.08)))
					}
					.buttonStyle(.plain)
				}
			}
		}
	}

	private func guardar() {
		guard editor.valido else { return }
		let atajo = editor.resultado
		withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
			if let indice = editor.indice {
				atajos.reemplazar(indice, con: atajo)
			} else {
				atajos.agregar(atajo)
			}
		}
		editor.cerrar()
	}
}

struct CampoTexto: View {
	let titulo: String
	@Binding var texto: String
	let monoespaciado: Bool
	let alEnviar: () -> Void

	var body: some View {
		TextField(titulo, text: $texto)
			.textFieldStyle(.plain)
			.font(monoespaciado ? .system(size: 11.5, design: .monospaced) : .system(size: 12))
			.foregroundStyle(.white)
			.padding(.horizontal, 10)
			.padding(.vertical, 6)
			.background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.white.opacity(0.08)))
			.overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.white.opacity(0.1)))
			.onSubmit(alEnviar)
	}
}
