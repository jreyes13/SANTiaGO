import Foundation
import Combine

enum GeminiSessionState: Equatable {
    case idle
    case connecting
    case active
    case error(String)
}

struct TranscriptEntry: Identifiable, Equatable {
    let id = UUID()
    let timestamp = Date()
    let speaker: Speaker
    let text: String

    enum Speaker: String {
        case input = "Entrada"
        case gemini = "SANTiaGO"
    }
}

final class GeminiLiveClient: NSObject, ObservableObject {
    @Published private(set) var state: GeminiSessionState = .idle
    @Published private(set) var transcripts: [TranscriptEntry] = []

    var onAudioOutput: ((Data) -> Void)?
    var onInterrupted: (() -> Void)?

    private var webSocketTask: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var isSetupComplete = false

    func connect(apiKey: String, settings: BridgeSettings, profile: PromptProfile) {
        guard !apiKey.isEmpty else {
            state = .error("Falta la API Key de Google AI Studio")
            return
        }
        disconnect()
        state = .connecting
        isSetupComplete = false

        let urlString = "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=\(apiKey)"
        guard let url = URL(string: urlString) else {
            state = .error("URL de WebSocket inválida")
            return
        }

        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        self.urlSession = session
        let task = session.webSocketTask(with: url)
        self.webSocketTask = task
        task.resume()

        sendSetup(settings: settings, profile: profile)
        listenForMessages()
    }

    func disconnect() {
        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
        urlSession?.invalidateAndCancel()
        urlSession = nil
        isSetupComplete = false
        DispatchQueue.main.async {
            self.state = .idle
        }
    }

    func sendAudioChunk(_ pcm16kData: Data) {
        sendMediaChunk(mimeType: "audio/pcm;rate=16000", data: pcm16kData)
    }

    func sendVideoFrame(_ jpegData: Data) {
        sendMediaChunk(mimeType: "image/jpeg", data: jpegData)
    }

    private func sendSetup(settings: BridgeSettings, profile: PromptProfile) {
        let prompt = settings.customSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? profile.systemPrompt
            : settings.customSystemPrompt

        let payload: [String: Any] = [
            "setup": [
                "model": settings.modelName,
                "generationConfig": [
                    "responseModalities": ["AUDIO"],
                    "speechConfig": [
                        "voiceConfig": [
                            "prebuiltVoiceConfig": [
                                "voiceName": settings.voiceName
                            ]
                        ]
                    ]
                ],
                "systemInstruction": [
                    "parts": [["text": prompt]]
                ],
                "inputAudioTranscription": [:],
                "outputAudioTranscription": [:]
            ]
        ]
        sendJSON(payload)
    }

    private func sendMediaChunk(mimeType: String, data: Data) {
        guard isSetupComplete else { return }
        let payload: [String: Any] = [
            "realtimeInput": [
                "mediaChunks": [
                    [
                        "mimeType": mimeType,
                        "data": data.base64EncodedString()
                    ]
                ]
            ]
        ]
        sendJSON(payload)
    }

    private func sendJSON(_ object: [String: Any]) {
        guard let jsonData = try? JSONSerialization.data(withJSONObject: object),
              let jsonText = String(data: jsonData, encoding: .utf8) else { return }
        webSocketTask?.send(.string(jsonText)) { [weak self] error in
            if let error {
                DispatchQueue.main.async {
                    self?.state = .error(error.localizedDescription)
                }
            }
        }
    }

    private func listenForMessages() {
        webSocketTask?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                if case .string(let text) = message {
                    self.handleServerMessage(text)
                } else if case .data(let data) = message,
                          let text = String(data: data, encoding: .utf8) {
                    self.handleServerMessage(text)
                }
                self.listenForMessages()
            case .failure(let error):
                DispatchQueue.main.async {
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }

    private func handleServerMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return
        }

        if json["setupComplete"] != nil {
            isSetupComplete = true
            DispatchQueue.main.async {
                self.state = .active
            }
            return
        }

        guard let serverContent = json["serverContent"] as? [String: Any] else { return }

        if let interrupted = serverContent["interrupted"] as? Bool, interrupted {
            onInterrupted?()
        }

        if let inputTrans = serverContent["inputTranscription"] as? [String: Any],
           let text = inputTrans["text"] as? String, !text.isEmpty {
            appendTranscript(.input, text: text)
        }

        if let outputTrans = serverContent["outputTranscription"] as? [String: Any],
           let text = outputTrans["text"] as? String, !text.isEmpty {
            appendTranscript(.gemini, text: text)
        }

        if let modelTurn = serverContent["modelTurn"] as? [String: Any],
           let parts = modelTurn["parts"] as? [[String: Any]] {
            for part in parts {
                if let inlineData = part["inlineData"] as? [String: Any],
                   let b64 = inlineData["data"] as? String,
                   let audioData = Data(base64Encoded: b64) {
                    onAudioOutput?(audioData)
                }
            }
        }
    }

    private func appendTranscript(_ speaker: TranscriptEntry.Speaker, text: String) {
        DispatchQueue.main.async {
            self.transcripts.append(TranscriptEntry(speaker: speaker, text: text))
        }
    }
}

extension GeminiLiveClient: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        DispatchQueue.main.async {
            if self.state != .idle {
                self.state = .idle
            }
        }
    }
}
