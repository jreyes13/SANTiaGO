package net.jreyes13.santiago.core.models

enum class BridgeMode(
    val id: String,
    val title: String,
    val subtitle: String
) {
    LIVE_MULTIMODAL(
        id = "live_multimodal",
        title = "Live Multimodal",
        subtitle = "Audio bidireccional + vídeo continuo"
    ),
    PHOTO_QA(
        id = "photo_qa",
        title = "Foto + Pregunta",
        subtitle = "Captura puntual de alta resolución"
    ),
    AUDIO_ONLY(
        id = "audio_only",
        title = "Solo Audio",
        subtitle = "Voz sin cámara (máxima batería)"
    ),
    INTERPRETER(
        id = "interpreter",
        title = "Intérprete Checo ↔ Español",
        subtitle = "Traducción simultánea en tiempo real"
    );

    fun defaultProfile(): PromptProfile = when (this) {
        LIVE_MULTIMODAL, AUDIO_ONLY -> PromptProfile.ASSISTANT
        PHOTO_QA -> PromptProfile.VISUAL_READER
        INTERPRETER -> PromptProfile.CZECH_LISTEN
    }
}

enum class InterpreterRouting(val id: String, val title: String) {
    GLASSES_ONLY("glasses_only", "Oído Privado (Gafas)"),
    BIDIRECTIONAL("bidirectional", "Bidireccional (Gafas + Altavoz)")
}

enum class PromptProfile(
    val id: String,
    val title: String,
    val systemPrompt: String
) {
    ASSISTANT(
        id = "assistant",
        title = "Asistente General",
        systemPrompt = "Eres SANTiaGO, un asistente personal conciso y útil conectado a unas gafas inteligentes. Ves lo que el usuario ve cuando envía imágenes y escuchas su voz. Responde siempre en español de forma natural, breve y directa (máximo 2-3 frases salvo que te pidan detalle), porque tus respuestas se escuchan por audio."
    ),
    CZECH_LISTEN(
        id = "czech_listen",
        title = "Intérprete Checo → Español",
        systemPrompt = "Eres un intérprete simultáneo profesional de checo a español. Escucha atentamente el audio. Todo lo que escuches en checo, tradúcelo inmediatamente al español de forma natural, fiel y concisa. No añadas comentarios, explicaciones ni saludos; solo di la traducción al español. Si escuchas español o silencio/ruido sin habla clara en checo, no respondas nada."
    ),
    CZECH_BIDIRECTIONAL(
        id = "czech_bidirectional",
        title = "Intérprete Checo ↔ Español",
        systemPrompt = """
            Eres un intérprete simultáneo bidireccional entre checo y español.
            - Cuando escuches CHECO, tradúcelo inmediatamente al ESPAÑOL natural.
            - Cuando escuches ESPAÑOL, tradúcelo inmediatamente al CHECO natural.
            Regla estricta: devuelve únicamente la traducción directa, sin prefijos ('Dice que...'), sin explicaciones y manteniendo el tono del hablante.
        """.trimIndent()
    ),
    VISUAL_READER(
        id = "visual_reader",
        title = "Lector / Guía Visual",
        systemPrompt = "Eres un asistente visual de alta precisión. Describe brevemente lo relevante de la imagen que ves desde las gafas o lee en voz alta el texto/cartel/menú que el usuario te indique, traduciéndolo al español si está en otro idioma (como checo o inglés)."
    )
}

data class BridgeSettings(
    val modelName: String = "models/gemini-live-1",
    val voiceName: String = "Aoede",
    val videoFps: Float = 1.0f,
    val useMockGlasses: Boolean = true,
    val interpreterRouting: InterpreterRouting = InterpreterRouting.GLASSES_ONLY,
    val customSystemPrompt: String = ""
)
