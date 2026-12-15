import AppKit
import Combine
import ServiceManagement
import SwiftUI

final class PanelNotch: NSPanel {
	override var canBecomeKey: Bool { true }
	override var canBecomeMain: Bool { false }
}

final class VistaAnfitrion<Contenido: View>: NSHostingView<Contenido> {
	override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class VistaSensor: NSView {
	var alEntrar: () -> Void = {}
	var alSalir: () -> Void = {}
	var alArrastrar: () -> Void = {}

	override init(frame: NSRect) {
		super.init(frame: frame)
		registerForDraggedTypes([.fileURL])
	}

	required init?(coder: NSCoder) { nil }

	override func updateTrackingAreas() {
		super.updateTrackingAreas()
		trackingAreas.forEach(removeTrackingArea)
		addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
	}

	override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
	override func mouseEntered(with event: NSEvent) { alEntrar() }
	override func mouseExited(with event: NSEvent) { alSalir() }
	override func mouseDown(with event: NSEvent) { alEntrar() }

	override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
		alArrastrar()
		return .copy
	}
}

final class ContenedorPanel: NSView {
	var zona: () -> NSRect = { .zero }
	var alEntrar: () -> Void = {}
	var alSalir: () -> Void = {}

	func reiniciarSeguimiento() {
		trackingAreas.forEach(removeTrackingArea)
		addTrackingArea(NSTrackingArea(rect: zona(), options: [.mouseEnteredAndExited, .activeAlways, .assumeInside], owner: self))
	}

	override func updateTrackingAreas() {
		super.updateTrackingAreas()
		reiniciarSeguimiento()
	}

	override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
	override func mouseEntered(with event: NSEvent) { alEntrar() }
	override func mouseExited(with event: NSEvent) { alSalir() }
}

private struct ModoMonitor: Equatable {
	let vigilar: Bool
	let detalle: Bool
	let pausado: Bool
}

final class Aplicacion: NSObject, NSApplicationDelegate, NSMenuDelegate {
	private let estado = EstadoNotch()
	private let musica = ControlMusica()
	private let ritmo = ControlRitmo()
	private var tareaActividad: DispatchWorkItem?
	private var ultimaReaccionDeActividad = Date.distantPast
	private let calendario = ControlCalendario()
	private let atajos = Atajos()
	private let bandeja = Bandeja()
	private let editor = EditorAtajos()
	private let monitor = MonitorSistema()
	private let camara = ControlCamara()
	private var monitorClicAfuera: Any?
	private var panel: PanelNotch!
	private var contenedor: ContenedorPanel!
	private var sensor: PanelNotch!
	private var itemBarra: NSStatusItem!
	private var pantalla: NSScreen?
	private var tareaExpandir: DispatchWorkItem?
	private var tareaColapsar: DispatchWorkItem?
	private var temporizadorMinuto: Timer?
	private var monitorDespertar: Any?
	private var recordados: Set<String> = []
	private var suscripciones: Set<AnyCancellable> = []

	func applicationDidFinishLaunching(_ notification: Notification) {
		atajos.cargarSiCambio()
		estado.inicioAutomatico = SMAppService.mainApp.status == .enabled
		crearPanel()
		crearSensor()
		crearItemBarra()
		ubicar()
		observarSistema()
		observarCambios()
		let temporizador = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.cadaMinuto() }
		temporizador.tolerance = 15
		RunLoop.main.add(temporizador, forMode: .common)
		temporizadorMinuto = temporizador
		configurarInicioAutomatico()
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.estado.reaccionar(.saludo) }
	}

	private func crearPanel() {
		panel = nuevoPanel()
		panel.ignoresMouseEvents = true
		contenedor = ContenedorPanel()
		contenedor.zona = { [weak self] in self?.zonaExpandida() ?? .zero }
		contenedor.alEntrar = { [weak self] in self?.tareaColapsar?.cancel() }
		contenedor.alSalir = { [weak self] in self?.programarColapso() }
		let acciones = AccionesNotch(
			ejecutarAtajo: { [weak self] atajo in
				atajo.ejecutar()
				self?.colapsar()
			},
			editarAtajos: { [weak self] in self?.editarAtajos() },
			alternarInicio: { [weak self] in self?.alternarInicio() },
			salir: { NSApp.terminate(nil) },
			soltarTerminado: { [weak self] in self?.programarColapso() }
		)
		let anfitrion = VistaAnfitrion(rootView: VistaNotch(
			estado: estado,
			pomodoro: estado.pomodoro,
			ritmo: ritmo,
			musica: musica,
			calendario: calendario,
			atajos: atajos,
			bandeja: bandeja,
			editor: editor,
			monitor: monitor,
			camara: camara,
			acciones: acciones
		))
		anfitrion.sizingOptions = []
		anfitrion.autoresizingMask = [.width, .height]
		contenedor.addSubview(anfitrion)
		panel.contentView = contenedor
		anfitrion.frame = contenedor.bounds
		panel.orderFrontRegardless()
	}

	private func crearSensor() {
		sensor = nuevoPanel()
		sensor.ignoresMouseEvents = false
		let vista = VistaSensor()
		vista.alEntrar = { [weak self] in self?.programarExpansion() }
		vista.alSalir = { [weak self] in self?.tareaExpandir?.cancel() }
		vista.alArrastrar = { [weak self] in
			self?.estado.seccion = .bandeja
			self?.expandir()
		}
		sensor.contentView = vista
		sensor.orderFrontRegardless()
	}

	private func nuevoPanel() -> PanelNotch {
		let nuevo = PanelNotch(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
		nuevo.isOpaque = false
		nuevo.backgroundColor = .clear
		nuevo.hasShadow = false
		nuevo.level = .statusBar
		nuevo.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
		nuevo.isMovable = false
		nuevo.isReleasedWhenClosed = false
		return nuevo
	}

	private func crearItemBarra() {
		itemBarra = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
		itemBarra.button?.image = Logo.barraDeMenu(estado.tipoMascota)
		let menu = NSMenu()
		menu.delegate = self
		itemBarra.menu = menu
	}

	func menuNeedsUpdate(_ menu: NSMenu) {
		menu.removeAllItems()
		menu.addItem(withTitle: "Abrir Notchito", action: #selector(abrirDesdeMenu), keyEquivalent: "").target = self
		menu.addItem(.separator())
		let bots = NSMenuItem(title: "Bot", action: nil, keyEquivalent: "")
		let submenu = NSMenu()
		for tipo in TipoMascota.allCases {
			let item = submenu.addItem(withTitle: tipo.nombre, action: #selector(elegirMascota(_:)), keyEquivalent: "")
			item.target = self
			item.representedObject = tipo.rawValue
			item.state = estado.tipoMascota == tipo ? .on : .off
			item.image = Logo.barraDeMenu(tipo)
		}
		submenu.addItem(.separator())
		let visible = submenu.addItem(withTitle: "Mostrar en el notch", action: #selector(alternarMascota), keyEquivalent: "")
		visible.target = self
		visible.state = estado.mascotaVisible ? .on : .off
		bots.submenu = submenu
		menu.addItem(bots)
		menu.addItem(withTitle: "Editar atajos…", action: #selector(editarAtajos), keyEquivalent: ",").target = self
		if !bandeja.archivos.isEmpty {
			menu.addItem(withTitle: "Vaciar bandeja (\(bandeja.archivos.count))", action: #selector(vaciarBandeja), keyEquivalent: "").target = self
		}
		let inicio = menu.addItem(withTitle: "Abrir al iniciar sesión", action: #selector(alternarInicio), keyEquivalent: "")
		inicio.target = self
		inicio.state = estado.inicioAutomatico ? .on : .off
		menu.addItem(.separator())
		menu.addItem(withTitle: "Salir de Notchito", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
	}

	private func observarSistema() {
		NotificationCenter.default.addObserver(
			self, selector: #selector(pantallasCambiaron),
			name: NSApplication.didChangeScreenParametersNotification, object: nil
		)
		let espacio = NSWorkspace.shared.notificationCenter
		espacio.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] aviso in
			guard let app = aviso.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
			self?.programarReaccionDeActividad(app)
		}
		for nombre in [NSWorkspace.screensDidSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
			espacio.addObserver(forName: nombre, object: nil, queue: .main) { [weak self] _ in self?.estado.pausado = true }
		}
		for nombre in [NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
			espacio.addObserver(forName: nombre, object: nil, queue: .main) { [weak self] _ in
				self?.estado.pausado = false
				self?.cadaMinuto()
			}
		}
	}

	private func programarReaccionDeActividad(_ app: NSRunningApplication) {
		tareaActividad?.cancel()
		guard let bundle = app.bundleIdentifier, bundle != Bundle.main.bundleIdentifier else { return }
		let reaccion: TipoReaccion
		switch bundle {
		case "com.apple.finder", "com.apple.Preview": reaccion = .escanear
		case "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92": reaccion = .concentracion
		case "com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox": reaccion = .curiosidad
		case "us.zoom.xos", "com.microsoft.teams2", "com.tinyspeck.slackmacgap": reaccion = .reverencia
		default: return
		}
		let tarea = DispatchWorkItem { [weak self] in
			guard let self, self.estado.reaccionesDeActividad, !self.estado.pausado, !self.estado.expandido,
				  self.estado.tipoMascota == .lordByte, self.estado.mascotaVisible,
				  self.estado.aviso == nil, !self.estado.soltando,
				  !self.estado.pomodoro.fase.corriendo,
				  Date().timeIntervalSince(self.ultimaReaccionDeActividad) >= 30,
				  NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier else { return }
			self.ultimaReaccionDeActividad = Date()
			self.despertar()
			self.estado.reaccionar(reaccion)
		}
		tareaActividad = tarea
		DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: tarea)
	}

	private func observarCambios() {
		musica.$reproductor
			.combineLatest(musica.$reproduciendo, ritmo.$habilitado, estado.$pausado)
			.map { reproductor, reproduciendo, habilitado, pausado in
				reproduciendo && habilitado && !pausado ? reproductor : nil
			}
			.removeDuplicates()
			.sink { [weak self] reproductor in self?.ritmo.actualizar(reproductor: reproductor) }
			.store(in: &suscripciones)
		estado.pomodoro.alTerminar = { [weak self] etapa in
			guard let self else { return }
			self.estado.reaccionar(etapa == .enfoque ? .respiracion : .saludo)
			self.vibrar()
		}
		camara.alGuardar = { [weak self] url in
			guard let self else { return }
			self.bandeja.agregar([url])
			self.estado.reaccionar(.saludo)
			self.programarColapso()
		}
		estado.$seccion
			.combineLatest(estado.$expandido, estado.$pausado)
			.map { seccion, expandido, pausado in seccion == .camara && expandido && !pausado }
			.removeDuplicates()
			.sink { [weak self] usar in
				DispatchQueue.main.async {
					if usar { self?.camara.encender() } else { self?.camara.apagar() }
				}
			}
			.store(in: &suscripciones)
		monitor.alSobrecarga = { [weak self] titulo, detalle in
			guard let self, self.estado.avisosSobrecarga else { return }
			self.estado.reaccionar(.alerta)
			if !self.estado.expandido { self.estado.avisar(.sistema, titulo, detalle) }
		}
		estado.$avisosSobrecarga
			.combineLatest(estado.$seccion, estado.$expandido, estado.$pausado)
			.map { vigilar, seccion, expandido, pausado in
				ModoMonitor(vigilar: vigilar, detalle: expandido && seccion == .sistema, pausado: pausado)
			}
			.removeDuplicates()
			.receive(on: DispatchQueue.main)
			.sink { [weak self] modo in self?.ajustarMonitor(modo) }
			.store(in: &suscripciones)
		editor.$editando
			.combineLatest(editor.$formularioAbierto)
			.map { $0 || $1 }
			.removeDuplicates()
			.dropFirst()
			.sink { [weak self] fijado in self?.cambioFijado(fijado) }
			.store(in: &suscripciones)
		estado.$seccion
			.removeDuplicates()
			.filter { $0 != .atajos }
			.sink { [weak self] _ in self?.editor.terminar() }
			.store(in: &suscripciones)
		estado.$seccion
			.combineLatest(editor.$formularioAbierto)
			.receive(on: DispatchQueue.main)
			.sink { [weak self] _, _ in
				guard let self, self.estado.expandido else { return }
				self.contenedor.reiniciarSeguimiento()
			}
			.store(in: &suscripciones)
		NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] evento in
			guard let self, evento.keyCode == 53, self.estado.expandido else { return evento }
			if self.editor.formularioAbierto {
				self.editor.cerrar()
			} else if self.editor.editando {
				self.editor.terminar()
			} else {
				self.colapsar()
			}
			return nil
		}
		musica.$cancion
			.dropFirst()
			.removeDuplicates { $0?.clave == $1?.clave }
			.sink { [weak self] cancion in
				guard let self else { return }
				guard let cancion, !cancion.titulo.isEmpty else {
					if self.estado.avisoMusical { self.estado.cerrarAviso() }
					return
				}
				self.estado.reaccionar(.cambioTema)
				guard self.estado.avisosMusica, !self.estado.expandido,
					  self.estado.aviso == nil || self.estado.avisoMusical else { return }
				self.estado.avisar(.musica, cancion.titulo, cancion.artista)
			}
			.store(in: &suscripciones)
		estado.$aviso
			.map { $0?.tipo == .musica }
			.removeDuplicates()
			.combineLatest(estado.pomodoro.$fase.map(\.visible).removeDuplicates(), musica.$reproduciendo.removeDuplicates())
			.receive(on: RunLoop.main)
			.sink { [weak self] _, _, _ in
				self?.ubicarSensor()
			}
			.store(in: &suscripciones)
		musica.$reproduciendo
			.removeDuplicates()
			.filter { $0 }
			.sink { [weak self] _ in self?.despertar() }
			.store(in: &suscripciones)
		estado.$tipoMascota
			.removeDuplicates()
			.receive(on: DispatchQueue.main)
			.sink { [weak self] tipo in self?.itemBarra.button?.image = Logo.barraDeMenu(tipo) }
			.store(in: &suscripciones)
		estado.$mascotaVisible
			.dropFirst()
			.sink { [weak self] _ in DispatchQueue.main.async { self?.ubicar() } }
			.store(in: &suscripciones)
	}

	private func ajustarMonitor(_ modo: ModoMonitor) {
		if modo.detalle { monitor.leerTodoAhora() }
		if modo.pausado || (!modo.vigilar && !modo.detalle) {
			monitor.apagar()
		} else {
			monitor.encender(detalle: modo.detalle)
		}
	}

	private func cambioFijado(_ fijado: Bool) {
		if fijado {
			tareaColapsar?.cancel()
			guard monitorClicAfuera == nil else { return }
			monitorClicAfuera = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
				self?.colapsar()
			}
		} else {
			if let monitorClicAfuera { NSEvent.removeMonitor(monitorClicAfuera) }
			monitorClicAfuera = nil
			programarColapso()
		}
	}

	private func cadaMinuto() {
		estado.ahora = Date()
		estado.pomodoro.actualizar(ahora: estado.ahora)
		calendario.actualizarProximo()
		if estado.recordatorios, let proximo = calendario.proximo, !recordados.contains(proximo.id) {
			let minutos = Int(ceil(proximo.inicio.timeIntervalSinceNow / 60))
			if minutos <= 5 {
				recordados.insert(proximo.id)
				estado.reaccionar(.alerta)
				vibrar()
				if !estado.expandido {
					estado.avisar(.evento, proximo.titulo, minutos <= 1 ? "Empieza ahora" : "Empieza en \(minutos) min")
				}
			}
		}
		let inactivo = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
		if inactivo > 300 && !musica.reproduciendo && !estado.durmiendo { dormir() }
	}

	private func dormir() {
		estado.durmiendo = true
		guard monitorDespertar == nil else { return }
		monitorDespertar = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDown, .scrollWheel, .keyDown]) { [weak self] _ in
			self?.despertar()
		}
	}

	private func despertar() {
		if let monitorDespertar { NSEvent.removeMonitor(monitorDespertar) }
		monitorDespertar = nil
		guard estado.durmiendo else { return }
		estado.durmiendo = false
		estado.reaccionar(.saludo)
	}

	@objc private func pantallasCambiaron() {
		ubicar()
	}

	private func ubicar() {
		guard let elegida = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main else { return }
		pantalla = elegida
		let marco = elegida.frame
		if elegida.safeAreaInsets.top > 0,
		   let izquierda = elegida.auxiliaryTopLeftArea,
		   let derecha = elegida.auxiliaryTopRightArea {
			estado.tieneNotch = true
			estado.anchoNotch = marco.width - izquierda.width - derecha.width
			estado.altoNotch = elegida.safeAreaInsets.top
		} else {
			estado.tieneNotch = false
			estado.anchoNotch = 90
			estado.altoNotch = max(24, marco.maxY - elegida.visibleFrame.maxY)
		}
		let maximo = estado.tamanoMaximoExpandido
		let ancho = maximo.width + 80
		let alto = maximo.height + 50
		panel.setFrame(NSRect(x: marco.midX - ancho / 2, y: marco.maxY - alto, width: ancho, height: alto), display: true)
		ubicarSensor()
		contenedor.reiniciarSeguimiento()
	}

	private func ubicarSensor() {
		guard let marco = pantalla?.frame else { return }
		let alto = estado.altoNotch + (estado.tieneNotch && musica.reproduciendo ? EstadoNotch.altoPulso : 0)
		let ancho = estado.anchoColapsado(reproduciendo: musica.reproduciendo)
		sensor.setFrame(
			NSRect(x: marco.midX - ancho / 2, y: marco.maxY - alto, width: ancho, height: alto),
			display: false
		)
	}

	private func zonaExpandida() -> NSRect {
		let limites = contenedor.bounds
		let tamano = estado.tamanoExpandido(para: estado.seccion, formularioAtajo: editor.formularioAbierto)
		return NSRect(
			x: (limites.width - tamano.width) / 2,
			y: limites.height - tamano.height,
			width: tamano.width,
			height: tamano.height
		).insetBy(dx: -12, dy: -12)
	}

	private func programarExpansion() {
		tareaExpandir?.cancel()
		let tarea = DispatchWorkItem { [weak self] in self?.expandir() }
		tareaExpandir = tarea
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: tarea)
	}

	private func programarColapso() {
		guard estado.expandido, !editor.fijado, !camara.ocupada else { return }
		tareaColapsar?.cancel()
		let tarea = DispatchWorkItem { [weak self] in self?.colapsarSiCorresponde() }
		tareaColapsar = tarea
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: tarea)
	}

	private func colapsarSiCorresponde() {
		guard estado.expandido, !editor.fijado, !camara.ocupada else { return }
		if NSEvent.pressedMouseButtons != 0 || estado.soltando {
			programarColapso()
			return
		}
		let zona = panel.convertToScreen(contenedor.convert(zonaExpandida(), to: nil))
		if zona.contains(NSEvent.mouseLocation) { return }
		colapsar()
	}

	private func expandir() {
		guard !estado.expandido else { return }
		tareaColapsar?.cancel()
		despertar()
		atajos.cargarSiCambio()
		bandeja.revisarExistentes()
		musica.refrescar()
		if estado.seccion == .calendario || estado.seccion == .ajustes {
			calendario.cargar()
		} else {
			calendario.actualizarProximo()
		}
		estado.ahora = Date()
		estado.cerrarAviso()
		sensor.orderOut(nil)
		panel.ignoresMouseEvents = false
		contenedor.reiniciarSeguimiento()
		estado.expandido = true
		vibrar()
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in self?.estado.reaccionar(.saludo) }
	}

	private func colapsar() {
		guard estado.expandido else { return }
		tareaColapsar?.cancel()
		editor.terminar()
		estado.expandido = false
		estado.encima = nil
		estado.soltando = false
		panel.ignoresMouseEvents = true
		if panel.isKeyWindow {
			panel.orderOut(nil)
			panel.orderFrontRegardless()
		}
		if NSApp.isActive { NSApp.deactivate() }
		sensor.orderFrontRegardless()
	}

	private func vibrar() {
		guard estado.vibracion else { return }
		NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
	}

	@objc private func abrirDesdeMenu() {
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
			self?.expandir()
			self?.programarColapso()
		}
	}

	@objc private func editarAtajos() {
		estado.seccion = .atajos
		if !estado.expandido { expandir() }
		DispatchQueue.main.async { [weak self] in
			guard let self else { return }
			if self.atajos.lista.isEmpty { self.editor.nuevo() } else { self.editor.editando = true }
		}
	}

	@objc private func vaciarBandeja() {
		bandeja.vaciar()
	}

	@objc private func elegirMascota(_ item: NSMenuItem) {
		guard let valor = item.representedObject as? String, let tipo = TipoMascota(rawValue: valor) else { return }
		estado.tipoMascota = tipo
		DispatchQueue.main.async { [weak self] in self?.estado.reaccionar(.saludo) }
	}

	@objc private func alternarMascota() {
		estado.mascotaVisible.toggle()
	}

	@objc private func alternarInicio() {
		do {
			if SMAppService.mainApp.status == .enabled {
				try SMAppService.mainApp.unregister()
			} else {
				try SMAppService.mainApp.register()
			}
		} catch {
			NSSound.beep()
		}
		estado.inicioAutomatico = SMAppService.mainApp.status == .enabled
	}

	private func configurarInicioAutomatico() {
		guard !UserDefaults.standard.bool(forKey: "inicioConfigurado"),
			  Bundle.main.bundlePath.hasPrefix("/Applications") else { return }
		try? SMAppService.mainApp.register()
		UserDefaults.standard.set(true, forKey: "inicioConfigurado")
		estado.inicioAutomatico = SMAppService.mainApp.status == .enabled
	}
}

if let indice = CommandLine.arguments.firstIndex(of: "--icono"), CommandLine.arguments.count > indice + 1 {
	let destino = CommandLine.arguments[indice + 1]
	try? FileManager.default.createDirectory(atPath: destino, withIntermediateDirectories: true)
	for tamano in [16, 32, 128, 256, 512] {
		try? Logo.icono(lado: tamano, tipo: .pixel)?.write(to: URL(fileURLWithPath: "\(destino)/icon_\(tamano)x\(tamano).png"))
		try? Logo.icono(lado: tamano * 2, tipo: .pixel)?.write(to: URL(fileURLWithPath: "\(destino)/icon_\(tamano)x\(tamano)@2x.png"))
	}
	exit(0)
}

let aplicacion = NSApplication.shared
let delegado = Aplicacion()
aplicacion.delegate = delegado
aplicacion.setActivationPolicy(.accessory)
aplicacion.run()
