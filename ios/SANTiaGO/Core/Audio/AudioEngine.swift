import AVFoundation
import Combine
import Foundation

/// Lo que la pantalla necesita saber del audio. Solo se modifica en el hilo principal.
final class AudioMeter: ObservableObject {
    @Published fileprivate(set) var isCapturing = false
    @Published fileprivate(set) var inputLevel: Double = 0
    @Published fileprivate(set) var isPlaying = false
    @Published fileprivate(set) var usesBluetoothMic = false
}

final class AudioEngine {
    var onAudioInput: ((Data) -> Void)?

    let meter = AudioMeter()
    private var pendingBuffers = 0

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var converter: AVAudioConverter?
    private var isRunning = false

    private let targetInputFormat = AVAudioFormat(
        commonFormat: .pcmFormatInt16,
        sampleRate: 16_000,
        channels: 1,
        interleaved: true
    )!

    // El mezclador de AVAudioEngine trabaja en Float32; el PCM16 de Gemini se convierte al encolar.
    private let playbackFormat = AVAudioFormat(
        commonFormat: .pcmFormatFloat32,
        sampleRate: 24_000,
        channels: 1,
        interleaved: false
    )!
    private var configurationObserver: NSObjectProtocol?

    func start(routing: InterpreterRouting) throws {
        guard !isRunning else { return }

        let session = AVAudioSession.sharedInstance()
        var options: AVAudioSession.CategoryOptions = [.allowBluetoothHFP, .allowBluetoothA2DP]
        if routing == .bidirectional {
            options.insert(.defaultToSpeaker)
        }
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
        try session.setActive(true)
        // El micrófono de las gafas llega por HFP; sin esto iOS puede elegir el del iPhone.
        if let glassesMic = session.availableInputs?.first(where: { $0.portType == .bluetoothHFP }) {
            try session.setPreferredInput(glassesMic)
        }

        if !engine.attachedNodes.contains(playerNode) {
            engine.attach(playerNode)
            engine.connect(playerNode, to: engine.mainMixerNode, format: playbackFormat)
        }

        try startEngine()
        isRunning = true

        // Al entrar o salir la ruta HFP cambia el formato de entrada y el motor se detiene.
        configurationObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main
        ) { [weak self] _ in
            guard let self, self.isRunning else { return }
            do {
                try self.startEngine()
            } catch {
                self.meter.isCapturing = false
                print("AudioEngine restart error: \(error)")
            }
        }
    }

    private func startEngine() throws {
        let inputNode = engine.inputNode
        inputNode.removeTap(onBus: 0)
        let hwFormat = inputNode.outputFormat(forBus: 0)
        guard hwFormat.sampleRate > 0, hwFormat.channelCount > 0 else {
            throw NSError(domain: "SANTiaGO.AudioEngine", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "No microphone available"
            ])
        }
        converter = AVAudioConverter(from: hwFormat, to: targetInputFormat)
        inputNode.installTap(onBus: 0, bufferSize: 1600, format: hwFormat) { [weak self] buffer, _ in
            self?.processInputBuffer(buffer)
        }
        engine.prepare()
        try engine.start()
        playerNode.play()
        meter.usesBluetoothMic = AVAudioSession.sharedInstance().currentRoute.inputs
            .contains { $0.portType == .bluetoothHFP }
    }

    func stop() {
        guard isRunning else { return }
        if let configurationObserver {
            NotificationCenter.default.removeObserver(configurationObserver)
        }
        configurationObserver = nil
        engine.inputNode.removeTap(onBus: 0)
        playerNode.stop()
        engine.stop()
        isRunning = false
        meter.isCapturing = false
        meter.inputLevel = 0
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func enqueueOutputAudio(_ pcm24kData: Data) {
        guard isRunning else { return }
        let frameCount = UInt32(pcm24kData.count / 2)
        guard frameCount > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: playbackFormat, frameCapacity: frameCount),
              let channelData = buffer.floatChannelData else { return }

        buffer.frameLength = frameCount
        pcm24kData.withUnsafeBytes { rawBuffer in
            for i in 0..<Int(frameCount) {
                let sample = rawBuffer.loadUnaligned(fromByteOffset: i * 2, as: Int16.self)
                channelData[0][i] = Float(Int16(littleEndian: sample)) / 32_768
            }
        }
        // Se llama desde el hilo del WebSocket; el contador vive en el principal.
        DispatchQueue.main.async {
            self.pendingBuffers += 1
            self.meter.isPlaying = true
        }
        playerNode.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [weak self] _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.pendingBuffers -= 1
                if self.pendingBuffers == 0 { self.meter.isPlaying = false }
            }
        }
    }

    func interrupt() {
        guard isRunning else { return }
        playerNode.stop()
        playerNode.play()
    }

    private func processInputBuffer(_ buffer: AVAudioPCMBuffer) {
        guard let converter else { return }
        let ratio = targetInputFormat.sampleRate / buffer.format.sampleRate
        let outCapacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 1
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetInputFormat, frameCapacity: outCapacity) else { return }

        var error: NSError?
        var consumed = false
        converter.convert(to: outBuffer, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard error == nil, outBuffer.frameLength > 0,
              let channelData = outBuffer.int16ChannelData else { return }
        let byteCount = Int(outBuffer.frameLength) * 2
        let data = Data(bytes: channelData[0], count: byteCount)
        onAudioInput?(data)

        let samples = UnsafeBufferPointer(start: channelData[0], count: Int(outBuffer.frameLength))
        let energy = samples.reduce(0.0) { $0 + pow(Double($1) / 32_768, 2) } / Double(samples.count)
        // De -50 dB (silencio) a -15 dB (voz cercana).
        let level = min(1, max(0, (10 * log10(max(energy, 1e-9)) + 50) / 35))
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isRunning else { return }
            self.meter.isCapturing = true
            self.meter.inputLevel = level
        }
    }
}
