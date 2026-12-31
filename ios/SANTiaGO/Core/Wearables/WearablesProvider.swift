import Foundation
import Combine
import UIKit

enum GlassesConnectionState: Equatable {
    case disconnected
    case connecting
    case connected(deviceName: String, batteryPercent: Int?)
    case error(String)
}

/// Estado del vídeo, independiente de la conexión: un fallo de cámara no desconecta las gafas.
enum GlassesCameraState: Equatable {
    case off
    case waiting
    /// Llegan imágenes ahora mismo.
    case live
    case failed(String)
}

@MainActor
protocol WearablesProvider: AnyObject {
    var connectionState: GlassesConnectionState { get }
    var connectionStatePublisher: AnyPublisher<GlassesConnectionState, Never> { get }
    var cameraStatePublisher: AnyPublisher<GlassesCameraState, Never> { get }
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
    private let cameraSubject = CurrentValueSubject<GlassesCameraState, Never>(.off)
    private var streamTask: Task<Void, Never>?

    var cameraStatePublisher: AnyPublisher<GlassesCameraState, Never> {
        cameraSubject.eraseToAnyPublisher()
    }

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
                if let jpeg = Self.testFrame() {
                    cameraSubject.send(.live)
                    frameSubject.send(jpeg)
                }
                try? await Task.sleep(nanoseconds: intervalNs)
            }
        }
    }

    func stopVideoStream() async {
        streamTask?.cancel()
        streamTask = nil
        cameraSubject.send(.off)
    }

    /// Imagen de prueba con la hora, para ver que el vídeo avanza sin gafas.
    private static func testFrame() -> Data? {
        let size = CGSize(width: 360, height: 640)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor(red: 0.45, green: 0.54, blue: 0.68, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let time = Date().formatted(date: .omitted, time: .standard)
            ("MOCK\n" + time as NSString).draw(at: CGPoint(x: 90, y: 260), withAttributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 40, weight: .bold),
                .foregroundColor: UIColor.white
            ])
        }.jpegData(compressionQuality: 0.7)
    }

    func captureHighResPhoto() async -> Data? {
        Self.testFrame()
    }
}
