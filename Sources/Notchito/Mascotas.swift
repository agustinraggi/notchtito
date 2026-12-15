import AppKit
import SwiftUI

enum AnimacionParte {
	case bamboleo
	case luz
	case respirar
	case orejas
}

struct Parte {
	let camino: CGPath
	var relleno: NSColor?
	var trazo: NSColor?
	var grosor: CGFloat = 1.4
	var animaciones: [AnimacionParte] = []
	var pivote: CGPoint?
}

struct DisenoMascota {
	let partes: [Parte]
	let ojos: [CGPath]
	let colorOjos: NSColor
	let colorOjosMusica: NSColor
	var brillo = false
	var escaner = false
	var mueveMirada = true
	var flotacion: CGFloat = 0.5
}

enum TipoReaccion {
	case saludo
	case giro
	case comer
	case alerta
	case reverencia
	case respiracion
	case fuerza
	case cambioTema
	case escanear
	case concentracion
	case curiosidad
}

struct Reaccion: Equatable {
	let tipo: TipoReaccion
	let id: Int
}

enum TipoMascota: String, CaseIterable, Identifiable {
	case lordByte
	case pixel
	case michi
	case bip
	case boo
	case centinela

	var id: String { rawValue }

	var nombre: String {
		switch self {
		case .lordByte: return "Darth Vader"
		case .pixel: return "Pixel"
		case .michi: return "Michi"
		case .bip: return "Bip"
		case .boo: return "Boo"
		case .centinela: return "Centinela"
		}
	}

	var diseno: DisenoMascota {
		let blanco = NSColor.white.withAlphaComponent(0.92)
		let verde = NSColor(red: 0.12, green: 0.84, blue: 0.38, alpha: 1)
		let rojo = NSColor(red: 1, green: 0.16, blue: 0.22, alpha: 1)
		switch self {
		case .lordByte:
			let casco = CGMutablePath()
			casco.move(to: CGPoint(x: 2.1, y: 2.4))
			casco.addQuadCurve(to: CGPoint(x: 4.3, y: 10.3), control: CGPoint(x: 3.8, y: 5.3))
			casco.addCurve(to: CGPoint(x: 19.7, y: 10.3), control1: CGPoint(x: 4.8, y: 19.5), control2: CGPoint(x: 19.2, y: 19.5))
			casco.addQuadCurve(to: CGPoint(x: 21.9, y: 2.4), control: CGPoint(x: 20.2, y: 5.3))
			casco.addLine(to: CGPoint(x: 16.4, y: 1.9))
			casco.addLine(to: CGPoint(x: 7.6, y: 1.9))
			casco.closeSubpath()
			let frente = CGMutablePath()
			frente.move(to: CGPoint(x: 5.9, y: 12.5))
			frente.addQuadCurve(to: CGPoint(x: 18.1, y: 12.5), control: CGPoint(x: 12, y: 15.7))
			let rejilla = CGMutablePath()
			for (x, alto) in [(10.7, 4.6), (12, 5.7), (13.3, 4.6)] {
				rejilla.move(to: CGPoint(x: x, y: 3.35))
				rejilla.addLine(to: CGPoint(x: x, y: alto))
			}
			let acero = NSColor(white: 0.47, alpha: 1)
			return DisenoMascota(
				partes: [
					Parte(camino: casco, relleno: NSColor(white: 0.13, alpha: 1), trazo: NSColor(white: 0.58, alpha: 1), grosor: 0.95),
					Parte(camino: frente, trazo: acero, grosor: 0.75),
					Parte(camino: linea(12, 16.8, 12, 13.8), trazo: acero, grosor: 0.75),
					Parte(camino: poligono([(5.8, 11.6), (12, 11), (18.2, 11.6), (17.5, 6.1), (15.6, 2.2), (8.4, 2.2), (6.5, 6.1)]), relleno: .black, trazo: acero, grosor: 0.7),
					Parte(camino: poligono([(6.9, 7.4), (10.6, 8), (8.5, 4.1)]), relleno: NSColor(white: 0.31, alpha: 1)),
					Parte(camino: poligono([(17.1, 7.4), (13.4, 8), (15.5, 4.1)]), relleno: NSColor(white: 0.31, alpha: 1)),
					Parte(camino: poligono([(12, 8.1), (15.3, 2.6), (8.7, 2.6)]), relleno: .black, trazo: acero, grosor: 0.7),
					Parte(camino: rejilla, trazo: rojo, grosor: 0.62, animaciones: [.respirar])
				],
				ojos: [
					poligono([(6.9, 10.5), (10.9, 9.8), (10.3, 8.8), (7.7, 9)]),
					poligono([(17.1, 10.5), (13.1, 9.8), (13.7, 8.8), (16.3, 9)])
				],
				colorOjos: rojo,
				colorOjosMusica: NSColor(red: 0.78, green: 0.36, blue: 1, alpha: 1),
				brillo: true,
				mueveMirada: false,
				flotacion: 0.3
			)
		case .pixel:
			return DisenoMascota(
				partes: [Parte(camino: rr(2, 2, 20, 14, 7), trazo: blanco, grosor: 1.5)],
				ojos: [rr(7, 6.8, 2.8, 4.4, 1.4), rr(14.2, 6.8, 2.8, 4.4, 1.4)],
				colorOjos: .white,
				colorOjosMusica: verde
			)
		case .michi:
			let bigotes = CGMutablePath()
			for (a, b, c, d) in [(3.2, 6.4, 7.0, 6.9), (3.2, 5.0, 7.0, 5.6), (20.8, 6.4, 17.0, 6.9), (20.8, 5.0, 17.0, 5.6)] {
				bigotes.move(to: CGPoint(x: a, y: b))
				bigotes.addLine(to: CGPoint(x: c, y: d))
			}
			return DisenoMascota(
				partes: [
					Parte(camino: poligono([(4.3, 12.6), (5.6, 17), (9.4, 13.9)]), relleno: .black, trazo: blanco, grosor: 1.3, animaciones: [.orejas], pivote: CGPoint(x: 6.5, y: 13.2)),
					Parte(camino: poligono([(19.7, 12.6), (18.4, 17), (14.6, 13.9)]), relleno: .black, trazo: blanco, grosor: 1.3, animaciones: [.orejas], pivote: CGPoint(x: 17.5, y: 13.2)),
					Parte(camino: rr(2, 2, 20, 12, 6), trazo: blanco, grosor: 1.5),
					Parte(camino: poligono([(11.1, 6.3), (12.9, 6.3), (12, 5.2)]), relleno: NSColor(red: 1, green: 0.55, blue: 0.7, alpha: 1)),
					Parte(camino: bigotes, trazo: blanco.withAlphaComponent(0.45), grosor: 0.6)
				],
				ojos: [circulo(8.4, 8.9, 1.5), circulo(15.6, 8.9, 1.5)],
				colorOjos: NSColor(red: 1, green: 0.84, blue: 0.3, alpha: 1),
				colorOjosMusica: NSColor(red: 1, green: 0.45, blue: 0.75, alpha: 1)
			)
		case .bip:
			let celeste = NSColor(red: 0.55, green: 0.9, blue: 1, alpha: 1)
			return DisenoMascota(
				partes: [
					Parte(camino: linea(12, 13, 12, 15.4), trazo: blanco, grosor: 1.2, animaciones: [.bamboleo], pivote: CGPoint(x: 12, y: 13)),
					Parte(camino: circulo(12, 16.4, 1.3), relleno: NSColor(red: 1, green: 0.6, blue: 0.2, alpha: 1), animaciones: [.bamboleo, .luz], pivote: CGPoint(x: 12, y: 13)),
					Parte(camino: rr(3, 2, 18, 11, 3), trazo: celeste, grosor: 1.5),
					Parte(camino: rr(10, 4.2, 4, 1, 0.5), relleno: blanco.withAlphaComponent(0.6))
				],
				ojos: [rr(7.2, 6.4, 3, 3.2, 0.9), rr(13.8, 6.4, 3, 3.2, 0.9)],
				colorOjos: celeste,
				colorOjosMusica: verde
			)
		case .boo:
			let cuerpo = CGMutablePath()
			cuerpo.move(to: CGPoint(x: 4, y: 3))
			cuerpo.addLine(to: CGPoint(x: 4, y: 10))
			cuerpo.addCurve(to: CGPoint(x: 20, y: 10), control1: CGPoint(x: 4, y: 17.6), control2: CGPoint(x: 20, y: 17.6))
			cuerpo.addLine(to: CGPoint(x: 20, y: 3))
			var x: CGFloat = 20
			var arriba = true
			while x > 4.1 {
				cuerpo.addQuadCurve(to: CGPoint(x: x - 2.667, y: 3), control: CGPoint(x: x - 1.333, y: arriba ? 4.5 : 1.5))
				x -= 2.667
				arriba.toggle()
			}
			cuerpo.closeSubpath()
			return DisenoMascota(
				partes: [Parte(camino: cuerpo, relleno: NSColor.white.withAlphaComponent(0.93))],
				ojos: [elipse(8.3, 8.2, 2.4, 3.6), elipse(13.3, 8.2, 2.4, 3.6)],
				colorOjos: NSColor(white: 0.08, alpha: 1),
				colorOjosMusica: NSColor(red: 0.5, green: 0.2, blue: 0.9, alpha: 1),
				flotacion: 1.1
			)
		case .centinela:
			return DisenoMascota(
				partes: [
					Parte(camino: rr(2, 4, 20, 10, 5), relleno: NSColor(white: 0.12, alpha: 1), trazo: NSColor(white: 0.7, alpha: 1), grosor: 1.2),
					Parte(camino: rr(4.5, 7.5, 15, 3, 1.5), relleno: .black)
				],
				ojos: [rr(10.4, 8, 3.2, 2, 1)],
				colorOjos: NSColor(red: 1, green: 0.35, blue: 0.15, alpha: 1),
				colorOjosMusica: verde,
				brillo: true,
				escaner: true,
				flotacion: 0.4
			)
		}
	}

	private func rr(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath {
		CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)
	}

	private func circulo(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath {
		CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil)
	}

	private func elipse(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
		CGPath(ellipseIn: CGRect(x: x, y: y, width: w, height: h), transform: nil)
	}

	private func linea(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat) -> CGPath {
		let camino = CGMutablePath()
		camino.move(to: CGPoint(x: x1, y: y1))
		camino.addLine(to: CGPoint(x: x2, y: y2))
		return camino
	}

	private func poligono(_ puntos: [(CGFloat, CGFloat)]) -> CGPath {
		let camino = CGMutablePath()
		camino.addLines(between: puntos.map { CGPoint(x: $0.0, y: $0.1) })
		camino.closeSubpath()
		return camino
	}
}

class VistaAnimada: NSView {
	private var pausada = false

	override init(frame: NSRect) {
		super.init(frame: frame)
		layer = CALayer()
		wantsLayer = true
	}

	required init?(coder: NSCoder) { nil }

	func pausar(_ valor: Bool) {
		guard valor != pausada, let capa = layer else { return }
		pausada = valor
		if valor {
			let tiempo = capa.convertTime(CACurrentMediaTime(), from: nil)
			capa.speed = 0
			capa.timeOffset = tiempo
		} else {
			let pausadoEn = capa.timeOffset
			capa.speed = 1
			capa.timeOffset = 0
			capa.beginTime = 0
			capa.beginTime = capa.convertTime(CACurrentMediaTime(), from: nil) - pausadoEn
		}
	}
}

final class VistaMascota: VistaAnimada {
	var ultimaReaccion = 0
	var alInteractuar: ((TipoReaccion) -> Void)? {
		didSet {
			if (oldValue == nil) != (alInteractuar == nil) { updateTrackingAreas() }
		}
	}
	var reducirMovimiento = false
	private var tipo: TipoMascota?
	private let aura = CAShapeLayer()
	private let seguimiento = CALayer()
	private let reacciones = CALayer()
	private let cuerpo = CALayer()
	private let ojos = CALayer()
	private var capasPartes: [(CAShapeLayer, Parte)] = []
	private var capasOjos: [(CAShapeLayer, CGPath)] = []
	private var zetas: CATextLayer?
	private var escala: CGFloat = 0
	private var pendientes = false
	private var quiereBailar = false
	private var quiereDormir = false
	private var bailandoAplicado = false
	private var durmiendoAplicado = false
	private let ritmo = Double.random(in: 0.85...1.2)
	private var seguimientoCursor: NSTrackingArea?
	private var inicioGesto: NSPoint?
	private var arrastrando = false
	private var mantuvoPresionado = false
	private var tareaPresion: DispatchWorkItem?

	override init(frame: NSRect) {
		super.init(frame: frame)
		aura.fillColor = nil
		aura.strokeColor = NSColor.systemPurple.cgColor
		aura.opacity = 0
		layer?.addSublayer(aura)
		layer?.addSublayer(seguimiento)
		seguimiento.addSublayer(reacciones)
		reacciones.addSublayer(cuerpo)
	}

	required init?(coder: NSCoder) { nil }

	private var diseno: DisenoMascota?

	func configurar(_ nuevo: TipoMascota) {
		guard nuevo != tipo else { return }
		tipo = nuevo
		let d = nuevo.diseno
		diseno = d
		cuerpo.sublayers?.forEach { $0.removeFromSuperlayer() }
		ojos.sublayers?.forEach { $0.removeFromSuperlayer() }
		cuerpo.removeAllAnimations()
		reacciones.removeAllAnimations()
		aura.removeAllAnimations()
		ojos.removeAllAnimations()
		zetas = nil
		capasPartes = d.partes.map { parte in
			let capa = CAShapeLayer()
			capa.fillColor = parte.relleno?.cgColor ?? NSColor.clear.cgColor
			capa.strokeColor = parte.trazo?.cgColor
			capa.lineCap = .round
			capa.lineJoin = .round
			cuerpo.addSublayer(capa)
			return (capa, parte)
		}
		cuerpo.addSublayer(ojos)
		capasOjos = d.ojos.map { camino in
			let capa = CAShapeLayer()
			capa.fillColor = d.colorOjos.cgColor
			if d.brillo {
				capa.shadowColor = d.colorOjos.cgColor
				capa.shadowOffset = .zero
				capa.shadowOpacity = 0.9
			}
			ojos.addSublayer(capa)
			return (capa, camino)
		}
		bailandoAplicado = false
		durmiendoAplicado = false
		pendientes = true
		needsLayout = true
	}

	func actualizar(bailando: Bool, durmiendo: Bool) {
		quiereBailar = bailando
		quiereDormir = durmiendo
		aplicarEstado()
	}

	override func layout() {
		super.layout()
		guard let d = diseno, bounds.width > 0, bounds.height > 0 else { return }
		let nuevaEscala = max(0.4, min(bounds.width / 24, bounds.height / 18))
		if nuevaEscala != escala {
			escala = nuevaEscala
			pendientes = true
		}
		let e = escala
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		aura.frame = bounds
		let radio = 6.7 * e
		aura.path = CGPath(ellipseIn: CGRect(x: bounds.midX - radio, y: bounds.midY - radio, width: 2 * radio, height: 2 * radio), transform: nil)
		aura.lineWidth = max(1, e / 3)
		seguimiento.bounds = bounds
		seguimiento.position = CGPoint(x: bounds.midX, y: bounds.midY)
		reacciones.frame = bounds
		cuerpo.bounds = CGRect(x: 0, y: 0, width: 24 * e, height: 18 * e)
		cuerpo.position = CGPoint(x: bounds.midX, y: bounds.midY)
		ojos.frame = cuerpo.bounds
		if pendientes {
			var escalar = CGAffineTransform(scaleX: e, y: e)
			for (capa, parte) in capasPartes {
				capa.bounds = cuerpo.bounds
				let pivote = parte.pivote ?? CGPoint(x: 12, y: 9)
				capa.anchorPoint = CGPoint(x: pivote.x / 24, y: pivote.y / 18)
				capa.position = CGPoint(x: pivote.x * e, y: pivote.y * e)
				capa.path = parte.camino.copy(using: &escalar)
				capa.lineWidth = parte.grosor * e
			}
			for (capa, camino) in capasOjos {
				let caja = camino.boundingBox
				var mover = CGAffineTransform(translationX: -caja.minX, y: -caja.minY).concatenating(CGAffineTransform(scaleX: e, y: e))
				capa.bounds = CGRect(x: 0, y: 0, width: caja.width * e, height: caja.height * e)
				capa.path = camino.copy(using: &mover)
				capa.position = CGPoint(x: caja.midX * e, y: caja.midY * e)
				capa.shadowRadius = 1.8 * e
			}
		}
		CATransaction.commit()
		if pendientes {
			pendientes = false
			animacionesBase(d)
			bailandoAplicado = false
			durmiendoAplicado = false
		}
		aplicarEstado()
	}

	func reaccionar(_ reaccion: TipoReaccion) {
		guard let d = diseno, escala > 0 else { return }
		reacciones.removeAllAnimations()
		aura.removeAllAnimations()
		for (capa, _) in capasOjos { capa.removeAnimation(forKey: "reaccion-destello") }
		if reducirMovimiento {
			iluminarVisor(d, color: .white, duracion: 0.55)
			return
		}
		let e = escala
		switch reaccion {
		case .saludo:
			let salto = CAKeyframeAnimation(keyPath: "transform.translation.y")
			salto.values = [0, 3.2 * e, 0, 1.2 * e, 0]
			salto.keyTimes = [0, 0.3, 0.55, 0.75, 1]
			salto.duration = 0.65
			salto.isAdditive = true
			reacciones.add(salto, forKey: "reaccion-salto")
			let estirar = CAKeyframeAnimation(keyPath: "transform.scale.x")
			estirar.values = [0, -0.08, 0.1, -0.04, 0]
			estirar.duration = 0.65
			estirar.isAdditive = true
			reacciones.add(estirar, forKey: "reaccion-estirar")
		case .giro:
			let giro = CABasicAnimation(keyPath: "transform.rotation.z")
			giro.fromValue = 0
			giro.toValue = -2 * Double.pi
			giro.duration = 0.75
			giro.isAdditive = true
			giro.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
			reacciones.add(giro, forKey: "reaccion-giro")
			let salto = CAKeyframeAnimation(keyPath: "transform.translation.y")
			salto.values = [0, 2.4 * e, 0]
			salto.duration = 0.75
			salto.isAdditive = true
			reacciones.add(salto, forKey: "reaccion-salto")
		case .comer:
			let tragar = CAKeyframeAnimation(keyPath: "transform.scale")
			tragar.values = [0, 0.22, -0.14, 0.06, 0]
			tragar.keyTimes = [0, 0.25, 0.5, 0.75, 1]
			tragar.duration = 0.6
			tragar.isAdditive = true
			reacciones.add(tragar, forKey: "reaccion-tragar")
		case .alerta:
			let sacudir = CAKeyframeAnimation(keyPath: "transform.translation.x")
			sacudir.values = [0, -1.4 * e, 1.4 * e, -1.4 * e, 1.4 * e, -0.7 * e, 0]
			sacudir.duration = 0.55
			sacudir.isAdditive = true
			reacciones.add(sacudir, forKey: "reaccion-sacudir")
			iluminarVisor(d, color: .systemOrange, duracion: 1.3)
		case .reverencia:
			animarReaccion("transform.rotation.z", [0, -0.22, -0.22, 0.07, 0], durante: 0.8)
			animarReaccion("transform.translation.y", [0, -1.6 * e, -1.6 * e, 0.5 * e, 0], durante: 0.8)
		case .respiracion:
			animarReaccion("transform.scale", [0, 0.1, 0, 0.08, 0], durante: 2.2)
			iluminarVisor(d, color: .systemRed, duracion: 2.2)
		case .fuerza:
			animarReaccion("transform.translation.y", [0, 3.6 * e, 3.2 * e, 3.6 * e, 0], durante: 1.25)
			animarReaccion("transform.rotation.z", [0, -0.12, 0.12, -0.06, 0], durante: 1.25)
			iluminarVisor(d, color: .systemPurple, duracion: 1.25)
			if alInteractuar != nil { expandirAura() }
		case .cambioTema:
			animarReaccion("transform.translation.y", [0, 2.2 * e, -0.4 * e, 0.7 * e, 0], durante: 0.46)
			animarReaccion("transform.rotation.z", [0, -0.14, 0.08, -0.03, 0], durante: 0.46)
			iluminarVisor(d, color: .white, duracion: 0.46)
		case .escanear:
			animarReaccion("transform.translation.x", [0, -2.5 * e, -1.8 * e, 2.5 * e, 2.1 * e, 0], durante: 1.35)
			animarReaccion("transform.rotation.z", [0, 0.1, 0.1, -0.1, -0.1, 0], durante: 1.35)
			iluminarVisor(d, color: .systemCyan, duracion: 1.35)
		case .concentracion:
			animarReaccion("transform.scale", [0, 0.13, 0.07, 0], durante: 0.9)
			animarReaccion("transform.translation.y", [0, 1.4 * e, -0.7 * e, 0], durante: 0.9)
			iluminarVisor(d, color: .systemRed, duracion: 0.9)
		case .curiosidad:
			animarReaccion("transform.rotation.z", [0, -0.19, -0.19, 0.12, 0], durante: 1.2)
			animarReaccion("transform.translation.y", [0, 0.7 * e, 0.9 * e, 0], durante: 1.2)
			iluminarVisor(d, color: .systemPurple, duracion: 1.2)
		}
	}

	private func expandirAura() {
		let onda = CABasicAnimation(keyPath: "transform.scale")
		onda.fromValue = 0.65
		onda.toValue = 1.72
		onda.duration = 0.63
		let luz = CAKeyframeAnimation(keyPath: "opacity")
		luz.values = [0, 0.8, 0]
		luz.keyTimes = [0, 0.2, 1]
		luz.duration = onda.duration
		let pulso = CAAnimationGroup()
		pulso.animations = [onda, luz]
		pulso.duration = onda.duration
		pulso.repeatCount = 2
		aura.add(pulso, forKey: "fuerza")
	}

	private func animarReaccion(_ propiedad: String, _ valores: [CGFloat], durante duracion: Double) {
		let animacion = CAKeyframeAnimation(keyPath: propiedad)
		animacion.values = valores
		animacion.duration = duracion
		animacion.isAdditive = true
		animacion.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: valores.count - 1)
		reacciones.add(animacion, forKey: propiedad)
	}

	private func iluminarVisor(_ d: DisenoMascota, color: NSColor, duracion: Double) {
		let base = (bailandoAplicado ? d.colorOjosMusica : d.colorOjos).cgColor
		let destello = CAKeyframeAnimation(keyPath: "fillColor")
		destello.values = [base, color.cgColor, base, color.cgColor, base]
		destello.duration = duracion
		for (capa, _) in capasOjos { capa.add(destello, forKey: "reaccion-destello") }
	}

	override func updateTrackingAreas() {
		super.updateTrackingAreas()
		if let seguimientoCursor { removeTrackingArea(seguimientoCursor) }
		seguimientoCursor = nil
		guard alInteractuar != nil else { return }
		let area = NSTrackingArea(rect: .zero, options: [.activeAlways, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved], owner: self)
		addTrackingArea(area)
		seguimientoCursor = area
	}

	override func acceptsFirstMouse(for event: NSEvent?) -> Bool { alInteractuar != nil }

	override func mouseEntered(with event: NSEvent) { seguirCursor(posicion(event)) }
	override func mouseMoved(with event: NSEvent) { seguirCursor(posicion(event)) }
	override func mouseExited(with event: NSEvent) {
		if inicioGesto == nil { seguirCursor(nil) }
	}

	override func mouseDown(with event: NSEvent) {
		guard alInteractuar != nil else { return super.mouseDown(with: event) }
		inicioGesto = posicion(event)
		arrastrando = false
		mantuvoPresionado = false
		tareaPresion?.cancel()
		let tarea = DispatchWorkItem { [weak self] in
			self?.mantuvoPresionado = true
			self?.alInteractuar?(.respiracion)
		}
		tareaPresion = tarea
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: tarea)
	}

	override func mouseDragged(with event: NSEvent) {
		guard let inicioGesto else { return super.mouseDragged(with: event) }
		let punto = posicion(event)
		if hypot(punto.x - inicioGesto.x, punto.y - inicioGesto.y) > 9 {
			arrastrando = true
			tareaPresion?.cancel()
		}
		seguirCursor(punto)
	}

	override func mouseUp(with event: NSEvent) {
		guard inicioGesto != nil else { return super.mouseUp(with: event) }
		tareaPresion?.cancel()
		tareaPresion = nil
		inicioGesto = nil
		let punto = posicion(event)
		if arrastrando {
			alInteractuar?(.fuerza)
		} else if !mantuvoPresionado && bounds.contains(punto) {
			alInteractuar?(event.clickCount >= 2 ? .giro : .saludo)
		}
		arrastrando = false
		seguirCursor(bounds.contains(punto) ? punto : nil)
	}

	override func viewWillMove(toWindow newWindow: NSWindow?) {
		if newWindow == nil {
			tareaPresion?.cancel()
			inicioGesto = nil
			arrastrando = false
		}
		super.viewWillMove(toWindow: newWindow)
	}

	private func posicion(_ event: NSEvent) -> NSPoint { convert(event.locationInWindow, from: nil) }

	private func seguirCursor(_ punto: NSPoint?) {
		guard bounds.width > 0, bounds.height > 0 else { return }
		let punto = punto ?? CGPoint(x: bounds.midX, y: bounds.midY)
		let x = max(-1, min(1, (punto.x - bounds.midX) / (bounds.width / 2)))
		let y = max(-1, min(1, (punto.y - bounds.midY) / (bounds.height / 2)))
		let distancia: CGFloat = arrastrando ? 16 : 7
		let destino = reducirMovimiento ? CATransform3DIdentity : CATransform3DRotate(
			CATransform3DMakeTranslation(x * distancia, y * distancia, 0), -x * 0.13, 0, 0, 1
		)
		guard !CATransform3DEqualToTransform(seguimiento.transform, destino) else { return }
		let anterior = seguimiento.presentation()?.transform ?? seguimiento.transform
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		seguimiento.transform = destino
		CATransaction.commit()
		if reducirMovimiento {
			seguimiento.removeAnimation(forKey: "cursor")
		} else {
			let animacion = CABasicAnimation(keyPath: "transform")
			animacion.fromValue = NSValue(caTransform3D: anterior)
			animacion.duration = 0.16
			animacion.timingFunction = CAMediaTimingFunction(name: .easeOut)
			seguimiento.add(animacion, forKey: "cursor")
		}
	}

	private func animacionesBase(_ d: DisenoMascota) {
		let e = escala
		cuerpo.removeAllAnimations()
		let flotar = CABasicAnimation(keyPath: "transform.translation.y")
		flotar.fromValue = -d.flotacion * e
		flotar.toValue = d.flotacion * e
		flotar.duration = 1.7 * ritmo
		flotar.autoreverses = true
		flotar.repeatCount = .infinity
		flotar.isAdditive = true
		flotar.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
		cuerpo.add(flotar, forKey: "flotar")
		for (capa, parte) in capasPartes {
			capa.removeAllAnimations()
			for animacion in parte.animaciones {
				switch animacion {
				case .bamboleo:
					let bamboleo = CABasicAnimation(keyPath: "transform.rotation.z")
					bamboleo.fromValue = -0.22
					bamboleo.toValue = 0.22
					bamboleo.duration = 1.1 * ritmo
					bamboleo.autoreverses = true
					bamboleo.repeatCount = .infinity
					bamboleo.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
					capa.add(bamboleo, forKey: "bamboleo")
				case .luz:
					let luz = CAKeyframeAnimation(keyPath: "opacity")
					luz.values = [1, 1, 0.2, 1]
					luz.keyTimes = [0, 0.6, 0.8, 1]
					luz.duration = 1.6
					luz.repeatCount = .infinity
					capa.add(luz, forKey: "luz")
				case .respirar:
					let respirar = CABasicAnimation(keyPath: "opacity")
					respirar.fromValue = 0.25
					respirar.toValue = 1
					respirar.duration = 2.4
					respirar.autoreverses = true
					respirar.repeatCount = .infinity
					respirar.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
					capa.add(respirar, forKey: "respirar")
				case .orejas:
					let orejas = CAKeyframeAnimation(keyPath: "transform.rotation.z")
					let lado: Double = (parte.pivote?.x ?? 12) < 12 ? 1 : -1
					orejas.values = [0, 0, 0.2 * lado, -0.06 * lado, 0.14 * lado, 0, 0]
					orejas.keyTimes = [0, 0.55, 0.59, 0.63, 0.67, 0.72, 1]
					orejas.duration = 4.6 * ritmo
					orejas.repeatCount = .infinity
					capa.add(orejas, forKey: "orejas")
				}
			}
		}
		animarOjos(d)
	}

	private func animarOjos(_ d: DisenoMascota) {
		let e = escala
		ojos.removeAllAnimations()
		for (capa, _) in capasOjos {
			capa.removeAllAnimations()
			capa.transform = CATransform3DIdentity
			if d.brillo {
				let brillo = CABasicAnimation(keyPath: "shadowOpacity")
				brillo.fromValue = 0.3
				brillo.toValue = 1
				brillo.duration = 1.8
				brillo.autoreverses = true
				brillo.repeatCount = .infinity
				capa.add(brillo, forKey: "brillo")
			}
		}
		if d.escaner {
			let escaneo = CABasicAnimation(keyPath: "transform.translation.x")
			escaneo.fromValue = -4.6 * e
			escaneo.toValue = 4.6 * e
			escaneo.duration = 1.3 * ritmo
			escaneo.autoreverses = true
			escaneo.repeatCount = .infinity
			escaneo.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
			ojos.add(escaneo, forKey: "escaneo")
			return
		}
		let parpadeo = CAKeyframeAnimation(keyPath: "transform.scale.y")
		parpadeo.values = [1, 1, 0.1, 1, 1, 0.1, 1, 0.1, 1, 1]
		parpadeo.keyTimes = [0, 0.30, 0.312, 0.324, 0.78, 0.79, 0.80, 0.81, 0.82, 1]
		parpadeo.duration = 6.5 * ritmo
		parpadeo.repeatCount = .infinity
		for (capa, _) in capasOjos { capa.add(parpadeo, forKey: "parpadeo") }
		guard d.mueveMirada else { return }
		let mirada = CAKeyframeAnimation(keyPath: "transform.translation.x")
		mirada.values = [0, 0, 1.6 * e, 1.6 * e, 0, 0, -1.6 * e, -1.6 * e, 0, 0]
		mirada.keyTimes = [0, 0.15, 0.18, 0.35, 0.38, 0.55, 0.58, 0.72, 0.75, 1]
		mirada.duration = 13 * ritmo
		mirada.repeatCount = .infinity
		ojos.add(mirada, forKey: "mirada")
	}

	private func aplicarEstado() {
		guard let d = diseno, escala > 0, !pendientes else { return }
		let e = escala
		if quiereBailar != bailandoAplicado {
			bailandoAplicado = quiereBailar
			let color = (quiereBailar ? d.colorOjosMusica : d.colorOjos).cgColor
			for (capa, _) in capasOjos {
				capa.fillColor = color
				if d.brillo { capa.shadowColor = color }
			}
			if quiereBailar && !reducirMovimiento {
				let rebote = CAKeyframeAnimation(keyPath: "transform.translation.y")
				rebote.values = [0, 1.25 * e, 0, 0.8 * e, 0, 1.5 * e, 0]
				rebote.duration = 1.35
				rebote.repeatCount = .infinity
				rebote.isAdditive = true
				rebote.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 6)
				cuerpo.add(rebote, forKey: "baile")
				let ladeo = CAKeyframeAnimation(keyPath: "transform.rotation.z")
				ladeo.values = [0, -0.13, -0.05, 0.1, 0.02, 0.12, 0]
				ladeo.duration = rebote.duration
				ladeo.repeatCount = .infinity
				ladeo.isAdditive = true
				ladeo.timingFunctions = rebote.timingFunctions
				cuerpo.add(ladeo, forKey: "ladeo")
			} else {
				cuerpo.removeAnimation(forKey: "baile")
				cuerpo.removeAnimation(forKey: "ladeo")
			}
		}
		let dormir = quiereDormir && !quiereBailar
		guard dormir != durmiendoAplicado else { return }
		durmiendoAplicado = dormir
		if dormir {
			ojos.removeAllAnimations()
			for (capa, _) in capasOjos {
				capa.removeAnimation(forKey: "parpadeo")
				capa.transform = CATransform3DMakeScale(1, 0.15, 1)
			}
			let respiro = CABasicAnimation(keyPath: "transform.scale")
			respiro.fromValue = 0
			respiro.toValue = -0.05
			respiro.duration = 2.2
			respiro.autoreverses = true
			respiro.repeatCount = .infinity
			respiro.isAdditive = true
			cuerpo.add(respiro, forKey: "respiro")
			let texto = CATextLayer()
			texto.string = "z"
			texto.font = NSFont.systemFont(ofSize: 6, weight: .bold)
			texto.fontSize = 6 * e
			texto.foregroundColor = NSColor.white.withAlphaComponent(0.8).cgColor
			texto.contentsScale = window?.backingScaleFactor ?? 2
			texto.alignmentMode = .center
			texto.bounds = CGRect(x: 0, y: 0, width: 6 * e, height: 7 * e)
			texto.position = CGPoint(x: 20 * e, y: 14 * e)
			texto.opacity = 0
			let subir = CABasicAnimation(keyPath: "transform.translation")
			subir.fromValue = NSValue(size: .zero)
			subir.toValue = NSValue(size: NSSize(width: 2 * e, height: 5 * e))
			let aparecer = CAKeyframeAnimation(keyPath: "opacity")
			aparecer.values = [0, 1, 0]
			let grupo = CAAnimationGroup()
			grupo.animations = [subir, aparecer]
			grupo.duration = 2.4
			grupo.repeatCount = .infinity
			texto.add(grupo, forKey: "zetas")
			cuerpo.addSublayer(texto)
			zetas = texto
		} else {
			cuerpo.removeAnimation(forKey: "respiro")
			zetas?.removeFromSuperlayer()
			zetas = nil
			animarOjos(d)
		}
	}
}

final class VistaEcualizador: VistaAnimada {
	private let barras = (0..<4).map { _ in CALayer() }
	private var activo = false

	override init(frame: NSRect) {
		super.init(frame: frame)
		for barra in barras {
			barra.backgroundColor = NSColor(red: 0.12, green: 0.84, blue: 0.38, alpha: 1).cgColor
			barra.anchorPoint = CGPoint(x: 0.5, y: 0)
			barra.transform = CATransform3DMakeScale(1, 0.3, 1)
			layer?.addSublayer(barra)
		}
	}

	required init?(coder: NSCoder) { nil }

	override func layout() {
		super.layout()
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		let ancho: CGFloat = 2.6
		let separacion: CGFloat = 2.2
		let alto = min(14, bounds.height * 0.6)
		let total = CGFloat(barras.count) * ancho + CGFloat(barras.count - 1) * separacion
		let inicioX = bounds.midX - total / 2
		let base = bounds.midY - alto / 2
		for (indice, barra) in barras.enumerated() {
			barra.bounds = CGRect(x: 0, y: 0, width: ancho, height: alto)
			barra.cornerRadius = ancho / 2
			barra.position = CGPoint(x: inicioX + CGFloat(indice) * (ancho + separacion) + ancho / 2, y: base)
		}
		CATransaction.commit()
	}

	func actualizar(activo valor: Bool) {
		guard valor != activo else { return }
		activo = valor
		let alturas: [[Double]] = [
			[0.27, 0.98, 0.48, 0.82, 0.35, 1, 0.27],
			[0.44, 0.73, 0.96, 0.4, 0.76, 0.67, 0.44],
			[0.68, 0.37, 0.79, 0.98, 0.5, 0.82, 0.68],
			[0.51, 0.83, 0.35, 0.7, 0.94, 0.46, 0.51]
		]
		for (indice, barra) in barras.enumerated() {
			if valor {
				let salto = CAKeyframeAnimation(keyPath: "transform.scale.y")
				salto.values = alturas[indice]
				salto.duration = 1.35
				salto.repeatCount = .infinity
				salto.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: alturas[indice].count - 1)
				barra.add(salto, forKey: "salto")
			} else {
				barra.removeAnimation(forKey: "salto")
			}
		}
	}
}

struct Mascota: NSViewRepresentable {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	let tipo: TipoMascota
	var bailando = false
	var durmiendo = false
	let pausada: Bool
	var reaccion: Reaccion?
	var alInteractuar: ((TipoReaccion) -> Void)?

	func makeNSView(context: Context) -> VistaMascota {
		let vista = VistaMascota(frame: .zero)
		vista.configurar(tipo)
		vista.ultimaReaccion = reaccion?.id ?? 0
		return vista
	}

	func updateNSView(_ vista: VistaMascota, context: Context) {
		vista.configurar(tipo)
		vista.reducirMovimiento = reducirMovimiento
		vista.alInteractuar = alInteractuar
		vista.actualizar(bailando: bailando, durmiendo: durmiendo)
		vista.pausar(pausada)
		if let reaccion, reaccion.id != vista.ultimaReaccion {
			vista.ultimaReaccion = reaccion.id
			vista.reaccionar(reaccion.tipo)
		}
	}
}

struct Ecualizador: NSViewRepresentable {
	@Environment(\.accessibilityReduceMotion) private var reducirMovimiento
	let activo: Bool
	let pausada: Bool

	func makeNSView(context: Context) -> VistaEcualizador { VistaEcualizador(frame: .zero) }

	func updateNSView(_ vista: VistaEcualizador, context: Context) {
		vista.actualizar(activo: activo && !reducirMovimiento)
		vista.pausar(pausada)
	}
}

enum Logo {
	static func barraDeMenu(_ tipo: TipoMascota) -> NSImage {
		let d = tipo.diseno
		let imagen = NSImage(size: NSSize(width: 24, height: 18), flipped: false) { _ in
			guard let contexto = NSGraphicsContext.current?.cgContext else { return false }
			contexto.setStrokeColor(NSColor.black.cgColor)
			contexto.setFillColor(NSColor.black.cgColor)
			contexto.setLineCap(.round)
			contexto.setLineJoin(.round)
			for parte in d.partes {
				contexto.addPath(parte.camino)
				if parte.trazo != nil {
					contexto.setLineWidth(max(1.2, parte.grosor))
					contexto.strokePath()
				} else {
					contexto.fillPath()
				}
			}
			let huecos = d.colorOjos.usingColorSpace(.deviceRGB).map { $0.brightnessComponent < 0.3 } ?? false
			if huecos { contexto.setBlendMode(.clear) }
			for ojo in d.ojos {
				contexto.addPath(ojo)
				contexto.fillPath()
			}
			return true
		}
		imagen.isTemplate = true
		return imagen
	}

	static func icono(lado: Int, tipo: TipoMascota) -> Data? {
		guard let mapa = NSBitmapImageRep(
			bitmapDataPlanes: nil, pixelsWide: lado, pixelsHigh: lado, bitsPerSample: 8, samplesPerPixel: 4,
			hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
		), let grafico = NSGraphicsContext(bitmapImageRep: mapa) else { return nil }
		let contexto = grafico.cgContext
		let s = CGFloat(lado) / 1024
		let cuerpo = CGPath(roundedRect: CGRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s), cornerWidth: 185 * s, cornerHeight: 185 * s, transform: nil)
		contexto.saveGState()
		contexto.addPath(cuerpo)
		contexto.clip()
		let degradado = CGGradient(
			colorsSpace: CGColorSpaceCreateDeviceRGB(),
			colors: [NSColor(white: 0.2, alpha: 1).cgColor, NSColor(white: 0.02, alpha: 1).cgColor] as CFArray,
			locations: [0, 1]
		)!
		contexto.drawLinearGradient(degradado, start: CGPoint(x: 0, y: 924 * s), end: CGPoint(x: 0, y: 100 * s), options: [])
		contexto.setFillColor(NSColor.black.cgColor)
		contexto.addPath(CGPath(roundedRect: CGRect(x: 352 * s, y: 838 * s, width: 320 * s, height: 140 * s), cornerWidth: 56 * s, cornerHeight: 56 * s, transform: nil))
		contexto.fillPath()
		contexto.restoreGState()
		let d = tipo.diseno
		let unidad = 28 * s
		contexto.saveGState()
		contexto.translateBy(x: 512 * s - 12 * unidad, y: 470 * s - 9 * unidad)
		contexto.scaleBy(x: unidad, y: unidad)
		contexto.setLineCap(.round)
		contexto.setLineJoin(.round)
		for parte in d.partes {
			if let relleno = parte.relleno {
				contexto.setFillColor(relleno.cgColor)
				contexto.addPath(parte.camino)
				contexto.fillPath()
			}
			if let trazo = parte.trazo {
				contexto.setStrokeColor(trazo.cgColor)
				contexto.setLineWidth(parte.grosor)
				contexto.addPath(parte.camino)
				contexto.strokePath()
			}
		}
		if d.brillo { contexto.setShadow(offset: .zero, blur: 40 * s, color: d.colorOjos.cgColor) }
		contexto.setFillColor(d.colorOjos.cgColor)
		for ojo in d.ojos {
			contexto.addPath(ojo)
			contexto.fillPath()
		}
		contexto.restoreGState()
		contexto.flush()
		return mapa.representation(using: .png, properties: [:])
	}
}
