import AppKit
import Darwin
import IOKit.ps

struct ProcesoPesado: Identifiable {
	let id: String
	let nombre: String
	let cpu: Double
	let memoriaMB: Double
	let icono: NSImage?
}

struct Bateria: Equatable {
	let porcentaje: Int
	let cargando: Bool
	let enchufada: Bool
	let minutosRestantes: Int?
}

final class MonitorSistema: ObservableObject {
	@Published private(set) var cpu: Double = 0
	@Published private(set) var ram: Double = 0
	@Published private(set) var ramUsadaGB: Double = 0
	@Published private(set) var historialCPU: [Double] = Array(repeating: 0, count: 40)
	@Published private(set) var historialRAM: [Double] = Array(repeating: 0, count: 40)
	@Published private(set) var discoLibreGB: Double = 0
	@Published private(set) var discoTotalGB: Double = 0
	@Published private(set) var bateria: Bateria?
	@Published private(set) var bajada: Double = 0
	@Published private(set) var subida: Double = 0
	@Published private(set) var procesos: [ProcesoPesado] = []
	let ramTotalGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
	let nucleos = ProcessInfo.processInfo.activeProcessorCount

	var alSobrecarga: ((String, String) -> Void)?

	private let host = mach_host_self()
	private var tamanoPagina: vm_size_t = 0
	private var ticksAnteriores: (usuario: UInt32, sistema: UInt32, inactivo: UInt32, nice: UInt32)?
	private var bytesAnteriores: (entrada: UInt64, salida: UInt64, fecha: Date)?
	private var temporizador: Timer?
	private var vueltas = 0
	private var muestrasAltas = 0
	private var ultimoAviso = Date.distantPast
	private var detalleActivo = false
	private var leyendoProcesos = false
	private let cola = DispatchQueue(label: "notchito.monitor", qos: .utility)

	init() {
		host_page_size(host, &tamanoPagina)
	}

	func encender(detalle: Bool) {
		detalleActivo = detalle
		let intervalo: TimeInterval = detalle ? 1.5 : 5
		if let temporizador, temporizador.timeInterval == intervalo { return }
		temporizador?.invalidate()
		if detalle {
			vueltas = 0
			bytesAnteriores = nil
		}
		let nuevo = Timer(timeInterval: intervalo, repeats: true) { [weak self] _ in self?.medir() }
		nuevo.tolerance = intervalo * 0.25
		RunLoop.main.add(nuevo, forMode: .common)
		temporizador = nuevo
		medir()
	}

	func apagar() {
		detalleActivo = false
		temporizador?.invalidate()
		temporizador = nil
		ticksAnteriores = nil
		bytesAnteriores = nil
	}

	private func medir() {
		vueltas += 1
		if let valor = leerCPU() {
			cpu = valor
			historialCPU = Array(historialCPU.dropFirst()) + [valor]
		}
		if let (porcentaje, usada) = leerRAM() {
			ram = porcentaje
			ramUsadaGB = usada
			historialRAM = Array(historialRAM.dropFirst()) + [porcentaje]
		}
		if detalleActivo {
			leerRed()
			if vueltas % 4 == 1 { leerProcesos() }
			if vueltas % 10 == 1 { leerDisco() }
			if vueltas % 5 == 1 { leerBateria() }
		}
		revisarSobrecarga()
	}

	private func leerCPU() -> Double? {
		var info = host_cpu_load_info()
		var cuenta = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
		let resultado = withUnsafeMutablePointer(to: &info) {
			$0.withMemoryRebound(to: integer_t.self, capacity: Int(cuenta)) {
				host_statistics(host, HOST_CPU_LOAD_INFO, $0, &cuenta)
			}
		}
		guard resultado == KERN_SUCCESS else { return nil }
		let actuales = (usuario: info.cpu_ticks.0, sistema: info.cpu_ticks.1, inactivo: info.cpu_ticks.2, nice: info.cpu_ticks.3)
		defer { ticksAnteriores = actuales }
		guard let anteriores = ticksAnteriores else { return nil }
		let usado = Double(actuales.usuario &- anteriores.usuario) + Double(actuales.sistema &- anteriores.sistema) + Double(actuales.nice &- anteriores.nice)
		let total = usado + Double(actuales.inactivo &- anteriores.inactivo)
		guard total > 0 else { return nil }
		return min(100, max(0, usado / total * 100))
	}

	private func leerRAM() -> (Double, Double)? {
		var estadisticas = vm_statistics64()
		var cuenta = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
		let resultado = withUnsafeMutablePointer(to: &estadisticas) {
			$0.withMemoryRebound(to: integer_t.self, capacity: Int(cuenta)) {
				host_statistics64(host, HOST_VM_INFO64, $0, &cuenta)
			}
		}
		guard resultado == KERN_SUCCESS else { return nil }
		let paginas = Double(estadisticas.internal_page_count) - Double(estadisticas.purgeable_count)
			+ Double(estadisticas.wire_count) + Double(estadisticas.compressor_page_count)
		let usadaGB = paginas * Double(tamanoPagina) / 1_073_741_824
		return (min(100, usadaGB / ramTotalGB * 100), usadaGB)
	}

	private func leerDisco() {
		let claves: Set<URLResourceKey> = [.volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey]
		guard let valores = try? URL(fileURLWithPath: "/").resourceValues(forKeys: claves) else { return }
		discoLibreGB = Double(valores.volumeAvailableCapacityForImportantUsage ?? 0) / 1_000_000_000
		discoTotalGB = Double(valores.volumeTotalCapacity ?? 0) / 1_000_000_000
	}

	private func leerBateria() {
		guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
			  let fuentes = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
			bateria = nil
			return
		}
		for fuente in fuentes {
			guard let datos = IOPSGetPowerSourceDescription(info, fuente)?.takeUnretainedValue() as? [String: Any],
				  let actual = datos["Current Capacity"] as? Int,
				  let maximo = datos["Max Capacity"] as? Int, maximo > 0 else { continue }
			let cargando = datos["Is Charging"] as? Bool ?? false
			let minutos = (cargando ? datos["Time to Full Charge"] : datos["Time to Empty"]) as? Int
			let nueva = Bateria(
				porcentaje: actual * 100 / maximo,
				cargando: cargando,
				enchufada: (datos["Power Source State"] as? String) == "AC Power",
				minutosRestantes: (minutos ?? -1) > 0 ? minutos : nil
			)
			if nueva != bateria { bateria = nueva }
			return
		}
		bateria = nil
	}

	private func leerRed() {
		var direcciones: UnsafeMutablePointer<ifaddrs>?
		guard getifaddrs(&direcciones) == 0, let primera = direcciones else { return }
		defer { freeifaddrs(direcciones) }
		var entrada: UInt64 = 0
		var salida: UInt64 = 0
		var actual: UnsafeMutablePointer<ifaddrs>? = primera
		while let puntero = actual {
			let interfaz = puntero.pointee
			if let direccion = interfaz.ifa_addr, direccion.pointee.sa_family == UInt8(AF_LINK),
			   String(cString: interfaz.ifa_name).hasPrefix("en"),
			   let datos = interfaz.ifa_data?.assumingMemoryBound(to: if_data.self) {
				entrada += UInt64(datos.pointee.ifi_ibytes)
				salida += UInt64(datos.pointee.ifi_obytes)
			}
			actual = interfaz.ifa_next
		}
		let ahora = Date()
		if let anteriores = bytesAnteriores, entrada >= anteriores.entrada, salida >= anteriores.salida {
			let segundos = max(0.5, ahora.timeIntervalSince(anteriores.fecha))
			bajada = Double(entrada - anteriores.entrada) / segundos
			subida = Double(salida - anteriores.salida) / segundos
		}
		bytesAnteriores = (entrada, salida, ahora)
	}

	private func leerProcesos() {
		guard !leyendoProcesos else { return }
		leyendoProcesos = true
		cola.async { [weak self] in
			let proceso = Process()
			let salida = Pipe()
			proceso.executableURL = URL(fileURLWithPath: "/bin/ps")
			proceso.arguments = ["-Aceo", "pcpu=,rss=,comm="]
			proceso.standardOutput = salida
			proceso.standardError = Pipe()
			var lineas: [Substring] = []
			if (try? proceso.run()) != nil {
				let datos = salida.fileHandleForReading.readDataToEndOfFile()
				proceso.waitUntilExit()
				lineas = String(decoding: datos, as: UTF8.self).split(separator: "\n")
			}
			var agrupados: [String: (cpu: Double, memoria: Double)] = [:]
			for linea in lineas {
				let partes = linea.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
				guard partes.count == 3, let cpu = Double(partes[0].replacingOccurrences(of: ",", with: ".")), let rss = Double(partes[1]) else { continue }
				let nombre = String(partes[2])
				let previo = agrupados[nombre] ?? (0, 0)
				agrupados[nombre] = (previo.cpu + cpu, previo.memoria + rss / 1024)
			}
			let ordenados = agrupados.sorted { $0.value.cpu > $1.value.cpu }.prefix(5)
			DispatchQueue.main.async {
				guard let self else { return }
				self.leyendoProcesos = false
				guard self.detalleActivo else { return }
				let apps = NSWorkspace.shared.runningApplications
				self.procesos = ordenados.map { nombre, valores in
					let app = apps.first { $0.localizedName == nombre || $0.executableURL?.lastPathComponent == nombre }
					return ProcesoPesado(
						id: nombre,
						nombre: app?.localizedName ?? nombre,
						cpu: valores.cpu / Double(max(1, self.nucleos)),
						memoriaMB: valores.memoria,
						icono: app?.icon
					)
				}
			}
		}
	}

	private func revisarSobrecarga() {
		let alta = cpu > 90 || ram > 92
		muestrasAltas = alta ? muestrasAltas + 1 : 0
		guard muestrasAltas >= 10, Date().timeIntervalSince(ultimoAviso) > 900 else { return }
		ultimoAviso = Date()
		muestrasAltas = 0
		if cpu > 90 {
			alSobrecarga?("La CPU está al \(Int(cpu))%", "Abrí la pestaña Sistema para ver qué la usa")
		} else {
			alSobrecarga?("La memoria está al \(Int(ram))%", "Cerrá alguna app que no estés usando")
		}
	}

	static func velocidad(_ bytes: Double) -> String {
		if bytes >= 1_000_000 { return String(format: "%.1f MB/s", bytes / 1_000_000) }
		if bytes >= 1_000 { return String(format: "%.0f KB/s", bytes / 1_000) }
		return String(format: "%.0f B/s", bytes)
	}
}
