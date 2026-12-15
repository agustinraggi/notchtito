import AppKit
import CoreAudio
import Combine

struct MuestraRitmo {
	let instante: TimeInterval
	let nivel: Float
	let golpe: Bool
}

final class DetectorRitmo {
	private var grave: Float = 0
	private var promedio: Float = 0
	private var previo: Float = 0
	private var ultimoGolpe = -Double.infinity
	private var energia: Float = 0
	private var energiaGrave: Float = 0
	private var cantidad = 0

	func medir(_ datos: UnsafeBufferPointer<Float>, frecuencia: Double, ahora: TimeInterval) -> MuestraRitmo? {
		let coeficiente = Float(1 - exp(-2 * Double.pi * 130 / frecuencia))
		for valor in datos {
			grave += coeficiente * (valor - grave)
			energiaGrave += grave * grave
			energia += valor * valor
		}
		cantidad += datos.count
		guard cantidad >= Int(frecuencia / 30) else { return nil }
		let nivel = sqrt(energia / Float(cantidad))
		let bajo = sqrt(energiaGrave / Float(cantidad))
		let golpe = bajo > max(0.009, promedio * 1.32) && bajo > previo * 1.16 && ahora - ultimoGolpe > 0.22
		if golpe { ultimoGolpe = ahora }
		promedio += 0.1 * (bajo - promedio)
		previo = bajo
		energia = 0
		energiaGrave = 0
		cantidad = 0
		return MuestraRitmo(instante: ahora, nivel: min(1, nivel * 3), golpe: golpe)
	}
}

final class TrazaRitmo: ObservableObject {
	@Published var muestras: [MuestraRitmo] = []
}

final class ControlRitmo: ObservableObject {
	@Published var habilitado = UserDefaults.standard.bool(forKey: "pulsoConAudio") {
		didSet { UserDefaults.standard.set(habilitado, forKey: "pulsoConAudio") }
	}
	@Published private(set) var fallo = false
	@Published private(set) var recibiendoAudio = false
	let traza = TrazaRitmo()

	private let cola = DispatchQueue(label: "notchito.ritmo.control")
	private var sesion: CapturaRitmo?
	private var objetivo: Reproductor?
	private var generacion = 0

	func actualizar(reproductor: Reproductor?) {
		guard reproductor != objetivo else { return }
		objetivo = reproductor
		generacion += 1
		let intento = generacion
		traza.muestras = []
		recibiendoAudio = false
		fallo = false
		cola.async { [weak self] in
			guard let self else { return }
			self.sesion = nil
			guard let reproductor else { return }
			self.sesion = CapturaRitmo(bundle: reproductor.bundle) { [weak self] muestras in
				DispatchQueue.main.async {
					guard let self, self.generacion == intento else { return }
					if !self.recibiendoAudio && muestras.suffix(2).contains(where: { $0.nivel > 0.002 }) {
						self.recibiendoAudio = true
					}
					self.traza.muestras = muestras
				}
			}
			if self.sesion == nil {
				DispatchQueue.main.async { [weak self] in
					guard let self, self.generacion == intento else { return }
					self.fallo = true
				}
			}
		}
	}
}

private final class CapturaRitmo {
	private var cerrar: (() -> Void)?

	init?(bundle: String, recibir: @escaping ([MuestraRitmo]) -> Void) {
		guard #available(macOS 14.2, *) else { return nil }
		let procesos = Self.procesos(bundle: bundle)
		guard !procesos.isEmpty else { return nil }

		let descripcion = CATapDescription(monoMixdownOfProcesses: procesos)
		descripcion.name = "Pulso de Notchito"
		descripcion.isPrivate = true
		descripcion.muteBehavior = .unmuted
		var tap = AudioObjectID(kAudioObjectUnknown)
		guard AudioHardwareCreateProcessTap(descripcion, &tap) == noErr else { return nil }
		var formato = AudioStreamBasicDescription()
		var direccion = Self.propiedad(kAudioTapPropertyFormat)
		var tamano = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
		guard AudioObjectGetPropertyData(tap, &direccion, 0, nil, &tamano, &formato) == noErr,
			  formato.mFormatID == kAudioFormatLinearPCM, formato.mFormatFlags & kAudioFormatFlagIsFloat != 0,
			  formato.mBitsPerChannel == 32, formato.mSampleRate > 0 else {
			AudioHardwareDestroyProcessTap(tap)
			return nil
		}
		let propiedades: [String: Any] = [
			kAudioAggregateDeviceNameKey: "Pulso de Notchito",
			kAudioAggregateDeviceUIDKey: UUID().uuidString,
			kAudioAggregateDeviceIsPrivateKey: true,
			kAudioAggregateDeviceTapListKey: [[
				kAudioSubTapUIDKey: descripcion.uuid.uuidString,
				kAudioSubTapDriftCompensationKey: true
			]]
		]
		var dispositivo = AudioObjectID(kAudioObjectUnknown)
		guard AudioHardwareCreateAggregateDevice(propiedades as CFDictionary, &dispositivo) == noErr else {
			AudioHardwareDestroyProcessTap(tap)
			return nil
		}

		let detector = DetectorRitmo()
		var historial: [MuestraRitmo] = []
		var pendienteDeMostrar = false
		let frecuencia = formato.mSampleRate
		var lectura: AudioDeviceIOProcID?
		let cola = DispatchQueue(label: "notchito.ritmo.muestras", qos: .userInitiated)
		let creado = AudioDeviceCreateIOProcIDWithBlock(&lectura, dispositivo, cola) { _, entrada, _, _, _ in
			guard let datos = entrada.pointee.mBuffers.mData else { return }
			let cantidad = Int(entrada.pointee.mBuffers.mDataByteSize) / MemoryLayout<Float>.stride
			let muestras = UnsafeBufferPointer(start: datos.assumingMemoryBound(to: Float.self), count: cantidad)
			if let muestra = detector.medir(muestras, frecuencia: frecuencia, ahora: ProcessInfo.processInfo.systemUptime) {
				historial.append(muestra)
				// Conserva todos los golpes y entrega dos muestras juntas a la interfaz.
				pendienteDeMostrar.toggle()
				if !pendienteDeMostrar {
					let recientes = historial.drop(while: { muestra.instante - $0.instante > 2.4 })
					historial.removeFirst(historial.count - recientes.count)
					recibir(historial)
				}
			}
		}
		guard creado == noErr, let lectura, AudioDeviceStart(dispositivo, lectura) == noErr else {
			if let lectura { AudioDeviceDestroyIOProcID(dispositivo, lectura) }
			AudioHardwareDestroyAggregateDevice(dispositivo)
			AudioHardwareDestroyProcessTap(tap)
			return nil
		}
		cerrar = {
			AudioDeviceStop(dispositivo, lectura)
			AudioDeviceDestroyIOProcID(dispositivo, lectura)
			AudioHardwareDestroyAggregateDevice(dispositivo)
			AudioHardwareDestroyProcessTap(tap)
		}
	}

	deinit { cerrar?() }

	private static func propiedad(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
		AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
	}

	@available(macOS 14.2, *)
	private static func procesos(bundle: String) -> [AudioObjectID] {
		let sistema = AudioObjectID(kAudioObjectSystemObject)
		var lista = propiedad(kAudioHardwarePropertyProcessObjectList)
		var tamano: UInt32 = 0
		guard AudioObjectGetPropertyDataSize(sistema, &lista, 0, nil, &tamano) == noErr, tamano > 0 else { return [] }
		var objetos = [AudioObjectID](repeating: 0, count: Int(tamano) / MemoryLayout<AudioObjectID>.stride)
		let estado = objetos.withUnsafeMutableBytes { buffer in
			AudioObjectGetPropertyData(sistema, &lista, 0, nil, &tamano, buffer.baseAddress!)
		}
		guard estado == noErr else { return [] }
		let seleccion = objetos.prefix(Int(tamano) / MemoryLayout<AudioObjectID>.stride).filter { objeto in
			var direccion = propiedad(kAudioProcessPropertyBundleID)
			var nombre: Unmanaged<CFString>?
			var bytes = UInt32(MemoryLayout.size(ofValue: nombre))
			guard AudioObjectGetPropertyData(objeto, &direccion, 0, nil, &bytes, &nombre) == noErr,
				  let nombre = nombre?.takeRetainedValue() as String? else { return false }
			return nombre == bundle || nombre.hasPrefix(bundle + ".helper")
		}
		if !seleccion.isEmpty { return Array(seleccion) }

		return NSRunningApplication.runningApplications(withBundleIdentifier: bundle).compactMap { app in
			var pid = app.processIdentifier
			var direccion = propiedad(kAudioHardwarePropertyTranslatePIDToProcessObject)
			var objeto = AudioObjectID(kAudioObjectUnknown)
			var bytes = UInt32(MemoryLayout<AudioObjectID>.size)
			guard AudioObjectGetPropertyData(sistema, &direccion, UInt32(MemoryLayout<pid_t>.size), &pid, &bytes, &objeto) == noErr,
				  objeto != kAudioObjectUnknown else { return nil }
			return objeto
		}
	}
}
