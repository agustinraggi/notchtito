import AppKit
import EventKit
import SwiftUI

struct Evento: Identifiable {
	let id: String
	let titulo: String
	let inicio: Date
	let fin: Date
	let todoElDia: Bool
	let color: Color
	let enlace: URL?
	let esDeGoogle: Bool
}

enum AccesoCalendario {
	case sinPedir
	case concedido
	case denegado
}

final class ControlCalendario: ObservableObject {
	@Published private(set) var acceso: AccesoCalendario = .sinPedir
	@Published private(set) var eventos: [Evento] = []
	@Published private(set) var cuentasGoogle: [String] = []
	@Published private(set) var proximo: Evento?
	@Published private(set) var mes: Date
	@Published private(set) var diaElegido: Date
	private(set) var diasConEventos: Set<Date> = []
	let calendario: Calendar
	private let tienda = EKEventStore()
	private var revisarAlVolverDeAjustes = false
	private let formatoMes = DateFormatter()
	private let formatoDia = DateFormatter()
	private let formatoHora = DateFormatter()
	private let detectorReunion = try? NSRegularExpression(
		pattern: "https://(meet\\.google\\.com|[\\w.-]*zoom\\.us|teams\\.microsoft\\.com|teams\\.live\\.com)[^\\s<>\"]*",
		options: [.caseInsensitive]
	)

	init() {
		var base = Calendar(identifier: .gregorian)
		base.locale = Locale(identifier: "es_AR")
		base.firstWeekday = 2
		base.timeZone = .current
		calendario = base
		let hoy = base.startOfDay(for: Date())
		diaElegido = hoy
		mes = base.date(from: base.dateComponents([.year, .month], from: hoy)) ?? hoy
		for formato in [formatoMes, formatoDia, formatoHora] { formato.locale = base.locale }
		formatoMes.dateFormat = "LLLL yyyy"
		formatoDia.dateFormat = "EEEE d 'de' MMMM"
		formatoHora.dateFormat = "HH:mm"
		NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: tienda, queue: .main) { [weak self] _ in
			self?.cargar()
		}
		NSWorkspace.shared.notificationCenter.addObserver(
			forName: NSWorkspace.didDeactivateApplicationNotification, object: nil, queue: .main
		) { [weak self] aviso in
			let app = aviso.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
			guard let self, app?.bundleIdentifier == "com.apple.systempreferences",
				  self.revisarAlVolverDeAjustes else { return }
			self.revisarAlVolverDeAjustes = false
			self.actualizarCalendarios()
		}
		cargar()
	}

	var tieneGoogle: Bool { !cuentasGoogle.isEmpty }

	var tituloMes: String { formatoMes.string(from: mes).capitalized(with: calendario.locale) }

	var iniciales: [String] { ["L", "M", "M", "J", "V", "S", "D"] }

	var diasGrilla: [Date] {
		(0..<42).compactMap { calendario.date(byAdding: .day, value: $0, to: inicioGrilla) }
	}

	var tituloDia: String {
		if calendario.isDateInToday(diaElegido) { return "Hoy" }
		if calendario.isDateInTomorrow(diaElegido) { return "Mañana" }
		if calendario.isDateInYesterday(diaElegido) { return "Ayer" }
		return formatoDia.string(from: diaElegido).capitalized(with: calendario.locale)
	}

	var eventosDelDia: [Evento] {
		guard let finDia = calendario.date(byAdding: .day, value: 1, to: diaElegido) else { return [] }
		return eventos.filter { $0.inicio < finDia && $0.fin > diaElegido }
	}

	func hora(_ evento: Evento) -> String {
		if evento.todoElDia { return "Todo el día" }
		return "\(formatoHora.string(from: evento.inicio)) – \(formatoHora.string(from: evento.fin))"
	}

	func esDelMes(_ dia: Date) -> Bool {
		calendario.isDate(dia, equalTo: mes, toGranularity: .month)
	}

	func pedirAcceso() {
		actualizarAcceso()
		if acceso == .concedido {
			cargar()
			return
		}
		if acceso == .denegado {
			abrirAjustes("com.apple.preference.security?Privacy_Calendars")
			return
		}
		tienda.requestFullAccessToEvents { [weak self] _, _ in
			DispatchQueue.main.async { self?.cargar() }
		}
	}

	func abrirCuentasDeInternet() {
		abrirAjustes("com.apple.Internet-Accounts-Settings.extension")
	}

	private func abrirAjustes(_ destino: String) {
		guard let url = URL(string: "x-apple.systempreferences:" + destino) else { return }
		revisarAlVolverDeAjustes = NSWorkspace.shared.open(url)
	}

	func actualizarCalendarios() {
		actualizarAcceso()
		if acceso == .concedido { tienda.refreshSourcesIfNecessary() }
		cargar()
	}

	func cambiarMes(_ delta: Int) {
		guard let nuevo = calendario.date(byAdding: .month, value: delta, to: mes) else { return }
		mes = nuevo
		cargar()
	}

	func elegir(_ dia: Date) {
		diaElegido = calendario.startOfDay(for: dia)
		if !esDelMes(dia), let nuevo = calendario.date(from: calendario.dateComponents([.year, .month], from: dia)) {
			mes = nuevo
			cargar()
		}
	}

	func volverAHoy() {
		elegir(Date())
		if let actual = calendario.date(from: calendario.dateComponents([.year, .month], from: Date())), actual != mes {
			mes = actual
			cargar()
		}
	}

	func abrir(_ evento: Evento) {
		if evento.esDeGoogle {
			let partes = calendario.dateComponents([.year, .month, .day], from: evento.inicio)
			if let url = URL(string: "https://calendar.google.com/calendar/r/day/\(partes.year!)/\(partes.month!)/\(partes.day!)") {
				NSWorkspace.shared.open(url)
				return
			}
		}
		if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.iCal") {
			NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
		}
	}

	func cargar() {
		actualizarAcceso()
		guard acceso == .concedido,
			  let finGrilla = calendario.date(byAdding: .day, value: 42, to: inicioGrilla) else {
			diasConEventos = []
			eventos = []
			cuentasGoogle = []
			proximo = nil
			return
		}
		let predicado = tienda.predicateForEvents(withStart: inicioGrilla, end: finGrilla, calendars: nil)
		let encontrados = tienda.events(matching: predicado)
			.sorted { $0.isAllDay != $1.isAllDay ? $0.isAllDay : $0.startDate < $1.startDate }
			.map(convertir)
		var dias: Set<Date> = []
		for evento in encontrados {
			var dia = calendario.startOfDay(for: evento.inicio)
			while dia < evento.fin && dias.count < 400 {
				dias.insert(dia)
				guard let siguiente = calendario.date(byAdding: .day, value: 1, to: dia) else { break }
				dia = siguiente
			}
		}
		diasConEventos = dias
		eventos = encontrados
		let cuentas = Set(tienda.calendars(for: .event).filter { esGoogle($0) }.compactMap { $0.source?.title })
		cuentasGoogle = cuentas.sorted()
		actualizarProximo()
	}

	func actualizarProximo() {
		guard acceso == .concedido else { return }
		let ahora = Date()
		let predicado = tienda.predicateForEvents(withStart: ahora, end: ahora.addingTimeInterval(3600), calendars: nil)
		let siguiente = tienda.events(matching: predicado)
			.filter { !$0.isAllDay && $0.startDate > ahora }
			.min { $0.startDate < $1.startDate }
			.map(convertir)
		if siguiente?.id != proximo?.id || siguiente?.inicio != proximo?.inicio { proximo = siguiente }
	}

	private var inicioGrilla: Date {
		let diaSemana = calendario.component(.weekday, from: mes)
		let corrimiento = (diaSemana - calendario.firstWeekday + 7) % 7
		return calendario.date(byAdding: .day, value: -corrimiento, to: mes) ?? mes
	}

	private func actualizarAcceso() {
		let nuevo: AccesoCalendario
		switch EKEventStore.authorizationStatus(for: .event) {
		case .fullAccess: nuevo = .concedido
		case .notDetermined: nuevo = .sinPedir
		default: nuevo = .denegado
		}
		if acceso != nuevo { acceso = nuevo }
	}

	private func convertir(_ evento: EKEvent) -> Evento {
		Evento(
			id: (evento.eventIdentifier ?? UUID().uuidString) + "\(evento.startDate.timeIntervalSince1970)",
			titulo: evento.title?.isEmpty == false ? evento.title : "(Sin título)",
			inicio: evento.startDate,
			fin: evento.endDate,
			todoElDia: evento.isAllDay,
			color: Color(nsColor: evento.calendar?.color ?? .systemGreen),
			enlace: enlaceReunion(evento),
			esDeGoogle: evento.calendar.map(esGoogle) ?? false
		)
	}

	private func esGoogle(_ calendario: EKCalendar) -> Bool {
		let fuente = (calendario.source?.title ?? "").lowercased()
		return fuente.contains("gmail") || fuente.contains("google")
	}

	private func enlaceReunion(_ evento: EKEvent) -> URL? {
		guard let detectorReunion else { return nil }
		let texto = [evento.url?.absoluteString, evento.location, evento.notes].compactMap { $0 }.joined(separator: " ")
		let rango = NSRange(texto.startIndex..., in: texto)
		guard let encontrado = detectorReunion.firstMatch(in: texto, range: rango),
			  let rangoTexto = Range(encontrado.range, in: texto) else { return nil }
		return URL(string: String(texto[rangoTexto]))
	}
}
