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
		linea.lineWidth = 1.15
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
		let eje = tamano.height * 0.43
		let ruta = CGMutablePath()
		ruta.move(to: CGPoint(x: 0, y: eje))
		let activa = !reducirMovimiento && !muestras.isEmpty
		if activa, let fin = muestras.last?.instante {
			for (indice, muestra) in muestras.enumerated() {
				let x = tamano.width * (1 - (fin - muestra.instante) / 2.4)
				let direccion = indice.isMultiple(of: 2) ? 1.0 : -1.0
				let y = eje + direccion * CGFloat(muestra.nivel) * tamano.height * 0.32
				if muestra.golpe {
					ruta.addLine(to: CGPoint(x: max(0, x - 3), y: eje))
					ruta.addLine(to: CGPoint(x: max(0, x - 1.5), y: tamano.height * 0.82))
					ruta.addLine(to: CGPoint(x: x, y: tamano.height * 0.14))
				} else {
					ruta.addLine(to: CGPoint(x: x, y: y))
				}
			}
		} else {
			ruta.addLine(to: CGPoint(x: tamano.width, y: eje))
		}
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		linea.path = ruta
		if estiloActivo != activa {
			estiloActivo = activa
			degradado.colors = [verde.withAlphaComponent(0.12).cgColor, verde.withAlphaComponent(activa ? 1 : 0.38).cgColor]
		}
		CATransaction.commit()
	}
}
