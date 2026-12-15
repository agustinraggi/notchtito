import SwiftUI

struct PulsoMusical: View {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	@ObservedObject var traza: TrazaRitmo

	var body: some View {
		Canvas { contexto, tamano in
			let muestras = reducirMovimiento ? [] : traza.muestras
			let fin = muestras.last?.instante ?? 0
			let eje = tamano.height * 0.57
			var linea = Path()
			linea.move(to: CGPoint(x: 0, y: eje))
			for (indice, muestra) in muestras.enumerated() {
				let x = min(tamano.width, max(0, tamano.width * (1 - (fin - muestra.instante) / 2.4)))
				let direccion = indice.isMultiple(of: 2) ? -1.0 : 1.0
				let y = eje + direccion * CGFloat(muestra.nivel) * tamano.height * 0.32
				if muestra.golpe {
					linea.addLine(to: CGPoint(x: max(0, x - 3), y: eje))
					linea.addLine(to: CGPoint(x: max(0, x - 1.5), y: tamano.height * 0.18))
					linea.addLine(to: CGPoint(x: x, y: tamano.height * 0.86))
				} else {
					linea.addLine(to: CGPoint(x: x, y: y))
				}
			}
			if muestras.isEmpty { linea.addLine(to: CGPoint(x: tamano.width, y: eje)) }
			let verde = EstadoNotch.verde
			contexto.stroke(
				linea,
				with: .linearGradient(
					Gradient(colors: [verde.opacity(0.12), verde.opacity(muestras.isEmpty ? 0.38 : 1)]),
					startPoint: .zero, endPoint: CGPoint(x: tamano.width, y: 0)
				),
				style: StrokeStyle(lineWidth: 1.15, lineCap: .round, lineJoin: .round)
			)
		}
		.accessibilityHidden(true)
		.allowsHitTesting(false)
	}
}
