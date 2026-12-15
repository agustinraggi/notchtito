import SwiftUI

struct VistaSistema: View {
	@ObservedObject var monitor: MonitorSistema
	@ObservedObject var estado: EstadoNotch

	var body: some View {
		HStack(alignment: .top, spacing: 16) {
			VStack(spacing: 10) {
				HStack(spacing: 10) {
					TarjetaMedidor(
						titulo: "CPU",
						valor: monitor.cpu,
						detalle: "\(monitor.nucleos) núcleos",
						historial: monitor.historialCPU
					)
					TarjetaMedidor(
						titulo: "Memoria",
						valor: monitor.ram,
						detalle: String(format: "%.1f de %.0f GB", monitor.ramUsadaGB, monitor.ramTotalGB),
						historial: monitor.historialRAM
					)
				}
				HStack(spacing: 10) {
					datoChico(
						simbolo: "internaldrive",
						titulo: "Disco",
						valor: String(format: "%.0f GB libres", monitor.discoLibreGB),
						progreso: monitor.discoTotalGB > 0 ? 1 - monitor.discoLibreGB / monitor.discoTotalGB : 0
					)
					if let bateria = monitor.bateria {
						datoChico(
							simbolo: bateria.cargando ? "battery.100.bolt" : simboloBateria(bateria.porcentaje),
							titulo: "Batería",
							valor: textoBateria(bateria),
							progreso: Double(bateria.porcentaje) / 100
						)
					}
					datoChico(
						simbolo: "arrow.up.arrow.down",
						titulo: "Red",
						valor: "↓ \(MonitorSistema.velocidad(monitor.bajada))  ↑ \(MonitorSistema.velocidad(monitor.subida))",
						progreso: nil
					)
				}
			}
			.frame(width: 380)
			Rectangle()
				.fill(Color.white.opacity(0.1))
				.frame(width: 1)
			VStack(alignment: .leading, spacing: 5) {
				Text("Lo que más consume")
					.font(.system(size: 12, weight: .semibold))
					.foregroundStyle(.white.opacity(0.85))
				if monitor.procesos.isEmpty {
					Text("Midiendo…")
						.font(.system(size: 11))
						.foregroundStyle(.white.opacity(0.4))
				}
				ForEach(monitor.procesos) { proceso in
					FilaProceso(proceso: proceso)
				}
				Spacer(minLength: 0)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		}
	}

	private func datoChico(simbolo: String, titulo: String, valor: String, progreso: Double?) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(spacing: 5) {
				Image(systemName: simbolo)
					.font(.system(size: 10, weight: .semibold))
					.foregroundStyle(.white.opacity(0.6))
				Text(titulo.uppercased())
					.font(.system(size: 8.5, weight: .bold))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(0.45))
			}
			Text(valor)
				.font(.system(size: 10.5, weight: .semibold).monospacedDigit())
				.foregroundStyle(.white.opacity(0.9))
				.lineLimit(1)
				.minimumScaleFactor(0.8)
			if let progreso {
				GeometryReader { geometria in
					ZStack(alignment: .leading) {
						Capsule().fill(Color.white.opacity(0.12))
						Capsule()
							.fill(ColorCarga.para(progreso * 100))
							.frame(width: geometria.size.width * min(1, max(0, progreso)))
					}
				}
				.frame(height: 3)
			}
		}
		.padding(9)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(Color.white.opacity(0.06)))
	}

	private func simboloBateria(_ porcentaje: Int) -> String {
		switch porcentaje {
		case 76...: return "battery.100"
		case 51...75: return "battery.75"
		case 26...50: return "battery.50"
		case 11...25: return "battery.25"
		default: return "battery.0"
		}
	}

	private func textoBateria(_ bateria: Bateria) -> String {
		var texto = "\(bateria.porcentaje)%"
		if let minutos = bateria.minutosRestantes {
			texto += String(format: " · %d:%02d", minutos / 60, minutos % 60)
		} else if bateria.enchufada {
			texto += bateria.cargando ? " · cargando" : " · enchufada"
		}
		return texto
	}
}

enum ColorCarga {
	static func para(_ porcentaje: Double) -> Color {
		if porcentaje >= 85 { return Color(red: 1, green: 0.32, blue: 0.3) }
		if porcentaje >= 60 { return Color.orange }
		return EstadoNotch.verde
	}
}

struct TarjetaMedidor: View {
	let titulo: String
	let valor: Double
	let detalle: String
	let historial: [Double]

	var body: some View {
		HStack(spacing: 10) {
			ZStack {
				Circle()
					.stroke(Color.white.opacity(0.1), lineWidth: 5)
				Circle()
					.trim(from: 0, to: valor / 100)
					.stroke(ColorCarga.para(valor), style: StrokeStyle(lineWidth: 5, lineCap: .round))
					.rotationEffect(.degrees(-90))
					.animation(.easeOut(duration: 0.6), value: valor)
				Text("\(Int(valor.rounded()))%")
					.font(.system(size: 12, weight: .bold, design: .rounded).monospacedDigit())
					.foregroundStyle(.white)
					.contentTransition(.numericText())
					.animation(.easeOut(duration: 0.3), value: Int(valor.rounded()))
			}
			.frame(width: 50, height: 50)
			VStack(alignment: .leading, spacing: 3) {
				Text(titulo)
					.font(.system(size: 12, weight: .semibold))
					.foregroundStyle(.white)
				Text(detalle)
					.font(.system(size: 9.5))
					.foregroundStyle(.white.opacity(0.5))
					.lineLimit(1)
				Grafico(valores: historial, color: ColorCarga.para(valor))
					.frame(height: 22)
			}
		}
		.padding(10)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.white.opacity(0.06)))
	}
}

struct Grafico: View {
	let valores: [Double]
	let color: Color

	var body: some View {
		GeometryReader { geometria in
			let paso = geometria.size.width / CGFloat(max(1, valores.count - 1))
			let puntos = valores.enumerated().map { indice, valor in
				CGPoint(x: CGFloat(indice) * paso, y: geometria.size.height * (1 - CGFloat(min(100, valor)) / 100))
			}
			ZStack {
				Path { camino in
					guard let primero = puntos.first else { return }
					camino.move(to: CGPoint(x: primero.x, y: geometria.size.height))
					puntos.forEach { camino.addLine(to: $0) }
					camino.addLine(to: CGPoint(x: puntos.last?.x ?? 0, y: geometria.size.height))
					camino.closeSubpath()
				}
				.fill(LinearGradient(colors: [color.opacity(0.35), color.opacity(0)], startPoint: .top, endPoint: .bottom))
				Path { camino in
					guard let primero = puntos.first else { return }
					camino.move(to: primero)
					puntos.dropFirst().forEach { camino.addLine(to: $0) }
				}
				.stroke(color, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
			}
		}
	}
}

struct FilaProceso: View {
	let proceso: ProcesoPesado

	var body: some View {
		HStack(spacing: 8) {
			Group {
				if let icono = proceso.icono {
					Image(nsImage: icono)
						.resizable()
						.aspectRatio(contentMode: .fit)
				} else {
					Image(systemName: "gearshape.2")
						.font(.system(size: 10))
						.foregroundStyle(.white.opacity(0.5))
				}
			}
			.frame(width: 18, height: 18)
			Text(proceso.nombre)
				.font(.system(size: 11.5, weight: .medium))
				.foregroundStyle(.white.opacity(0.9))
				.lineLimit(1)
				.truncationMode(.tail)
				.layoutPriority(1)
			Spacer(minLength: 4)
			Text(proceso.memoriaMB >= 1024 ? String(format: "%.1f GB", proceso.memoriaMB / 1024) : String(format: "%.0f MB", proceso.memoriaMB))
				.font(.system(size: 10).monospacedDigit())
				.foregroundStyle(.white.opacity(0.4))
				.lineLimit(1)
				.fixedSize()
			Text(String(format: "%.0f%%", proceso.cpu))
				.font(.system(size: 11, weight: .semibold).monospacedDigit())
				.foregroundStyle(ColorCarga.para(proceso.cpu * 2))
				.frame(width: 34, alignment: .trailing)
		}
		.frame(height: 22)
	}
}
