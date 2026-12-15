import AppKit
import Combine
import SwiftUI

struct PulsoMusical: NSViewRepresentable {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	let traza: TrazaRitmo
	let activo: Bool
	let pausado: Bool

	func makeNSView(context: Context) -> VistaPulso {
		VistaPulso(traza: traza)
	}

	func updateNSView(_ vista: VistaPulso, context: Context) {
		vista.configurar(activo: activo, pausado: pausado, reducirMovimiento: reducirMovimiento)
	}
}

final class VistaPulso: NSView {
	private static let alturasReposo: [[Double]] = [
		[0.35, 0.8, 0.45, 0.95, 0.35],
		[0.6, 0.3, 0.9, 0.5, 0.6],
		[0.9, 0.55, 0.35, 0.8, 0.9],
		[0.45, 0.95, 0.6, 0.3, 0.45],
		[0.7, 0.4, 0.85, 0.55, 0.7]
	]
	private let barras = (0..<5).map { _ in CALayer() }
	private var observacion: AnyCancellable?
	private var activo = false
	private var pausado = false
	private var reducirMovimiento = false
	private var enVivo = false
	private var ultimoInstante: TimeInterval = 0

	init(traza: TrazaRitmo) {
		super.init(frame: .zero)
		wantsLayer = true
		let verde = NSColor(red: 0.12, green: 0.84, blue: 0.38, alpha: 1).cgColor
		for barra in barras {
			barra.backgroundColor = verde
			barra.transform = CATransform3DMakeScale(1, 0.3, 1)
			layer?.addSublayer(barra)
		}
		observacion = traza.$muestras.sink { [weak self] muestras in
			self?.recibir(muestras)
		}
	}

	required init?(coder: NSCoder) { nil }

	override func hitTest(_ point: NSPoint) -> NSView? { nil }

	override func layout() {
		super.layout()
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		let ancho: CGFloat = 3
		let separacion: CGFloat = 2.5
		let alto = bounds.height
		let total = CGFloat(barras.count) * ancho + CGFloat(barras.count - 1) * separacion
		let inicio = bounds.midX - total / 2
		for (indice, barra) in barras.enumerated() {
			barra.bounds = CGRect(x: 0, y: 0, width: ancho, height: alto)
			barra.cornerRadius = ancho / 2
			barra.position = CGPoint(x: inicio + CGFloat(indice) * (ancho + separacion) + ancho / 2, y: bounds.midY)
		}
		CATransaction.commit()
	}

	func configurar(activo: Bool, pausado: Bool, reducirMovimiento: Bool) {
		guard activo != self.activo || pausado != self.pausado || reducirMovimiento != self.reducirMovimiento else { return }
		self.activo = activo
		self.pausado = pausado
		self.reducirMovimiento = reducirMovimiento
		actualizarReposo()
	}

	private var animable: Bool { activo && !pausado && !reducirMovimiento }

	private func recibir(_ muestras: [MuestraRitmo]) {
		guard let ultima = muestras.last, ultima.instante != ultimoInstante else {
			if muestras.isEmpty && enVivo {
				enVivo = false
				actualizarReposo()
			}
			return
		}
		ultimoInstante = ultima.instante
		guard animable else { return }
		if !enVivo {
			enVivo = true
			barras.forEach { $0.removeAnimation(forKey: "reposo") }
		}
		let recientes = Array(muestras.suffix(barras.count))
		CATransaction.begin()
		CATransaction.setAnimationDuration(0.12)
		CATransaction.setAnimationTimingFunction(CAMediaTimingFunction(name: .easeOut))
		for (indice, barra) in barras.enumerated() {
			let muestra = recientes[min(recientes.count - 1, (indice * 2 + 1) % recientes.count)]
			let centro = 1 - abs(CGFloat(indice) - 2) * 0.15
			let fuerza = min(1, CGFloat(muestra.nivel) * (muestra.golpe ? 1.6 : 1.1) * centro)
			barra.transform = CATransform3DMakeScale(1, 0.22 + 0.78 * fuerza, 1)
		}
		CATransaction.commit()
	}

	private func actualizarReposo() {
		guard !enVivo || !animable else { return }
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		for (indice, barra) in barras.enumerated() {
			barra.removeAnimation(forKey: "reposo")
			barra.transform = CATransform3DMakeScale(1, animable ? 0.4 : 0.25, 1)
			barra.opacity = activo ? 1 : 0.5
			guard animable else { continue }
			let salto = CAKeyframeAnimation(keyPath: "transform.scale.y")
			salto.values = Self.alturasReposo[indice]
			salto.duration = 1.1 + Double(indice) * 0.07
			salto.repeatCount = .infinity
			salto.calculationMode = .cubic
			barra.add(salto, forKey: "reposo")
		}
		CATransaction.commit()
		if !animable { enVivo = false }
	}
}
