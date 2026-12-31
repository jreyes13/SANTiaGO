import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Codable {
    case english = "en"
    case spanish = "es"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .english: return "English"
        case .spanish: return "Español"
        }
    }
}

enum SupportedLanguage: String, CaseIterable, Identifiable, Codable {
    case czech = "Czech"
    case spanish = "Spanish"
    case english = "English"
    case french = "French"
    case german = "German"
    case italian = "Italian"
    case portuguese = "Portuguese"
    case polish = "Polish"
    case japanese = "Japanese"

    var id: String { rawValue }

    func label(in lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.czech, .english): return "🇨🇿 Czech"
        case (.czech, .spanish): return "🇨🇿 Checo"
        case (.spanish, .english): return "🇪🇸 Spanish"
        case (.spanish, .spanish): return "🇪🇸 Español"
        case (.english, .english): return "🇬🇧 English"
        case (.english, .spanish): return "🇬🇧 Inglés"
        case (.french, .english): return "🇫🇷 French"
        case (.french, .spanish): return "🇫🇷 Francés"
        case (.german, .english): return "🇩🇪 German"
        case (.german, .spanish): return "🇩🇪 Alemán"
        case (.italian, .english): return "🇮🇹 Italian"
        case (.italian, .spanish): return "🇮🇹 Italiano"
        case (.portuguese, .english): return "🇵🇹 Portuguese"
        case (.portuguese, .spanish): return "🇵🇹 Portugués"
        case (.polish, .english): return "🇵🇱 Polish"
        case (.polish, .spanish): return "🇵🇱 Polaco"
        case (.japanese, .english): return "🇯🇵 Japanese"
        case (.japanese, .spanish): return "🇯🇵 Japonés"
        }
    }
}

enum BridgeMode: String, CaseIterable, Identifiable, Codable {
    case liveMultimodal = "live_multimodal"
    case photoQA = "photo_qa"
    case audioOnly = "audio_only"
    case interpreter = "interpreter"

    var id: String { rawValue }

    func title(in lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.liveMultimodal, .english): return "Live Multimodal"
        case (.liveMultimodal, .spanish): return "Live Multimodal"
        case (.photoQA, .english): return "Photo + Q&A"
        case (.photoQA, .spanish): return "Foto + Pregunta"
        case (.audioOnly, .english): return "Audio Only"
        case (.audioOnly, .spanish): return "Solo Audio"
        case (.interpreter, .english): return "Live Interpreter"
        case (.interpreter, .spanish): return "Intérprete Simultáneo"
        }
    }

    func subtitle(in lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.liveMultimodal, .english): return "Two-way audio + continuous POV video"
        case (.liveMultimodal, .spanish): return "Audio bidireccional + vídeo continuo"
        case (.photoQA, .english): return "On-demand high-resolution capture"
        case (.photoQA, .spanish): return "Captura puntual de alta resolución"
        case (.audioOnly, .english): return "Voice without camera (max battery)"
        case (.audioOnly, .spanish): return "Voz sin cámara (máxima batería)"
        case (.interpreter, .english): return "Real-time multi-language translation"
        case (.interpreter, .spanish): return "Traducción simultánea multi-idioma en tiempo real"
        }
    }

    var usesCamera: Bool {
        self == .liveMultimodal || self == .photoQA
    }

    var defaultProfile: PromptProfile {
        switch self {
        case .liveMultimodal, .audioOnly: return .assistant
        case .photoQA: return .visualReader
        case .interpreter: return .interpreter
        }
    }
}

enum InterpreterRouting: String, CaseIterable, Identifiable, Codable {
    case glassesOnly = "glasses_only"
    case bidirectional = "bidirectional"

    var id: String { rawValue }

    func title(in lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.glassesOnly, .english): return "Private Ear (Glasses)"
        case (.glassesOnly, .spanish): return "Oído Privado (Gafas)"
        case (.bidirectional, .english): return "Two-Way (Glasses + Speaker)"
        case (.bidirectional, .spanish): return "Bidireccional (Gafas + Altavoz)"
        }
    }
}

enum PromptProfile: String, CaseIterable, Identifiable, Codable {
    case assistant = "assistant"
    case interpreter = "interpreter"
    case visualReader = "visual_reader"

    var id: String { rawValue }

    func systemPrompt(settings: BridgeSettings) -> String {
        let custom = settings.customSystemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }

        switch self {
        case .assistant:
            return "You are SANTiaGO, a concise and helpful personal AI assistant connected to smart glasses. You see what the user sees when images are sent and hear their voice. Always reply in \(settings.targetLanguage.rawValue) naturally, briefly, and directly (max 2-3 sentences unless asked for detail), since your responses are played as audio."
        case .interpreter:
            let src = settings.sourceLanguage.rawValue
            let dst = settings.targetLanguage.rawValue
            if settings.interpreterRouting == .bidirectional {
                return """
                You are a simultaneous two-way interpreter between \(src) and \(dst).
                - When you hear \(src), immediately translate it into natural \(dst).
                - When you hear \(dst), immediately translate it into natural \(src).
                Strict rule: output only the direct translation, with no prefixes ('They said...'), no explanations, and preserving the speaker's tone.
                """
            } else {
                return "You are a professional simultaneous interpreter from \(src) to \(dst). Listen carefully to the audio. Everything you hear in \(src), immediately translate into natural, accurate, concise \(dst). Do not add commentary, explanations, or greetings; only speak the translation. If you hear \(dst) or silence/noise without clear \(src) speech, do not respond."
            }
        case .visualReader:
            return "You are a high-precision visual assistant. Briefly describe what is relevant in the image from the glasses or read aloud any text, sign, or menu the user points at, translating it into \(settings.targetLanguage.rawValue) if it is in another language."
        }
    }
}

struct BridgeSettings: Codable {
    var appLanguage: AppLanguage = .english
    var modelName: String = "models/gemini-live-1"
    var voiceName: String = "Aoede"
    var videoFPS: Double = 1.0
    var useMockGlasses: Bool = false
    var interpreterRouting: InterpreterRouting = .glassesOnly
    var sourceLanguage: SupportedLanguage = .czech
    var targetLanguage: SupportedLanguage = .english
    var customSystemPrompt: String = ""

    private static let storageKey = "santiago_bridge_settings_v1"

    static func load() -> BridgeSettings {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(BridgeSettings.self, from: data) else {
            return BridgeSettings()
        }
        return decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
