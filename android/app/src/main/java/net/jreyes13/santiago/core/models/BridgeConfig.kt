package net.jreyes13.santiago.core.models

enum class AppLanguage(val code: String, val title: String) {
    ENGLISH("en", "English"),
    SPANISH("es", "Español")
}

enum class SupportedLanguage(val rawName: String, private val enLabel: String, private val esLabel: String) {
    CZECH("Czech", "🇨🇿 Czech", "🇨🇿 Checo"),
    SPANISH("Spanish", "🇪🇸 Spanish", "🇪🇸 Español"),
    ENGLISH("English", "🇬🇧 English", "🇬🇧 Inglés"),
    FRENCH("French", "🇫🇷 French", "🇫🇷 Francés"),
    GERMAN("German", "🇩🇪 German", "🇩🇪 Alemán"),
    ITALIAN("Italian", "🇮🇹 Italian", "🇮🇹 Italiano"),
    PORTUGUESE("Portuguese", "🇵🇹 Portuguese", "🇵🇹 Portugués"),
    POLISH("Polish", "🇵🇱 Polish", "🇵🇱 Polaco"),
    JAPANESE("Japanese", "🇯🇵 Japanese", "🇯🇵 Japonés");

    fun label(lang: AppLanguage): String = if (lang == AppLanguage.SPANISH) esLabel else enLabel
}

enum class BridgeMode(
    val id: String,
    private val enTitle: String,
    private val esTitle: String,
    private val enSubtitle: String,
    private val esSubtitle: String
) {
    LIVE_MULTIMODAL(
        id = "live_multimodal",
        enTitle = "Live Multimodal",
        esTitle = "Live Multimodal",
        enSubtitle = "Two-way audio + continuous POV video",
        esSubtitle = "Audio bidireccional + vídeo continuo"
    ),
    PHOTO_QA(
        id = "photo_qa",
        enTitle = "Photo + Q&A",
        esTitle = "Foto + Pregunta",
        enSubtitle = "On-demand high-resolution capture",
        esSubtitle = "Captura puntual de alta resolución"
    ),
    AUDIO_ONLY(
        id = "audio_only",
        enTitle = "Audio Only",
        esTitle = "Solo Audio",
        enSubtitle = "Voice without camera (max battery)",
        esSubtitle = "Voz sin cámara (máxima batería)"
    ),
    INTERPRETER(
        id = "interpreter",
        enTitle = "Live Interpreter",
        esTitle = "Intérprete Simultáneo",
        enSubtitle = "Real-time multi-language translation",
        esSubtitle = "Traducción simultánea multi-idioma en tiempo real"
    );

    fun title(lang: AppLanguage): String = if (lang == AppLanguage.SPANISH) esTitle else enTitle
    fun subtitle(lang: AppLanguage): String = if (lang == AppLanguage.SPANISH) esSubtitle else enSubtitle

    fun defaultProfile(): PromptProfile = when (this) {
        LIVE_MULTIMODAL, AUDIO_ONLY -> PromptProfile.ASSISTANT
        PHOTO_QA -> PromptProfile.VISUAL_READER
        INTERPRETER -> PromptProfile.INTERPRETER
    }
}

enum class InterpreterRouting(val id: String, private val enTitle: String, private val esTitle: String) {
    GLASSES_ONLY("glasses_only", "Private Ear (Glasses)", "Oído Privado (Gafas)"),
    BIDIRECTIONAL("bidirectional", "Two-Way (Glasses + Speaker)", "Bidireccional (Gafas + Altavoz)");

    fun title(lang: AppLanguage): String = if (lang == AppLanguage.SPANISH) esTitle else enTitle
}

enum class PromptProfile(val id: String) {
    ASSISTANT("assistant"),
    INTERPRETER("interpreter"),
    VISUAL_READER("visual_reader");

    fun systemPrompt(settings: BridgeSettings): String {
        val custom = settings.customSystemPrompt.trim()
        if (custom.isNotEmpty()) return custom

        return when (this) {
            ASSISTANT -> "You are SANTiaGO, a concise and helpful personal AI assistant connected to smart glasses. You see what the user sees when images are sent and hear their voice. Always reply in ${settings.targetLanguage.rawName} naturally, briefly, and directly (max 2-3 sentences unless asked for detail), since your responses are played as audio."
            INTERPRETER -> {
                val src = settings.sourceLanguage.rawName
                val dst = settings.targetLanguage.rawName
                if (settings.interpreterRouting == InterpreterRouting.BIDIRECTIONAL) {
                    """
                        You are a simultaneous two-way interpreter between $src and $dst.
                        - When you hear $src, immediately translate it into natural $dst.
                        - When you hear $dst, immediately translate it into natural $src.
                        Strict rule: output only the direct translation, with no prefixes ('They said...'), no explanations, and preserving the speaker's tone.
                    """.trimIndent()
                } else {
                    "You are a professional simultaneous interpreter from $src to $dst. Listen carefully to the audio. Everything you hear in $src, immediately translate into natural, accurate, concise $dst. Do not add commentary, explanations, or greetings; only speak the translation. If you hear $dst or silence/noise without clear $src speech, do not respond."
                }
            }
            VISUAL_READER -> "You are a high-precision visual assistant. Briefly describe what is relevant in the image from the glasses or read aloud any text, sign, or menu the user points at, translating it into ${settings.targetLanguage.rawName} if it is in another language."
        }
    }
}

data class BridgeSettings(
    val appLanguage: AppLanguage = AppLanguage.ENGLISH,
    val modelName: String = "models/gemini-live-1",
    val voiceName: String = "Aoede",
    val videoFps: Float = 1.0f,
    val useMockGlasses: Boolean = false,
    val interpreterRouting: InterpreterRouting = InterpreterRouting.GLASSES_ONLY,
    val sourceLanguage: SupportedLanguage = SupportedLanguage.CZECH,
    val targetLanguage: SupportedLanguage = SupportedLanguage.ENGLISH,
    val customSystemPrompt: String = ""
)
