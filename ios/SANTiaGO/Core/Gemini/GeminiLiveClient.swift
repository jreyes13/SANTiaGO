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
    var text: String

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
    private var startsNewTurn = true

    func connect(apiKey: String, settings: BridgeSettings, profile: PromptProfile) {
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            state = .error("Falta la API Key de Google AI Studio")
            return
        }
        disconnect()
        state = .connecting
        isSetupComplete = false

        let urlString = "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=\(cleanKey)"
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
        // Síncrono: si se aplaza, connect() vería su `.connecting` pisado por este `.idle`.
        state = .idle
    }

    func sendAudioChunk(_ pcm16kData: Data) {
        sendRealtimeInput(field: "audio", mimeType: "audio/pcm;rate=16000", data: pcm16kData)
    }

    func sendVideoFrame(_ jpegData: Data) {
        sendRealtimeInput(field: "video", mimeType: "image/jpeg", data: jpegData)
    }

    /// Envía una foto con una petición como un único turno, para que Gemini responda a esa imagen.
    /// `realtimeInput` no garantiza el orden entre imagen y texto; `clientContent` sí.
    func sendPhoto(_ jpegData: Data, request: String) {
        guard isSetupComplete else { return }
        sendJSON([
            "clientContent": [
                "turns": [[
                    "role": "user",
                    "parts": [
                        ["inlineData": ["mimeType": "image/jpeg", "data": jpegData.base64EncodedString()]],
                        ["text": request]
                    ]
                ]],
                "turnComplete": true
            ]
        ])
        startsNewTurn = true
        transcripts.append(TranscriptEntry(speaker: .input, text: "📷"))
        startsNewTurn = true
    }

    private func sendSetup(settings: BridgeSettings, profile: PromptProfile) {
        let prompt = profile.systemPrompt(settings: settings)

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
                "outputAudioTranscription": [:],
                // Sin compresión, las sesiones con vídeo se cortan a los 2 minutos.
                "contextWindowCompression": ["slidingWindow": [:]]
            ]
        ]
        sendJSON(payload)
    }

    private func sendRealtimeInput(field: String, mimeType: String, data: Data) {
        guard isSetupComplete else { return }
        let payload: [String: Any] = [
            "realtimeInput": [
                field: [
                    "mimeType": mimeType,
                    "data": data.base64EncodedString()
                ]
            ]
        ]
        sendJSON(payload)
    }

    private func sendJSON(_ object: [String: Any]) {
        guard let jsonData = try? JSONSerialization.data(withJSONObject: object),
              let jsonText = String(data: jsonData, encoding: .utf8) else { return }
        guard let task = webSocketTask else { return }
        task.send(.string(jsonText)) { [weak self] error in
            if let error, let self, task === self.webSocketTask {
                DispatchQueue.main.async {
                    self.state = .error(error.localizedDescription)
                }
            }
        }
    }

    private func listenForMessages() {
        guard let task = webSocketTask else { return }
        task.receive { [weak self] result in
            // Ignora los callbacks de un socket que ya se cerró o se sustituyó.
            guard let self, task === self.webSocketTask else { return }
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

        if let errorObj = json["error"] as? [String: Any] {
            let msg = errorObj["message"] as? String ?? "Error de Gemini Live API"
            DispatchQueue.main.async {
                self.state = .error(msg)
            }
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

        // Si el servidor sigue respondiendo, la sesión está viva aunque hubiera un error pasajero.
        DispatchQueue.main.async {
            if self.webSocketTask != nil, self.isSetupComplete, self.state != .active {
                self.state = .active
            }
        }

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

        if serverContent["turnComplete"] as? Bool == true {
            DispatchQueue.main.async { self.startsNewTurn = true }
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
            // El texto llega a trozos: se une al último mensaje de la misma voz en el mismo turno.
            if !self.startsNewTurn, let last = self.transcripts.indices.last,
               self.transcripts[last].speaker == speaker {
                self.transcripts[last].text += text
            } else {
                self.transcripts.append(TranscriptEntry(speaker: speaker, text: text))
            }
            self.startsNewTurn = false
        }
    }
}

extension GeminiLiveClient: URLSessionWebSocketDelegate {
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        let reasonText = reason.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        DispatchQueue.main.async {
            guard webSocketTask === self.webSocketTask else { return }
            if closeCode != .normalClosure && closeCode != .goingAway {
                let detail = reasonText.isEmpty ? "Código \(closeCode.rawValue)" : reasonText
                self.state = .error("Conexión cerrada: \(detail)")
            } else if self.state != .idle {
                self.state = .idle
            }
        }
    }
}
