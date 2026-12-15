import AppKit
import Combine
import SwiftUI

struct PulsoMusical: NSViewRepresentable {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	let traza: TrazaRitmo

	func makeNSView(context: Context) -> VistaPulso {
		VistaPulso(traza: traza)
	}

	func updateNSView(_ vista: VistaPulso, context: Context) {
		vista.reducirMovimiento = reducirMovimiento
	}
}

final class VistaPulso: NSView {
	private let linea = CAShapeLayer()
	private let degradado = CAGradientLayer()
	private var muestras: [MuestraRitmo] = []
	private var observacion: AnyCancellable?
	private var estiloActivo: Bool?
	private let verde = NSColor(red: 0.12, green: 0.84, blue: 0.38, alpha: 1)
	var reducirMovimiento = false {
		didSet { if oldValue != reducirMovimiento { dibujar() } }
	}

	init(traza: TrazaRitmo) {
		super.init(frame: .zero)
		wantsLayer = true
		linea.fillColor = nil
		linea.strokeColor = NSColor.white.cgColor
		linea.lineWidth = 1.4
		linea.lineCap = .round
		linea.lineJoin = .round
		degradado.startPoint = CGPoint(x: 0, y: 0.5)
		degradado.endPoint = CGPoint(x: 1, y: 0.5)
		degradado.mask = linea
		layer?.addSublayer(degradado)
		observacion = traza.$muestras.sink { [weak self] muestras in
			guard let self else { return }
			self.muestras = muestras
			if !self.reducirMovimiento { self.dibujar() }
		}
	}

	required init?(coder: NSCoder) { nil }

	override func hitTest(_ point: NSPoint) -> NSView? { nil }

	override func layout() {
		super.layout()
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		degradado.frame = bounds
		linea.frame = degradado.bounds
		CATransaction.commit()
		dibujar()
	}

	private func dibujar() {
		let tamano = bounds.size
		guard tamano.width > 0, tamano.height > 0 else { return }
		let eje = tamano.height / 2
		let amplitud = tamano.height * 0.45
		let ruta = CGMutablePath()
		let activa = !reducirMovimiento && !muestras.isEmpty
		var puntos = [CGPoint(x: 0, y: eje)]
		if activa, let fin = muestras.last?.instante {
			for (indice, muestra) in muestras.enumerated() {
				let x = tamano.width * CGFloat(1 - (fin - muestra.instante) / 2.4)
				guard x > 0 else { continue }
				let direccion: CGFloat = indice.isMultiple(of: 2) ? 1 : -1
				let fuerza = min(1, CGFloat(muestra.nivel) * (muestra.golpe ? 1.8 : 1))
				puntos.append(CGPoint(x: x, y: eje + direccion * fuerza * amplitud))
			}
		}
		puntos.append(CGPoint(x: tamano.width, y: eje))
		ruta.move(to: puntos[0])
		for indice in 1..<puntos.count {
			let anterior = puntos[indice - 1]
			let actual = puntos[indice]
			let medio = CGPoint(x: (anterior.x + actual.x) / 2, y: (anterior.y + actual.y) / 2)
			ruta.addQuadCurve(to: medio, control: anterior)
		}
		ruta.addLine(to: puntos[puntos.count - 1])
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		linea.path = ruta
		if estiloActivo != activa {
			estiloActivo = activa
			let intensidad: CGFloat = activa ? 1 : 0.38
			degradado.colors = [
				verde.withAlphaComponent(0).cgColor,
				verde.withAlphaComponent(0.55 * intensidad).cgColor,
				verde.withAlphaComponent(intensidad).cgColor,
				verde.withAlphaComponent(0.7 * intensidad).cgColor
			]
			degradado.locations = [0, 0.3, 0.85, 1]
		}
		CATransaction.commit()
	}
}
