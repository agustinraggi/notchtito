import SwiftUI

struct VistaCompanero: View {
	@ObservedObject var estado: EstadoNotch
	@ObservedObject var musica: ControlMusica
	@ObservedObject var pomodoro: ControlPomodoro

	private var esVader: Bool { estado.tipoMascota == .lordByte }
	private var acento: Color { esVader ? Color(red: 1, green: 0.23, blue: 0.29) : EstadoNotch.verde }

	private var frases: [String] {
		if esVader {
			return [
				"Reportándome desde el notch.",
				"El Imperio puede esperar. Terminá esa tarea.",
				"Tu escritorio está bajo vigilancia imperial.",
				"Hasta el lado oscuro necesita un descanso."
			]
		}
		return ["¡Acá estoy!", "¿Seguimos con la próxima tarea?", "Hora de estirar un poco las piernas."]
	}

	var body: some View {
		VStack(spacing: 7) {
			HStack(spacing: 14) {
				retrato
				acciones
			}
			ControlesPomodoro(pomodoro: pomodoro) {
				estado.reaccionar(pomodoro.fase.etapa == .enfoque ? .concentracion : .respiracion)
			}
		}
		.padding(.horizontal, 8)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}

	private var acciones: some View {
		VStack(alignment: .leading, spacing: 5) {
			Text(estado.tipoMascota.nombre)
				.font(.system(size: 19, weight: .semibold))
			Text(frases[estado.saludosCompanero % frases.count])
				.font(.system(size: 13))
				.foregroundStyle(.white.opacity(0.7))
				.accessibilityAddTraits(.updatesFrequently)
			HStack(spacing: 8) {
				BotonTexto(texto: "Saludar", destacado: true, accion: estado.saludarCompanero)
				boton("Girar", .giro)
				if esVader { boton("Reverencia", .reverencia) }
			}
			if esVader {
				HStack(spacing: 8) {
					boton("Respirar", .respiracion)
					boton("Usar la Fuerza", .fuerza)
					boton("Alerta", .alerta)
				}
				Text("Hacé doble clic, mantené presionado o arrastrá el casco.")
					.font(.system(size: 11))
					.foregroundStyle(.white.opacity(0.55))
					.fixedSize(horizontal: false, vertical: true)
			}
		}
		.foregroundStyle(.white)
		.frame(maxWidth: .infinity, alignment: .leading)
	}

	private var retrato: some View {
		Mascota(
			tipo: estado.tipoMascota,
			bailando: musica.reproduciendo,
			durmiendo: estado.durmiendo,
			pausada: estado.pausado,
			reaccion: estado.reaccion,
			alInteractuar: esVader ? interactuar : nil
		)
		.frame(width: 96, height: 72)
		.frame(width: 120, height: 112)
		.background {
			RadialGradient(colors: [acento.opacity(0.2), .clear], center: .center, startRadius: 8, endRadius: 90)
				.background(.white.opacity(0.045))
		}
		.clipShape(RoundedRectangle(cornerRadius: 18))
		.overlay {
			RoundedRectangle(cornerRadius: 18).strokeBorder(acento.opacity(0.24))
				.allowsHitTesting(false)
		}
		.accessibilityHidden(true)
	}

	private func boton(_ titulo: String, _ reaccion: TipoReaccion) -> some View {
		BotonTexto(texto: titulo, destacado: false) { interactuar(reaccion) }
	}

	private func interactuar(_ reaccion: TipoReaccion) {
		if reaccion == .saludo {
			estado.saludarCompanero()
		} else {
			estado.reaccionar(reaccion)
		}
	}
}
