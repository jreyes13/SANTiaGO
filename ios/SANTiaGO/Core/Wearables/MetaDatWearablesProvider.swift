import Combine
import Foundation
import os
import UIKit

#if canImport(MWDATCore) && canImport(MWDATCamera)
import MWDATCamera
import MWDATCore

private let log = Logger(subsystem: "net.jreyes13.santiago", category: "Wearables")

/// Fallo de conexión con un mensaje que indica al usuario qué revisar.
private struct GlassesConnectionError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

/// Limita los frames enviados a Gemini. El SDK entrega frames fuera del hilo principal.
private final class FrameThrottle: @unchecked Sendable {
    private let lock = NSLock()
    private let minInterval: TimeInterval
    private var lastFrameAt: Date = .distantPast

    init(fps: Double) { minInterval = 1.0 / max(0.2, fps) }

    func shouldEmit() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let now = Date()
        guard now.timeIntervalSince(lastFrameAt) >= minInterval else { return false }
        lastFrameAt = now
        return true
    }
}

@MainActor
final class MetaDatWearablesProvider: WearablesProvider {
    private let stateSubject = CurrentValueSubject<GlassesConnectionState, Never>(.disconnected)
    private let frameSubject = PassthroughSubject<Data, Never>()

    private var deviceSession: DeviceSession?
    private var sessionTasks: [Task<Void, Never>] = []
    private var lastSessionError: DeviceSessionError?
    private var camera: Camera?
    private let cameraSubject = CurrentValueSubject<GlassesCameraState, Never>(.off)
    private var cameraWatchdog: Task<Void, Never>?
    private var lastFrameAt: Date?
    private var cameraTokens = ListenerTokenBag()
    private var pendingPhotoContinuation: CheckedContinuation<Data?, Never>?

    var connectionState: GlassesConnectionState { stateSubject.value }
    var connectionStatePublisher: AnyPublisher<GlassesConnectionState, Never> {
        stateSubject.eraseToAnyPublisher()
    }
    var videoFramePublisher: AnyPublisher<Data, Never> {
        frameSubject.eraseToAnyPublisher()
    }

    var cameraStatePublisher: AnyPublisher<GlassesCameraState, Never> {
        cameraSubject.removeDuplicates().eraseToAnyPublisher()
    }

    // MARK: - Configuración y callbacks de Meta AI

    private static var isConfigured = false
    private static var lastCallbackError: String?

    static func ensureConfigured() throws {
        guard !isConfigured else { return }
        do {
            try Wearables.configure()
        } catch WearablesError.alreadyConfigured {
            // Nada que hacer.
        } catch {
            log.error("configure() failed: \(error.description, privacy: .public)")
            throw error
        }
        isConfigured = true
    }

    static func handleIncomingURL(_ url: URL) {
        Task {
            do {
                try ensureConfigured()
                let handled = try await Wearables.shared.handleUrl(url)
                log.info("Meta AI callback handled: \(handled)")
            } catch {
                log.error("Meta AI callback failed: \(error.localizedDescription, privacy: .public)")
                lastCallbackError = error.localizedDescription
            }
        }
    }

    static func resetRegistration() async throws {
        try ensureConfigured()
        do {
            try await Wearables.shared.startUnregistration()
        } catch UnregistrationError.alreadyUnregistered {
            // Ya no había enlace.
        }
    }

    // MARK: - Conexión

    func connect() async {
        guard stateSubject.value != .connecting else { return }
        await tearDown()
        stateSubject.send(.connecting)
        do {
            try Self.ensureConfigured()
            let wearables = Wearables.shared
            try await register(wearables)
            let deviceID = try await waitForDevice(wearables)
            try await ensureCameraPermission(wearables)
            try await startSession(wearables, deviceID: deviceID)
        } catch {
            log.error("connect() failed: \(error.localizedDescription, privacy: .public)")
            await tearDown()
            stateSubject.send(.error(error.localizedDescription))
        }
    }

    func disconnect() async {
        await tearDown()
        stateSubject.send(.disconnected)
    }

    private func tearDown() async {
        await stopVideoStream()
        sessionTasks.forEach { $0.cancel() }
        sessionTasks.removeAll()
        lastSessionError = nil
        guard let session = deviceSession else { return }
        deviceSession = nil
        session.stop()
        // Crear otra sesión antes de `stopped` provoca `sessionAlreadyExists`.
        _ = await poll(seconds: 5) { session.state == .stopped }
    }

    private func register(_ wearables: any WearablesInterface) async throws {
        log.info("Registration state: \(wearables.registrationState.description, privacy: .public)")
        guard wearables.registrationState != .registered else { return }

        Self.lastCallbackError = nil
        do {
            try await wearables.startRegistration()
        } catch RegistrationError.alreadyRegistered {
            return
        }

        // El usuario aprueba en Meta AI y vuelve mediante santiago://. Mientras la app está
        // suspendida el contador no avanza, así que solo cuenta el tiempo en primer plano.
        var sawRegistering = false
        var idleTicks = 0
        let finished = await poll(seconds: 120) {
            if Self.lastCallbackError != nil { return true }
            switch wearables.registrationState {
            case .registered:
                return true
            case .registering:
                sawRegistering = true
                idleTicks = 0
            default:
                if sawRegistering { idleTicks += 1 }
            }
            return idleTicks >= 20
        }
        if wearables.registrationState == .registered { return }
        if let callbackError = Self.lastCallbackError {
            throw GlassesConnectionError("Meta AI registration failed: \(callbackError)")
        }
        throw GlassesConnectionError(finished
            ? "Registration was not completed in Meta AI. Check that Developer Mode is on and try again."
            : "Timed out waiting for Meta AI to confirm the registration.")
    }

    private func waitForDevice(_ wearables: any WearablesInterface) async throws -> DeviceIdentifier {
        _ = await poll(seconds: 25) {
            wearables.devices.contains {
                wearables.deviceForIdentifier($0)?.linkState == .connected
            }
        }
        let devices = wearables.devices.compactMap { wearables.deviceForIdentifier($0) }
        for device in devices {
            log.info("Device type=\(device.deviceType().rawValue, privacy: .public) link=\(String(describing: device.linkState), privacy: .public) compatibility=\(device.compatibility().displayString, privacy: .public)")
        }
        guard let fallback = devices.first else {
            throw GlassesConnectionError("SANTiaGO is registered, but Meta AI shares no glasses. Turn Developer Mode back on in Meta AI (a reset or firmware update can turn it off), allow Bluetooth for SANTiaGO, then use Settings > Reset Meta AI Link.")
        }
        if devices.allSatisfy({ $0.compatibility() == .deviceUpdateRequired }) {
            throw GlassesConnectionError("The glasses need a firmware update in the Meta AI app.")
        }
        if devices.allSatisfy({ $0.compatibility() == .sdkUpdateRequired }) {
            throw GlassesConnectionError("SANTiaGO needs a newer Meta DAT SDK for these glasses.")
        }
        let ready = devices.first { $0.linkState == .connected && $0.compatibility() == .compatible }
            ?? devices.first { $0.linkState == .connected }
        // Si ninguna llega a `connected`, createSession/start devolverá el motivo exacto.
        return (ready ?? fallback).identifier
    }

    private func ensureCameraPermission(_ wearables: any WearablesInterface) async throws {
        if try await wearables.checkPermissionStatus(.camera) == .granted { return }
        guard try await wearables.requestPermission(.camera) == .granted else {
            throw GlassesConnectionError("Camera permission was denied in Meta AI.")
        }
    }

    private func startSession(_ wearables: any WearablesInterface, deviceID: DeviceIdentifier) async throws {
        // AutoDeviceSelector rellena su dispositivo de forma asíncrona: usarlo recién creado
        // da `noEligibleDevice` aunque las gafas estén conectadas.
        let session = try wearables.createSession(
            deviceSelector: SpecificDeviceSelector(device: deviceID)
        )
        log.info("Session created")
        deviceSession = session

        let states = session.stateStream()
        let errors = session.errorStream()
        sessionTasks.append(Task { [weak self] in
            for await error in errors {
                log.error("Session error: \(error.description, privacy: .public)")
                // Aviso de compatibilidad no bloqueante según la documentación del SDK.
                if error == .dwaOutOfStuRange { continue }
                self?.lastSessionError = error
            }
        })

        try session.start()
        _ = await poll(seconds: 30) { session.state == .started || session.state == .stopped }
        guard session.state == .started else {
            // Deja que la tarea de errores entregue el motivo antes de informar.
            _ = await poll(seconds: 1) { self.lastSessionError != nil }
            if let lastSessionError { throw lastSessionError }
            throw GlassesConnectionError("The glasses did not start the session. Put them on with the arms open and try again.")
        }

        sessionTasks.append(Task { [weak self] in
            for await state in states where state == .stopped {
                guard let self, !Task.isCancelled else { return }
                await self.sessionDidStop()
            }
        })

        let device = session.device
        stateSubject.send(.connected(
            deviceName: device?.nameOrId() ?? "Ray-Ban Meta",
            batteryPercent: device?.batteryLevel
        ))
    }

    /// Las gafas cerraron la sesión (patillas plegadas, fuera de alcance, batería...).
    private func sessionDidStop() async {
        let reason = lastSessionError
        deviceSession = nil
        await stopVideoStream()
        stateSubject.send(reason.map { .error($0.localizedDescription) } ?? .disconnected)
    }

    // MARK: - Cámara

    /// Vuelve cuando el vídeo ya fluye o ha fallado. El iPhone se une a la Wi-Fi de las gafas,
    /// así que conviene abrir el WebSocket de Gemini después.
    func startVideoStream(fps: Double) async {
        guard let session = deviceSession else { return }
        await stopVideoStream()
        cameraSubject.send(.waiting)

        do {
            let config = StreamConfiguration(videoCodec: .raw, resolution: .low, frameRate: 24)
            guard let camera = try session.addCamera(config: config) else {
                cameraSubject.send(.failed("The glasses session is not ready for the camera."))
                return
            }
            self.camera = camera
            let stream = camera.stream
            let throttle = FrameThrottle(fps: fps)

            stream.videoFramePublisher.listen { [weak self] frame in
                guard throttle.shouldEmit(),
                      let jpeg = frame.makeUIImage()?.jpegData(compressionQuality: 0.7) else { return }
                Task { @MainActor in self?.frameArrived(jpeg, from: camera) }
            }.store(in: cameraTokens)

            stream.photoDataPublisher.listen { [weak self] photo in
                Task { @MainActor in self?.finishPhoto(photo.data) }
            }.store(in: cameraTokens)

            stream.statePublisher.listen { state in
                log.info("Stream state: \(String(describing: state), privacy: .public)")
            }.store(in: cameraTokens)

            stream.errorPublisher.listen { [weak self] error in
                log.error("Stream error: \(error.description, privacy: .public)")
                Task { @MainActor in
                    guard let self, self.camera === camera else { return }
                    if error == .photoCaptureFailed {
                        self.finishPhoto(nil)
                    } else {
                        // Si después llega otra imagen, frameArrived vuelve a `live`.
                        self.cameraSubject.send(.failed(error.localizedDescription))
                    }
                }
            }.store(in: cameraTokens)

            stream.start()
            startCameraWatchdog(for: camera)
            _ = await poll(seconds: 30) {
                if self.camera !== camera { return true }
                switch self.cameraSubject.value {
                case .live, .failed: return true
                case .off, .waiting: return false
                }
            }
            if self.camera === camera, cameraSubject.value == .waiting {
                cameraSubject.send(.failed("No image from the glasses. Accept their Wi-Fi network and Local Network access."))
            }
        } catch {
            log.error("addCamera failed: \(error.localizedDescription, privacy: .public)")
            cameraSubject.send(.failed(error.localizedDescription))
        }
    }

    /// Las imágenes que llegan son la prueba de que la cámara funciona, diga lo que diga el último error.
    private func frameArrived(_ jpeg: Data, from source: Camera) {
        guard camera === source else { return }
        lastFrameAt = Date()
        cameraSubject.send(.live)
        frameSubject.send(jpeg)
    }

    /// Deja de indicar "viendo" si las imágenes se detienen (pausa en la patilla, mala señal...).
    private func startCameraWatchdog(for camera: Camera) {
        cameraWatchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled, self.camera === camera else { return }
                if self.cameraSubject.value == .live,
                   let lastFrameAt = self.lastFrameAt, Date().timeIntervalSince(lastFrameAt) > 5 {
                    self.cameraSubject.send(.waiting)
                }
            }
        }
    }

    func stopVideoStream() async {
        finishPhoto(nil)
        cameraWatchdog?.cancel()
        cameraWatchdog = nil
        lastFrameAt = nil
        cameraTokens.clear()
        cameraTokens = ListenerTokenBag()
        cameraSubject.send(.off)
        guard let camera else { return }
        self.camera = nil
        camera.stop()
        // La sesión solo admite otra cámara cuando la anterior llega a `stopped`.
        _ = await poll(seconds: 5) { camera.state == .stopped }
    }

    func captureHighResPhoto() async -> Data? {
        guard let stream = camera?.stream, pendingPhotoContinuation == nil else { return nil }
        return await withCheckedContinuation { continuation in
            pendingPhotoContinuation = continuation
            if !stream.capturePhoto(format: .jpeg) {
                finishPhoto(nil)
            }
        }
    }

    private func finishPhoto(_ data: Data?) {
        pendingPhotoContinuation?.resume(returning: data)
        pendingPhotoContinuation = nil
    }

    // MARK: - Utilidades

    /// Comprueba `condition` cada 0,25 s. Devuelve `false` si se agota el tiempo.
    private func poll(seconds: Int, until condition: () -> Bool) async -> Bool {
        for _ in 0..<(seconds * 4) {
            if condition() { return true }
            if Task.isCancelled { return false }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        return condition()
    }
}
#else
@MainActor
final class MetaDatWearablesProvider: WearablesProvider {
    private let stateSubject = CurrentValueSubject<GlassesConnectionState, Never>(.disconnected)
    private let frameSubject = PassthroughSubject<Data, Never>()

    var connectionState: GlassesConnectionState { stateSubject.value }
    var connectionStatePublisher: AnyPublisher<GlassesConnectionState, Never> { stateSubject.eraseToAnyPublisher() }
    var cameraStatePublisher: AnyPublisher<GlassesCameraState, Never> { Just(.off).eraseToAnyPublisher() }
    var videoFramePublisher: AnyPublisher<Data, Never> { frameSubject.eraseToAnyPublisher() }

    func connect() async {
        stateSubject.send(.error("Añade MWDATCore y MWDATCamera vía SPM en Xcode"))
    }
    func disconnect() async { stateSubject.send(.disconnected) }
    func startVideoStream(fps: Double) async {}
    func stopVideoStream() async {}
    func captureHighResPhoto() async -> Data? { nil }
    static func ensureConfigured() throws {}
    static func resetRegistration() async throws {}
    static func handleIncomingURL(_ url: URL) {}
}
#endif
