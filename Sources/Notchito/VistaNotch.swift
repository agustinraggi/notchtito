import SwiftUI

struct FormaNotch: Shape {
	var radio: CGFloat
	var oreja: CGFloat

	var animatableData: AnimatablePair<CGFloat, CGFloat> {
		get { AnimatablePair(radio, oreja) }
		set {
			radio = newValue.first
			oreja = newValue.second
		}
	}

	func path(in rect: CGRect) -> Path {
		let w = rect.width
		let h = rect.height
		let r = min(radio, h / 2, (w - 2 * oreja) / 2)
		var camino = Path()
		camino.move(to: CGPoint(x: 0, y: 0))
		camino.addQuadCurve(to: CGPoint(x: oreja, y: oreja), control: CGPoint(x: oreja, y: 0))
		camino.addLine(to: CGPoint(x: oreja, y: h - r))
		camino.addQuadCurve(to: CGPoint(x: oreja + r, y: h), control: CGPoint(x: oreja, y: h))
		camino.addLine(to: CGPoint(x: w - oreja - r, y: h))
		camino.addQuadCurve(to: CGPoint(x: w - oreja, y: h - r), control: CGPoint(x: w - oreja, y: h))
		camino.addLine(to: CGPoint(x: w - oreja, y: oreja))
		camino.addQuadCurve(to: CGPoint(x: w, y: 0), control: CGPoint(x: w - oreja, y: 0))
		camino.closeSubpath()
		return camino
	}
}

struct AccionesNotch {
	let ejecutarAtajo: (Atajo) -> Void
	let editarAtajos: () -> Void
	let alternarInicio: () -> Void
	let salir: () -> Void
	let soltarTerminado: () -> Void
}

struct VistaNotch: View {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	@ObservedObject var estado: EstadoNotch
	@ObservedObject var pomodoro: ControlPomodoro
	let ritmo: ControlRitmo
	@ObservedObject var musica: ControlMusica
	@ObservedObject var calendario: ControlCalendario
	@ObservedObject var atajos: Atajos
	@ObservedObject var bandeja: Bandeja
	@ObservedObject var editor: EditorAtajos
	let monitor: MonitorSistema
	let camara: ControlCamara
	let acciones: AccionesNotch

	private var tamanoExpandido: CGSize {
		estado.tamanoExpandido(para: estado.seccion, formularioAtajo: editor.formularioAbierto)
	}

	private var ancho: CGFloat {
		if estado.expandido { return tamanoExpandido.width }
		let compacto = estado.anchoColapsado(reproduciendo: musica.reproduciendo)
		return avisoInferior == nil ? compacto : max(compacto, 380)
	}

	private var alto: CGFloat {
		if estado.expandido { return tamanoExpandido.height }
		return avisoInferior == nil ? estado.altoNotch : estado.altoAviso
	}

	private var musicaEnAlas: Bool { musica.reproduciendo || estado.avisoMusical }

	private var avisoInferior: Aviso? { estado.avisoMusical ? nil : estado.aviso }

	private var radio: CGFloat {
		if estado.expandido { return estado.seccion == .musica ? 18 : 22 }
		return avisoInferior == nil ? 10 : 18
	}

	private var animacionExpandir: Animation {
		if reducirMovimiento { return .easeInOut(duration: 0.15) }
		return estado.expandido
			? .spring(response: 0.4, dampingFraction: 0.8)
			: .spring(response: 0.28, dampingFraction: 1)
	}

	private var transicionContenido: AnyTransition {
		if reducirMovimiento { return .opacity }
		return .asymmetric(
			insertion: .opacity.combined(with: .scale(scale: 0.96, anchor: .top))
				.animation(.easeOut(duration: 0.22).delay(0.06)),
			removal: .opacity.animation(.easeIn(duration: 0.08))
		)
	}

	private var transicionAlas: AnyTransition {
		.asymmetric(
			insertion: .opacity.animation(.easeOut(duration: 0.18).delay(0.1)),
			removal: .opacity.animation(.easeIn(duration: 0.08))
		)
	}

	private var visible: Bool {
		estado.expandido || estado.tieneNotch || estado.mascotaVisible || estado.aviso != nil || pomodoro.fase.visible || musica.reproduciendo
	}

	var body: some View {
		VStack(spacing: 0) {
			ZStack(alignment: .top) {
				if estado.expandido {
					contenido
						.padding(.horizontal, EstadoNotch.oreja)
						.transition(transicionContenido)
				} else {
					VStack(spacing: 0) {
						alas
							.frame(height: estado.altoNotch)
						if let aviso = avisoInferior {
							filaAviso(aviso)
								.frame(height: 40)
								.transition(.opacity.combined(with: .move(edge: .top)))
						}
					}
					.padding(.horizontal, EstadoNotch.oreja)
					.transition(transicionAlas)
				}
			}
			.frame(width: ancho, height: alto, alignment: .top)
			.clipShape(FormaNotch(radio: radio, oreja: EstadoNotch.oreja))
			.background(
				FormaNotch(radio: radio, oreja: EstadoNotch.oreja)
					.fill(Color.black)
					.shadow(color: .black.opacity(estado.expandido || avisoInferior != nil ? 0.45 : 0), radius: 16, y: 8)
			)
			.compositingGroup()
			.opacity(visible ? 1 : 0)
			.onDrop(of: [.fileURL], delegate: SoltarArchivos(estado: estado, bandeja: bandeja, alSalir: acciones.soltarTerminado))
			Spacer(minLength: 0)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		.animation(animacionExpandir, value: estado.expandido)
		.animation(reducirMovimiento ? nil : .spring(response: 0.36, dampingFraction: 0.87), value: tamanoExpandido)
		.animation(reducirMovimiento ? nil : .spring(response: 0.4, dampingFraction: 0.83), value: estado.avisoMusical)
		.animation(reducirMovimiento ? nil : .spring(response: 0.45, dampingFraction: 0.75), value: avisoInferior)
		.animation(reducirMovimiento ? nil : .easeInOut(duration: 0.18), value: musica.reproduciendo)
		.animation(reducirMovimiento ? nil : .easeInOut(duration: 0.18), value: pomodoro.fase.visible)
		.environment(\.colorScheme, .dark)
	}

	private var alas: some View {
		HStack(spacing: 0) {
			HStack(spacing: 0) {
				if estado.mascotaVisible { mascota.frame(width: EstadoNotch.ala) }
				if musicaEnAlas {
					PortadaMusical(imagen: musica.portada, tamano: min(21, estado.altoNotch - 6), radio: 5)
						.frame(width: EstadoNotch.anchoPortada, alignment: estado.mascotaVisible ? .leading : .center)
						.transition(.opacity.combined(with: .scale(scale: 0.6)))
				}
				if let aviso = estado.aviso, estado.avisoMusical {
					VStack(alignment: .leading, spacing: 0) {
						Text(aviso.titulo).font(.system(size: 10, weight: .semibold))
						Text(aviso.subtitulo).font(.system(size: 8.5)).foregroundStyle(.white.opacity(0.6))
					}
					.lineLimit(1)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(.horizontal, 5)
					.id(aviso.id)
					.transition(.opacity)
				}
			}
			.frame(width: estado.anchoAla(reproduciendo: musica.reproduciendo), alignment: .leading)
			.animation(reducirMovimiento ? nil : .easeInOut(duration: 0.22), value: estado.aviso?.id)

			Color.clear
				.frame(width: estado.anchoNotch)

			HStack(spacing: 0) {
				if musicaEnAlas {
					PulsoMusical(traza: ritmo.traza, activo: musica.reproduciendo, pausado: estado.pausado)
						.frame(maxWidth: .infinity, maxHeight: min(18, estado.altoNotch - 8))
						.frame(minWidth: EstadoNotch.anchoPulso)
						.transition(.opacity)
				} else {
					Spacer(minLength: 0)
				}
				if !musicaEnAlas && !pomodoro.fase.visible && estado.mascotaVisible {
					indicadorColapsado
						.frame(width: EstadoNotch.ala)
				}
				if pomodoro.fase.visible {
					CuentaPomodoro(fase: pomodoro.fase, compacta: true)
						.frame(width: EstadoNotch.ala)
						.padding(.leading, musicaEnAlas ? EstadoNotch.espacioAla : 0)
				}
			}
			.frame(width: estado.anchoAla(reproduciendo: musica.reproduciendo), alignment: .trailing)
			.animation(reducirMovimiento ? nil : .easeInOut(duration: 0.22), value: estado.aviso?.id)
		}
	}

	private var mascota: some View {
		Mascota(
			tipo: estado.tipoMascota,
			bailando: musica.reproduciendo,
			durmiendo: estado.durmiendo,
			pausada: estado.pausado,
			reaccion: estado.reaccion
		)
	}

	@ViewBuilder private var indicadorColapsado: some View {
		if !bandeja.archivos.isEmpty {
			HStack(spacing: 2) {
				Image(systemName: "tray.full.fill")
					.font(.system(size: 9))
				Text("\(bandeja.archivos.count)")
					.font(.system(size: 10, weight: .semibold, design: .rounded))
			}
			.foregroundStyle(.white.opacity(0.7))
		} else if let proximo = calendario.proximo {
			let minutos = max(1, Int(ceil(proximo.inicio.timeIntervalSince(estado.ahora) / 60)))
			if minutos <= 30 {
				Text("\(minutos)m")
					.font(.system(size: 10.5, weight: .semibold, design: .rounded))
					.foregroundStyle(Color.orange)
			}
		}
	}

	private func filaAviso(_ aviso: Aviso) -> some View {
		HStack(spacing: 10) {
			Image(systemName: aviso.tipo == .evento ? "calendar.badge.clock" : (aviso.tipo == .sistema ? "gauge.with.dots.needle.67percent" : "tray.and.arrow.down.fill"))
				.font(.system(size: 13, weight: .semibold))
				.foregroundStyle(aviso.tipo == .evento || aviso.tipo == .sistema ? Color.orange : EstadoNotch.verde)
				.frame(width: 28, height: 28)
				.background(Color.white.opacity(0.1))
				.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
			VStack(alignment: .leading, spacing: 1) {
				Text(aviso.titulo)
					.font(.system(size: 12, weight: .semibold))
					.foregroundStyle(.white)
					.lineLimit(1)
				Text(aviso.subtitulo)
					.font(.system(size: 10.5))
					.foregroundStyle(.white.opacity(0.55))
					.lineLimit(1)
			}
			Spacer(minLength: 4)
		}
		.padding(.horizontal, 18)
		.padding(.bottom, 6)
	}

	private var contenido: some View {
		VStack(spacing: 6) {
			encabezado
				.frame(height: estado.altoNotch)
			Group {
				switch estado.seccion {
				case .musica: VistaMusica(musica: musica, estado: estado, ritmo: ritmo)
				case .calendario: VistaCalendario(calendario: calendario, estado: estado)
					.onAppear(perform: calendario.cargar)
				case .bandeja: VistaBandeja(bandeja: bandeja, estado: estado)
				case .atajos: VistaAtajos(atajos: atajos, editor: editor, estado: estado, alEjecutar: acciones.ejecutarAtajo)
				case .sistema: VistaSistema(monitor: monitor, estado: estado)
				case .camara: VistaCamara(camara: camara, estado: estado)
				case .ajustes: VistaAjustes(estado: estado, calendario: calendario, acciones: acciones)
				case .companero: VistaCompanero(estado: estado, musica: musica, pomodoro: pomodoro)
				}
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
			.padding(.horizontal, 14)
			.padding(.bottom, 10)
			.transition(.asymmetric(
				insertion: .opacity.animation(.easeOut(duration: 0.18).delay(0.05)),
				removal: .opacity.animation(.easeIn(duration: 0.07))
			))
			.id(estado.seccion)
		}
	}

	private var encabezado: some View {
		let ala = (tamanoExpandido.width - 2 * EstadoNotch.oreja - estado.anchoNotch) / 2
		return HStack(spacing: 0) {
			HStack(spacing: 5) {
				Button {
					estado.seccion = .companero
				} label: {
					mascota
						.frame(width: 28, height: 22)
						.allowsHitTesting(false)
						.background(Capsule().fill(.white.opacity(estado.seccion == .companero ? 0.12 : 0)))
						.contentShape(Rectangle())
				}
				.buttonStyle(.plain)
				.accessibilityLabel("Abrir compañero")
				.help("Interactuá con \(estado.tipoMascota.nombre)")
				if estado.seccion == .atajos && !atajos.lista.isEmpty {
					botonEditarAtajos
				} else {
					Text("Notchito")
						.font(.system(size: 12, weight: .semibold, design: .rounded))
						.foregroundStyle(.white.opacity(0.9))
				}

				if pomodoro.fase.visible && estado.seccion != .companero {
					Button {
						estado.seccion = .companero
					} label: {
						CuentaPomodoro(fase: pomodoro.fase, compacta: true)
							.padding(.horizontal, 3)
							.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
					.help("Abrir Pomodoro")
				}
			}
			.padding(.leading, EstadoNotch.margenEncabezado)
			.frame(width: ala, alignment: .leading)
			Color.clear.frame(width: estado.anchoNotch)
			HStack(spacing: EstadoNotch.espacioPestanas) {
				ForEach(Seccion.pestanas, id: \.self) { seccion in
					BotonIcono(
						simbolo: seccion.simbolo, activo: estado.seccion == seccion,
						ayuda: seccion.nombre, ancho: EstadoNotch.anchoBotonPestana
					) {
						estado.seccion = seccion
					}
				}
			}
			.padding(.trailing, EstadoNotch.margenEncabezado)
			.frame(width: ala, alignment: .trailing)
		}
	}

	private var botonEditarAtajos: some View {
		Button {
			withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
				if editor.editando { editor.terminar() } else { editor.editando = true }
			}
		} label: {
			Text(editor.editando ? "Listo" : "Editar")
				.font(.system(size: 11, weight: .semibold))
				.foregroundStyle(editor.editando ? Color.black : Color.white.opacity(0.85))
				.padding(.horizontal, 10)
				.padding(.vertical, 3)
				.background(Capsule().fill(editor.editando ? EstadoNotch.verde : Color.white.opacity(0.12)))
		}
		.buttonStyle(.plain)
	}
}

struct BotonIcono: View {
	let simbolo: String
	let activo: Bool
	let ayuda: String
	var ancho: CGFloat = 28
	let accion: () -> Void

	var body: some View {
		Button(action: accion) {
			Image(systemName: simbolo)
				.font(.system(size: 12, weight: .semibold))
				.foregroundStyle(.white.opacity(activo ? 1 : 0.5))
				.frame(width: ancho, height: 22)
				.background(Capsule().fill(Color.white.opacity(activo ? 0.16 : 0)))
				.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityLabel(ayuda)
		.help(ayuda)
	}
}

struct VistaMusica: View {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	@ObservedObject var musica: ControlMusica
	@ObservedObject var estado: EstadoNotch
	@ObservedObject var ritmo: ControlRitmo

	private var acento: Color { musica.reproductor == .spotify ? EstadoNotch.verde : .white }

	private var tituloPulso: String {
		if !ritmo.habilitado { return "Activar pulso" }
		if ritmo.fallo { return "Pulso sin señal" }
		return ritmo.recibiendoAudio ? "Pulso en vivo" : "Esperando audio"
	}

	var body: some View {
		if let cancion = musica.cancion {
			HStack(spacing: 12) {
				PortadaMusical(imagen: musica.portada, tamano: 72, radio: 10)
					.shadow(color: acento.opacity(musica.reproduciendo ? 0.22 : 0), radius: 10, y: 3)
					.scaleEffect(reducirMovimiento || musica.reproduciendo ? 1 : 0.94)
					.animation(reducirMovimiento ? nil : .spring(response: 0.36, dampingFraction: 0.75), value: musica.reproduciendo)
				VStack(alignment: .leading, spacing: 5) {
					HStack(spacing: 6) {
						Ecualizador(activo: musica.reproduciendo, pausada: estado.pausado)
							.frame(width: 18, height: 11)
						Text((musica.reproductor?.nombre ?? "").uppercased())
							.font(.system(size: 9.5, weight: .bold))
							.tracking(1.2)
							.foregroundStyle(acento)
						Spacer(minLength: 4)
						Button {
							ritmo.habilitado.toggle()
						} label: {
							Label(tituloPulso, systemImage: "waveform.path")
								.font(.system(size: 10, weight: .semibold))
								.foregroundStyle(ritmo.recibiendoAudio ? EstadoNotch.verde : .white.opacity(0.8))
						}
						.buttonStyle(.plain)
						.help(ritmo.habilitado ? "Desactivar el pulso de audio" : "Usar el audio de Spotify o Música para mover el pulso")
					}
					HStack(spacing: 6) {
						ZStack(alignment: .leading) {
							VStack(alignment: .leading, spacing: 1) {
								Text(cancion.titulo)
									.font(.system(size: 13, weight: .semibold))
								Text(cancion.artista)
									.font(.system(size: 10.5))
									.foregroundStyle(.white.opacity(0.6))
							}
							.lineLimit(1)
							.id(cancion.clave)
							.transition(.opacity.combined(with: .offset(y: reducirMovimiento ? 0 : 3)))
						}
						.frame(height: 33)
						.frame(maxWidth: .infinity, alignment: .leading)
						.animation(.easeInOut(duration: 0.22), value: cancion.clave)
						HStack(spacing: 1) {
							BotonControl(simbolo: "backward.fill", tamano: 13) { musica.anterior() }
							BotonControl(simbolo: musica.reproduciendo ? "pause.fill" : "play.fill", tamano: 17) { musica.alternar() }
							BotonControl(simbolo: "forward.fill", tamano: 13) { musica.siguiente() }
						}
						.fixedSize()
					}
					BarraProgreso(musica: musica, acento: acento)
						.id(cancion.clave)
				}
			}
			.frame(maxHeight: .infinity)
		} else {
			HStack(spacing: 14) {
				Mascota(tipo: estado.tipoMascota, durmiendo: true, pausada: estado.pausado)
					.frame(width: 52, height: 42)
				VStack(alignment: .leading, spacing: 7) {
					Text("No hay nada sonando")
						.font(.system(size: 13, weight: .semibold))
						.foregroundStyle(.white.opacity(0.85))
					HStack(spacing: 8) {
						BotonTexto(texto: "Abrir Spotify", destacado: true) { musica.abrir(.spotify) }
						BotonTexto(texto: "Abrir Música", destacado: false) { musica.abrir(.musica) }
					}
				}
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}

}

struct PortadaMusical: View {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	let imagen: NSImage?
	let tamano: CGFloat
	let radio: CGFloat

	var body: some View {
		ZStack {
			Color.white.opacity(0.10)
			if let imagen {
				Image(nsImage: imagen)
					.resizable()
					.scaledToFill()
					.frame(width: tamano, height: tamano)
					.id(ObjectIdentifier(imagen))
					.transition(.opacity.combined(with: .scale(scale: reducirMovimiento ? 1 : 0.96)))
			} else {
				Image(systemName: "music.note")
					.font(.system(size: tamano * 0.3, weight: .medium))
					.foregroundStyle(.white.opacity(0.35))
					.transition(.opacity)
			}
		}
		.frame(width: tamano, height: tamano)
		.clipShape(RoundedRectangle(cornerRadius: radio))
		.animation(.easeInOut(duration: 0.25), value: imagen.map(ObjectIdentifier.init))
		.accessibilityHidden(true)
	}
}

struct BarraProgreso: View {
	@ObservedObject var musica: ControlMusica
	let acento: Color

	var body: some View {
		TimelineView(.periodic(from: .now, by: musica.reproduciendo ? 1 : 3600)) { contexto in
			let duracion = max(1, musica.cancion?.duracion ?? 1)
			let posicion = musica.posicionActual(contexto.date)
			VStack(spacing: 4) {
				GeometryReader { geometria in
					ZStack(alignment: .leading) {
						Capsule().fill(Color.white.opacity(0.15))
						Capsule().fill(acento)
							.frame(width: geometria.size.width * posicion / duracion)
							.animation(.linear(duration: 1), value: posicion)
					}
					.contentShape(Rectangle())
					.onTapGesture(coordinateSpace: .local) { punto in
						musica.ir(a: duracion * Double(punto.x / max(1, geometria.size.width)))
					}
				}
				.frame(height: 4)
				HStack {
					Text(tiempo(posicion))
					Spacer()
					Text("-" + tiempo(duracion - posicion))
				}
				.font(.system(size: 9.5, weight: .medium).monospacedDigit())
				.foregroundStyle(.white.opacity(0.45))
			}
		}
	}

	private func tiempo(_ segundos: Double) -> String {
		let total = max(0, Int(segundos.rounded()))
		return String(format: "%d:%02d", total / 60, total % 60)
	}
}

struct BotonControl: View {
	let simbolo: String
	let tamano: CGFloat
	let accion: () -> Void

	var body: some View {
		Button(action: accion) {
			Image(systemName: simbolo)
				.font(.system(size: tamano, weight: .semibold))
				.contentTransition(.symbolEffect(.replace))
				.foregroundStyle(.white)
				.frame(width: 27, height: 26)
				.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
}

struct BotonTexto: View {
	let texto: String
	let destacado: Bool
	let accion: () -> Void

	var body: some View {
		Button(action: accion) {
			Text(texto)
				.font(.system(size: 11.5, weight: .semibold))
				.foregroundStyle(destacado ? Color.black : Color.white)
				.padding(.horizontal, 13)
				.padding(.vertical, 6)
				.background(Capsule().fill(destacado ? EstadoNotch.verde : Color.white.opacity(0.14)))
		}
		.buttonStyle(.plain)
	}
}

struct VistaCalendario: View {
	@ObservedObject var calendario: ControlCalendario
	@ObservedObject var estado: EstadoNotch

	var body: some View {
		if calendario.acceso == .concedido {
			HStack(alignment: .top, spacing: 18) {
				mes
					.frame(width: 210)
				Rectangle()
					.fill(Color.white.opacity(0.1))
					.frame(width: 1)
				VStack(spacing: 6) {
					agenda
					tarjetaGoogle
				}
			}
		} else {
			HStack(spacing: 14) {
				paso(numero: 1, titulo: "Permitir acceso", detalle: "Dale acceso completo a Notchito para que pueda leer tus eventos.") {
					BotonTexto(texto: calendario.acceso == .denegado ? "Abrir Ajustes" : "Permitir", destacado: true) {
						calendario.pedirAcceso()
					}
				}
				paso(numero: 2, titulo: "Activar Google Calendar", detalle: "En Cuentas de Internet, elegí tu cuenta Google y activá Calendarios. Si tu cuenta no aparece, agregala ahí.") {
					BotonTexto(texto: "Abrir Cuentas de Internet", destacado: false, accion: calendario.abrirCuentasDeInternet)
				}
			}
			.frame(maxHeight: .infinity)
		}
	}

	private func paso<Boton: View>(numero: Int, titulo: String, detalle: String, @ViewBuilder boton: () -> Boton) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("\(numero)")
				.font(.system(size: 12, weight: .bold, design: .rounded))
				.foregroundStyle(.black)
				.frame(width: 22, height: 22)
				.background(Circle().fill(EstadoNotch.verde))
			Text(titulo)
				.font(.system(size: 13, weight: .semibold))
				.foregroundStyle(.white)
			Text(detalle)
				.font(.system(size: 11))
				.foregroundStyle(.white.opacity(0.5))
				.fixedSize(horizontal: false, vertical: true)
			Spacer(minLength: 0)
			boton()
		}
		.padding(14)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.white.opacity(0.06)))
	}

	private var tarjetaGoogle: some View {
		VStack(alignment: .leading, spacing: 3) {
			HStack(spacing: 6) {
				Label(calendario.tieneGoogle ? "Google Calendar conectado" : "Google Calendar", systemImage: calendario.tieneGoogle ? "checkmark.circle.fill" : "link")
					.font(.system(size: 11, weight: .semibold))
					.foregroundStyle(calendario.tieneGoogle ? EstadoNotch.verde : .white)
				Spacer(minLength: 0)
				BotonIcono(simbolo: "arrow.clockwise", activo: false, ayuda: "Actualizar calendarios", accion: calendario.actualizarCalendarios)
			}
			if !calendario.tieneGoogle {
				Text("Elegí Google en Cuentas de Internet y activá Calendarios. Si ya está activo, tocá actualizar.")
					.font(.system(size: 10))
					.foregroundStyle(.white.opacity(0.65))
					.fixedSize(horizontal: false, vertical: true)
				Button("Abrir Cuentas de Internet", action: calendario.abrirCuentasDeInternet)
					.buttonStyle(.plain)
					.font(.system(size: 10, weight: .semibold))
					.foregroundStyle(EstadoNotch.verde)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(.horizontal, 9)
		.padding(.vertical, 5)
		.background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.07)))
	}

	private var mes: some View {
		VStack(spacing: 4) {
			HStack(spacing: 2) {
				Button(action: calendario.volverAHoy) {
					Text(calendario.tituloMes)
						.font(.system(size: 12, weight: .semibold))
						.foregroundStyle(.white)
				}
				.buttonStyle(.plain)
				.help("Volver a hoy")
				Spacer()
				BotonIcono(simbolo: "chevron.left", activo: false, ayuda: "Mes anterior") { calendario.cambiarMes(-1) }
				BotonIcono(simbolo: "chevron.right", activo: false, ayuda: "Mes siguiente") { calendario.cambiarMes(1) }
			}
			HStack(spacing: 0) {
				ForEach(Array(calendario.iniciales.enumerated()), id: \.offset) { _, inicial in
					Text(inicial)
						.font(.system(size: 9, weight: .semibold))
						.foregroundStyle(.white.opacity(0.4))
						.frame(maxWidth: .infinity)
				}
			}
			LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 1) {
				ForEach(calendario.diasGrilla, id: \.self) { dia in
					celda(dia)
				}
			}
		}
	}

	private func celda(_ dia: Date) -> some View {
		let esHoy = calendario.calendario.isDateInToday(dia)
		let elegido = calendario.calendario.isDate(dia, inSameDayAs: calendario.diaElegido)
		let tieneEventos = calendario.diasConEventos.contains(dia)
		return Button {
			calendario.elegir(dia)
		} label: {
			VStack(spacing: 1) {
				Text("\(calendario.calendario.component(.day, from: dia))")
					.font(.system(size: 10, weight: esHoy ? .bold : .medium).monospacedDigit())
					.foregroundStyle(esHoy ? Color.black : Color.white.opacity(calendario.esDelMes(dia) ? 0.9 : 0.28))
					.frame(width: 19, height: 16)
					.background(
						Circle()
							.fill(esHoy ? EstadoNotch.verde : Color.white.opacity(elegido ? 0.2 : 0))
							.frame(width: 18, height: 18)
					)
				Circle()
					.fill(tieneEventos ? Color.white.opacity(0.55) : Color.clear)
					.frame(width: 3, height: 3)
			}
			.frame(maxWidth: .infinity)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}

	private var agenda: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text(calendario.tituloDia)
				.font(.system(size: 13, weight: .semibold))
				.foregroundStyle(.white)
			let eventos = calendario.eventosDelDia
			if eventos.isEmpty {
				VStack(spacing: 6) {
					Spacer()
					Image(systemName: "sparkles")
						.foregroundStyle(.white.opacity(0.35))
					Text("Día libre")
						.font(.system(size: 11.5))
						.foregroundStyle(.white.opacity(0.45))
					Spacer()
				}
				.frame(maxWidth: .infinity)
			} else {
				ScrollView(.vertical, showsIndicators: false) {
					VStack(spacing: 4) {
						ForEach(eventos) { evento in
							FilaEvento(evento: evento, calendario: calendario, estado: estado)
						}
					}
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

struct FilaEvento: View {
	let evento: Evento
	@ObservedObject var calendario: ControlCalendario
	@ObservedObject var estado: EstadoNotch

	var body: some View {
		let encima = estado.encima == evento.id
		let terminado = evento.fin < estado.ahora && !evento.todoElDia
		let enCurso = evento.inicio <= estado.ahora && evento.fin > estado.ahora && !evento.todoElDia
		HStack(spacing: 9) {
			RoundedRectangle(cornerRadius: 2)
				.fill(evento.color)
				.frame(width: 3.5, height: 28)
			VStack(alignment: .leading, spacing: 1) {
				Text(evento.titulo)
					.font(.system(size: 12, weight: .medium))
					.foregroundStyle(.white)
					.lineLimit(1)
				HStack(spacing: 5) {
					Text(calendario.hora(evento))
						.font(.system(size: 10.5).monospacedDigit())
						.foregroundStyle(.white.opacity(0.5))
					if enCurso {
						Text("AHORA")
							.font(.system(size: 8.5, weight: .bold))
							.foregroundStyle(.black)
							.padding(.horizontal, 4)
							.padding(.vertical, 1)
							.background(Capsule().fill(Color.orange))
					}
				}
			}
			Spacer(minLength: 4)
			if let enlace = evento.enlace {
				BotonTexto(texto: "Unirse", destacado: true) { NSWorkspace.shared.open(enlace) }
			}
		}
		.padding(.horizontal, 8)
		.padding(.vertical, 4)
		.background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.white.opacity(encima ? 0.1 : 0)))
		.opacity(terminado ? 0.45 : 1)
		.contentShape(Rectangle())
		.onTapGesture { calendario.abrir(evento) }
		.onHover { valor in
			if valor {
				estado.encima = evento.id
			} else if estado.encima == evento.id {
				estado.encima = nil
			}
		}
	}
}

struct BotonAtajo: View {
	let atajo: Atajo
	let icono: IconoAtajo
	let clave: String
	@ObservedObject var estado: EstadoNotch
	let accion: () -> Void

	var body: some View {
		let encima = estado.encima == clave
		Button(action: accion) {
			VStack(spacing: 5) {
				imagen
					.frame(width: 38, height: 38)
				Text(atajo.nombre)
					.font(.system(size: 10.5, weight: .medium))
					.foregroundStyle(.white.opacity(0.9))
					.lineLimit(1)
			}
			.frame(width: 78, height: 72)
			.background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.white.opacity(encima ? 0.13 : 0)))
			.scaleEffect(encima ? 1.06 : 1)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.onHover { valor in
			withAnimation(.easeOut(duration: 0.12)) {
				if valor {
					estado.encima = clave
				} else if estado.encima == clave {
					estado.encima = nil
				}
			}
		}
	}

	@ViewBuilder private var imagen: some View {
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

struct VistaAjustes: View {
	@ObservedObject var estado: EstadoNotch
	@ObservedObject var calendario: ControlCalendario
	let acciones: AccionesNotch

	var body: some View {
		HStack(alignment: .top, spacing: 18) {
			VStack(alignment: .leading, spacing: 6) {
				Text("Elegí tu bot")
					.font(.system(size: 12, weight: .semibold))
					.foregroundStyle(.white.opacity(0.85))
				LazyVGrid(columns: Array(repeating: GridItem(.fixed(84), spacing: 6), count: 3), spacing: 6) {
					ForEach(TipoMascota.allCases) { tipo in
						tarjeta(tipo)
					}
				}
			}
			.frame(width: 266)
			Rectangle()
				.fill(Color.white.opacity(0.1))
				.frame(width: 1)
			VStack(alignment: .leading, spacing: 5) {
				interruptor("Bot en el notch", $estado.mascotaVisible)
				interruptor("Reacciones al cambiar de app", $estado.reaccionesDeActividad)
				interruptor("Aviso al cambiar de tema", $estado.avisosMusica)
				interruptor("Recordatorio de eventos", $estado.recordatorios)
				interruptor("Vibración del trackpad", $estado.vibracion)
				interruptor("Avisar si la Mac se sobrecarga", $estado.avisosSobrecarga)
				interruptor("Abrir al iniciar sesión", Binding(get: { estado.inicioAutomatico }, set: { _ in acciones.alternarInicio() }))
				Spacer(minLength: 2)
				if calendario.cuentasGoogle.isEmpty {
					Button {
						estado.seccion = .calendario
					} label: {
						Label("Configurar Google Calendar", systemImage: "link")
							.font(.system(size: 11, weight: .medium))
							.foregroundStyle(EstadoNotch.verde)
					}
					.buttonStyle(.plain)
				} else {
					Label("Google: \(calendario.cuentasGoogle.joined(separator: ", "))", systemImage: "checkmark.circle.fill")
						.font(.system(size: 11, weight: .medium))
						.foregroundStyle(EstadoNotch.verde)
						.lineLimit(1)
				}
				HStack(spacing: 8) {
					BotonTexto(texto: "Editar atajos", destacado: false, accion: acciones.editarAtajos)
					BotonTexto(texto: "Salir", destacado: false, accion: acciones.salir)
				}
			}
		}
	}

	private func interruptor(_ titulo: String, _ valor: Binding<Bool>) -> some View {
		Toggle(isOn: valor) {
			Text(titulo)
				.font(.system(size: 11.5))
				.foregroundStyle(.white.opacity(0.85))
				.frame(maxWidth: .infinity, alignment: .leading)
		}
		.toggleStyle(.switch)
		.controlSize(.mini)
		.tint(EstadoNotch.verde)
	}

	private func tarjeta(_ tipo: TipoMascota) -> some View {
		let elegido = estado.tipoMascota == tipo
		return Button {
			estado.tipoMascota = tipo
			DispatchQueue.main.async { estado.reaccionar(.saludo) }
		} label: {
			VStack(spacing: 3) {
				Mascota(tipo: tipo, pausada: estado.pausado)
					.frame(width: 44, height: 33)
				Text(tipo.nombre)
					.font(.system(size: 10, weight: .medium))
					.foregroundStyle(.white.opacity(elegido ? 1 : 0.65))
			}
			.frame(width: 84, height: 60)
			.background(
				RoundedRectangle(cornerRadius: 11, style: .continuous)
					.fill(Color.white.opacity(elegido ? 0.14 : 0.04))
			)
			.overlay(
				RoundedRectangle(cornerRadius: 11, style: .continuous)
					.strokeBorder(elegido ? EstadoNotch.verde : Color.clear, lineWidth: 1.5)
			)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
}
