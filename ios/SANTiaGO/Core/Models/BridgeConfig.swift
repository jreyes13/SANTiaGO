import Foundation

enum BridgeMode: String, CaseIterable, Identifiable, Codable {
    case liveMultimodal = "live_multimodal"
    case photoQA = "photo_qa"
    case audioOnly = "audio_only"
    case interpreter = "interpreter"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .liveMultimodal: return "Live Multimodal"
        case .photoQA: return "Foto + Pregunta"
        case .audioOnly: return "Solo Audio"
        case .interpreter: return "Intérprete Checo ↔ Español"
        }
    }

    var subtitle: String {
        switch self {
        case .liveMultimodal: return "Audio bidireccional + vídeo continuo"
        case .photoQA: return "Captura puntual de alta resolución"
        case .audioOnly: return "Voz sin cámara (máxima batería)"
        case .interpreter: return "Traducción simultánea en tiempo real"
        }
    }

    var defaultProfile: PromptProfile {
        switch self {
        case .liveMultimodal, .audioOnly: return .assistant
        case .photoQA: return .visualReader
        case .interpreter: return .czechListen
        }
    }
}

enum InterpreterRouting: String, CaseIterable, Identifiable, Codable {
    case glassesOnly = "glasses_only"
    case bidirectional = "bidirectional"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .glassesOnly: return "Oído Privado (Gafas)"
        case .bidirectional: return "Bidireccional (Gafas + Altavoz)"
        }
    }
}

enum PromptProfile: String, CaseIterable, Identifiable, Codable {
    case assistant = "assistant"
    case czechListen = "czech_listen"
    case czechBidirectional = "czech_bidirectional"
    case visualReader = "visual_reader"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .assistant: return "Asistente General"
        case .czechListen: return "Intérprete Checo → Español"
        case .czechBidirectional: return "Intérprete Checo ↔ Español"
        case .visualReader: return "Lector / Guía Visual"
        }
    }

    var systemPrompt: String {
        switch self {
        case .assistant:
            return "Eres SANTiaGO, un asistente personal conciso y útil conectado a unas gafas inteligentes. Ves lo que el usuario ve cuando envía imágenes y escuchas su voz. Responde siempre en español de forma natural, breve y directa (máximo 2-3 frases salvo que te pidan detalle), porque tus respuestas se escuchan por audio."
        case .czechListen:
            return "Eres un intérprete simultáneo profesional de checo a español. Escucha atentamente el audio. Todo lo que escuches en checo, tradúcelo inmediatamente al español de forma natural, fiel y concisa. No añadas comentarios, explicaciones ni saludos; solo di la traducción al español. Si escuchas español o silencio/ruido sin habla clara en checo, no respondas nada."
        case .czechBidirectional:
            return """
            Eres un intérprete simultáneo bidireccional entre checo y español.
            - Cuando escuches CHECO, tradúcelo inmediatamente al ESPAÑOL natural.
            - Cuando escuches ESPAÑOL, tradúcelo inmediatamente al CHECO natural.
            Regla estricta: devuelve únicamente la traducción directa, sin prefijos ('Dice que...'), sin explicaciones y manteniendo el tono del hablante.
            """
        case .visualReader:
            return "Eres un asistente visual de alta precisión. Describe brevemente lo relevante de la imagen que ves desde las gafas o lee en voz alta el texto/cartel/menú que el usuario te indique, traduciéndolo al español si está en otro idioma (como checo o inglés)."
        }
    }
}

struct BridgeSettings: Codable {
    var modelName: String = "models/gemini-live-1"
    var voiceName: String = "Aoede"
    var videoFPS: Double = 1.0
    var useMockGlasses: Bool = true
    var interpreterRouting: InterpreterRouting = .glassesOnly
    var customSystemPrompt: String = ""
}
