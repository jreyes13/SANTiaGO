import AVFoundation
import Foundation

final class AudioEngine {
    var onAudioInput: ((Data) -> Void)?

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
        playerNode.scheduleBuffer(buffer)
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
    }
}
