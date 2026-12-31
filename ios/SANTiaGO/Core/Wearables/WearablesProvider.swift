import Foundation
import Combine

enum GlassesConnectionState: Equatable {
    case disconnected
    case connecting
    case connected(deviceName: String, batteryPercent: Int?)
    case error(String)
}

@MainActor
protocol WearablesProvider: AnyObject {
    var connectionState: GlassesConnectionState { get }
    var connectionStatePublisher: AnyPublisher<GlassesConnectionState, Never> { get }
    var videoFramePublisher: AnyPublisher<Data, Never> { get }

    func connect() async
    func disconnect() async
    func startVideoStream(fps: Double) async
    func stopVideoStream() async
    func captureHighResPhoto() async -> Data?
}

@MainActor
final class MockWearablesProvider: WearablesProvider {
    private let stateSubject = CurrentValueSubject<GlassesConnectionState, Never>(.disconnected)
    private let frameSubject = PassthroughSubject<Data, Never>()
    private var streamTask: Task<Void, Never>?

    var connectionState: GlassesConnectionState { stateSubject.value }
    var connectionStatePublisher: AnyPublisher<GlassesConnectionState, Never> {
        stateSubject.eraseToAnyPublisher()
    }
    var videoFramePublisher: AnyPublisher<Data, Never> {
        frameSubject.eraseToAnyPublisher()
    }

    func connect() async {
        stateSubject.send(.connecting)
        try? await Task.sleep(nanoseconds: 500_000_000)
        stateSubject.send(.connected(deviceName: "Ray-Ban Meta Gen 2 (Mock)", batteryPercent: 88))
    }

    func disconnect() async {
        await stopVideoStream()
        stateSubject.send(.disconnected)
    }

    func startVideoStream(fps: Double) async {
        await stopVideoStream()
        let intervalNs = UInt64(max(0.2, 1.0 / max(0.1, fps)) * 1_000_000_000)
        streamTask = Task {
            while !Task.isCancelled {
                // En Fase 2 se inyectará un frame JPEG real de cámara del móvil o imagen de prueba
                try? await Task.sleep(nanoseconds: intervalNs)
            }
        }
    }

    func stopVideoStream() async {
        streamTask?.cancel()
        streamTask = nil
    }

    func captureHighResPhoto() async -> Data? {
        return nil
    }
}
