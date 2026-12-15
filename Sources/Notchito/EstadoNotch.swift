import AppKit
import SwiftUI

enum Seccion: String, CaseIterable {
	case musica
	case calendario
	case bandeja
	case camara
	case atajos
	case sistema
	case ajustes
	case companero

	static let pestanas: [Self] = [.musica, .calendario, .bandeja, .camara, .atajos, .sistema, .ajustes]

	var simbolo: String {
		switch self {
		case .musica: return "music.note"
		case .calendario: return "calendar"
		case .bandeja: return "tray.full"
		case .camara: return "camera"
		case .atajos: return "square.grid.2x2"
		case .sistema: return "cpu"
		case .ajustes: return "gearshape"
		case .companero: return "face.smiling"
		}
	}

	var nombre: String {
		switch self {
		case .musica: return "Música"
		case .calendario: return "Calendario"
		case .bandeja: return "Bandeja"
		case .camara: return "Cámara"
		case .atajos: return "Atajos"
		case .sistema: return "Sistema"
		case .ajustes: return "Ajustes"
		case .companero: return "Compañero"
		}
	}
}

enum TipoAviso {
	case musica
	case evento
	case archivos
	case sistema
}

struct Aviso: Equatable {
	let id = UUID()
	let tipo: TipoAviso
	let titulo: String
	let subtitulo: String
}

final class EstadoNotch: ObservableObject {
	@Published var expandido = false
	@Published var seccion: Seccion { didSet { guardar(seccion.rawValue, "seccion") } }
	@Published var tipoMascota: TipoMascota {
		didSet {
			guardar(tipoMascota.rawValue, "tipoMascota")
			if tipoMascota != oldValue { saludosCompanero = 0 }
		}
	}
	@Published var mascotaVisible: Bool { didSet { guardar(mascotaVisible, "mascotaVisible") } }
	@Published var reaccionesDeActividad: Bool { didSet { guardar(reaccionesDeActividad, "reaccionesDeActividad") } }
	@Published var avisosMusica: Bool { didSet { guardar(avisosMusica, "avisosMusica") } }
	@Published var recordatorios: Bool { didSet { guardar(recordatorios, "recordatorios") } }
	@Published var vibracion: Bool { didSet { guardar(vibracion, "vibracion") } }
	@Published var avisosSobrecarga: Bool { didSet { guardar(avisosSobrecarga, "avisosSobrecarga") } }
	@Published var inicioAutomatico = false
	@Published var pausado = false
	@Published var durmiendo = false
	@Published var soltando = false
	@Published var anchoNotch: CGFloat = 180
	@Published var altoNotch: CGFloat = 32
	@Published var tieneNotch = false
	@Published var encima: String?
	@Published var ahora = Date()
	@Published private(set) var aviso: Aviso?
	@Published private(set) var reaccion: Reaccion?
	@Published private(set) var saludosCompanero = 0

	let pomodoro = ControlPomodoro()

	static let ala: CGFloat = 38
	static let anchoPulso: CGFloat = 34
	static let anchoPortada: CGFloat = 27
	static let espacioAla: CGFloat = 4
	static let anchoBotonPestana: CGFloat = 21
	static let espacioPestanas: CGFloat = 2
	static let margenEncabezado: CGFloat = 8
	static let oreja: CGFloat = 8
	static let verde = Color(red: 0.12, green: 0.84, blue: 0.38)

	init() {
		let datos = UserDefaults.standard
		let guardada = Seccion(rawValue: datos.string(forKey: "seccion") ?? "") ?? .musica
		seccion = guardada == .camara ? .musica : guardada
		tipoMascota = TipoMascota(rawValue: datos.string(forKey: "tipoMascota") ?? "") ?? .lordByte
		mascotaVisible = datos.object(forKey: "mascotaVisible") as? Bool ?? true
		reaccionesDeActividad = datos.object(forKey: "reaccionesDeActividad") as? Bool ?? true
		avisosMusica = datos.object(forKey: "avisosMusica") as? Bool ?? true
		recordatorios = datos.object(forKey: "recordatorios") as? Bool ?? true
		vibracion = datos.object(forKey: "vibracion") as? Bool ?? true
		avisosSobrecarga = datos.object(forKey: "avisosSobrecarga") as? Bool ?? true
	}

	func anchoColapsado(reproduciendo: Bool) -> CGFloat {
		anchoNotch + 2 * anchoAla(reproduciendo: reproduciendo) + 2 * Self.oreja
	}

	var avisoMusical: Bool { aviso?.tipo == .musica }

	func anchoAla(reproduciendo: Bool) -> CGFloat {
		let mascota: CGFloat = mascotaVisible ? Self.ala : 0
		if avisoMusical { return mascota + Self.anchoPortada + 96 }
		if reproduciendo {
			let izquierda = mascota + Self.anchoPortada
			let derecha = Self.anchoPulso + (pomodoro.fase.visible ? Self.ala + Self.espacioAla : 0)
			return max(izquierda, derecha)
		}
		return mascotaVisible || pomodoro.fase.visible ? Self.ala : 0
	}

	var altoAviso: CGFloat { altoNotch + 40 }

	func tamanoExpandido(para seccion: Seccion, formularioAtajo: Bool = false) -> CGSize {
		let contenido: CGSize
		switch seccion {
		case .musica: contenido = CGSize(width: 440, height: 100)
		case .bandeja: contenido = CGSize(width: 460, height: 156)
		case .atajos: contenido = formularioAtajo ? CGSize(width: 544, height: 212) : CGSize(width: 460, height: 116)
		case .companero: contenido = CGSize(width: 516, height: 192)
		case .calendario: contenido = CGSize(width: 516, height: 178)
		case .sistema: contenido = CGSize(width: 700, height: 200)
		case .camara: contenido = CGSize(width: 520, height: 200)
		case .ajustes: contenido = CGSize(width: 544, height: 212)
		}
		let cantidad = CGFloat(Seccion.pestanas.count)
		let zonaPestanas = cantidad * Self.anchoBotonPestana
			+ (cantidad - 1) * Self.espacioPestanas + Self.margenEncabezado
		return CGSize(
			width: max(contenido.width, anchoNotch + 2 * (zonaPestanas + Self.oreja)),
			height: altoNotch + contenido.height
		)
	}

	var tamanoMaximoExpandido: CGSize {
		let tamanos = Seccion.allCases.map { tamanoExpandido(para: $0, formularioAtajo: true) }
		return CGSize(width: tamanos.map(\.width).max() ?? 0, height: tamanos.map(\.height).max() ?? 0)
	}

	func reaccionar(_ tipo: TipoReaccion) {
		reaccion = Reaccion(tipo: tipo, id: (reaccion?.id ?? 0) + 1)
	}

	func saludarCompanero() {
		saludosCompanero += 1
		reaccionar(.saludo)
	}

	func avisar(_ tipo: TipoAviso, _ titulo: String, _ subtitulo: String) {
		let nuevo = Aviso(tipo: tipo, titulo: titulo, subtitulo: subtitulo)
		aviso = nuevo
		DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { [weak self] in
			if self?.aviso?.id == nuevo.id { self?.aviso = nil }
		}
	}

	func cerrarAviso() {
		aviso = nil
	}

	private func guardar(_ valor: Any, _ clave: String) {
		UserDefaults.standard.set(valor, forKey: clave)
	}
}
