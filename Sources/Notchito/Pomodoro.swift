import SwiftUI

enum EtapaPomodoro {
	case enfoque
	case descanso

	var duracion: TimeInterval { self == .enfoque ? 25 * 60 : 5 * 60 }
	var nombre: String { self == .enfoque ? "Enfoque" : "Descanso" }
	var siguiente: Self { self == .enfoque ? .descanso : .enfoque }
}

enum FasePomodoro {
	case listo
	case enCurso(EtapaPomodoro, hasta: Date)
	case enPausa(EtapaPomodoro, restante: TimeInterval)
	case terminado(EtapaPomodoro)

	var visible: Bool {
		if case .listo = self { return false }
		return true
	}

	var corriendo: Bool {
		if case .enCurso = self { return true }
		return false
	}

	var etapa: EtapaPomodoro {
		switch self {
		case .listo: return .enfoque
		case .enCurso(let etapa, _), .enPausa(let etapa, _), .terminado(let etapa): return etapa
		}
	}

	func tiempoRestante(en fecha: Date) -> TimeInterval {
		switch self {
		case .listo: return etapa.duracion
		case .enCurso(_, let hasta): return max(0, hasta.timeIntervalSince(fecha))
		case .enPausa(_, let restante): return restante
		case .terminado: return 0
		}
	}

	func texto(en fecha: Date) -> String {
		let segundos = Int(ceil(tiempoRestante(en: fecha)))
		return String(format: "%02d:%02d", segundos / 60, segundos % 60)
	}
}

final class ControlPomodoro: ObservableObject {
	@Published private(set) var fase: FasePomodoro = .listo
	var alTerminar: ((EtapaPomodoro) -> Void)?
	private var alarma: Timer?

	func iniciar(_ etapa: EtapaPomodoro, ahora: Date = Date()) {
		programar(etapa, hasta: ahora.addingTimeInterval(etapa.duracion))
	}

	func pausar(ahora: Date = Date()) {
		actualizar(ahora: ahora)
		guard case .enCurso(let etapa, let hasta) = fase else { return }
		invalidarAlarma()
		fase = .enPausa(etapa, restante: hasta.timeIntervalSince(ahora))
	}

	func reanudar(ahora: Date = Date()) {
		guard case .enPausa(let etapa, let restante) = fase else { return }
		programar(etapa, hasta: ahora.addingTimeInterval(restante))
	}

	func reiniciar() {
		invalidarAlarma()
		fase = .listo
	}

	func actualizar(ahora: Date = Date()) {
		guard case .enCurso(let etapa, let hasta) = fase, ahora >= hasta else { return }
		invalidarAlarma()
		fase = .terminado(etapa)
		alTerminar?(etapa)
	}

	private func programar(_ etapa: EtapaPomodoro, hasta fecha: Date) {
		invalidarAlarma()
		fase = .enCurso(etapa, hasta: fecha)
		let alarma = Timer(fire: fecha, interval: 0, repeats: false) { [weak self] _ in
			self?.actualizar()
		}
		RunLoop.main.add(alarma, forMode: .common)
		self.alarma = alarma
	}

	private func invalidarAlarma() {
		alarma?.invalidate()
		alarma = nil
	}

	deinit { alarma?.invalidate() }
}

struct CuentaPomodoro: View {
	let fase: FasePomodoro
	var compacta = false

	var body: some View {
		if case .enCurso = fase {
			TimelineView(.periodic(from: .now, by: 1)) { contexto in
				reloj(fase.texto(en: contexto.date))
			}
		} else if case .terminado = fase, compacta {
			reloj("Listo")
		} else {
			reloj(fase.texto(en: .now))
		}
	}

	private func reloj(_ texto: String) -> some View {
		Text(texto)
			.font(.system(size: compacta ? 10 : 18, weight: .semibold, design: .monospaced))
			.foregroundStyle(fase.etapa == .enfoque ? Color(red: 1, green: 0.47, blue: 0.52) : EstadoNotch.verde)
			.opacity(fase.corriendo || !compacta ? 1 : 0.8)
			.accessibilityLabel("Pomodoro, \(fase.etapa.nombre), \(texto)")
	}
}

struct ControlesPomodoro: View {
	@ObservedObject var pomodoro: ControlPomodoro
	let alIniciar: () -> Void

	var body: some View {
		HStack(spacing: 9) {
			Image(systemName: "timer")
				.foregroundStyle(.white.opacity(0.6))
				.accessibilityHidden(true)
			VStack(alignment: .leading, spacing: 1) {
				Text(titulo)
					.font(.system(size: 10, weight: .semibold))
					.foregroundStyle(.white.opacity(0.75))
				CuentaPomodoro(fase: pomodoro.fase)
			}
			Spacer(minLength: 6)
			controles
		}
		.padding(.horizontal, 10)
		.padding(.vertical, 4)
		.background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
	}

	private var titulo: String {
		switch pomodoro.fase {
		case .listo: return "Pomodoro"
		case .enCurso(let etapa, _): return etapa.nombre
		case .enPausa: return "Pomodoro en pausa"
		case .terminado(let etapa): return etapa == .enfoque ? "Enfoque completado" : "Fin del descanso"
		}
	}

	@ViewBuilder private var controles: some View {
		switch pomodoro.fase {
		case .listo:
			botonIniciar(.enfoque)
		case .enCurso:
			BotonTexto(texto: "Pausar", destacado: true) { pomodoro.pausar() }
			botonReiniciar
		case .enPausa:
			BotonTexto(texto: "Reanudar", destacado: true) { pomodoro.reanudar() }
			botonReiniciar
		case .terminado(let etapa):
			botonIniciar(etapa.siguiente)
			botonReiniciar
		}
	}

	private func botonIniciar(_ etapa: EtapaPomodoro) -> some View {
		BotonTexto(texto: etapa == .enfoque ? "Iniciar 25 min" : "Descansar 5 min", destacado: true) {
			pomodoro.iniciar(etapa)
			alIniciar()
		}
	}

	private var botonReiniciar: some View {
		BotonIcono(simbolo: "arrow.counterclockwise", activo: false, ayuda: "Reiniciar Pomodoro", accion: pomodoro.reiniciar)
	}
}
