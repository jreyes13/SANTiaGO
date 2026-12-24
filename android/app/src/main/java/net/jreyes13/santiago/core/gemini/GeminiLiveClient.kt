package net.jreyes13.santiago.core.gemini

import android.util.Base64
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import net.jreyes13.santiago.core.models.BridgeSettings
import net.jreyes13.santiago.core.models.PromptProfile
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import org.json.JSONArray
import org.json.JSONObject

sealed interface GeminiSessionState {
    data object Idle : GeminiSessionState
    data object Connecting : GeminiSessionState
    data object Active : GeminiSessionState
    data class Error(val message: String) : GeminiSessionState
}

data class TranscriptEntry(
    val speaker: Speaker,
    val text: String
) {
    enum class Speaker(val label: String) {
        INPUT("Entrada"),
        GEMINI("SANTiaGO")
    }
}

class GeminiLiveClient(
    private val httpClient: OkHttpClient = OkHttpClient()
) {
    private val _state = MutableStateFlow<GeminiSessionState>(GeminiSessionState.Idle)
    val state: StateFlow<GeminiSessionState> = _state.asStateFlow()

    private val _transcripts = MutableStateFlow<List<TranscriptEntry>>(emptyList())
    val transcripts: StateFlow<List<TranscriptEntry>> = _transcripts.asStateFlow()

    var onAudioOutput: ((ByteArray) -> Unit)? = null
    var onInterrupted: (() -> Unit)? = null

    private var webSocket: WebSocket? = null
    private var isSetupComplete = false

    fun connect(apiKey: String, settings: BridgeSettings, profile: PromptProfile) {
        if (apiKey.isBlank()) {
            _state.value = GeminiSessionState.Error("Falta la API Key de Google AI Studio")
            return
        }
        disconnect()
        _state.value = GeminiSessionState.Connecting
        isSetupComplete = false

        val url = "wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=$apiKey"
        val request = Request.Builder().url(url).build()

        webSocket = httpClient.newWebSocket(request, object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) {
                sendSetup(webSocket, settings, profile)
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                handleServerMessage(text)
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                _state.value = GeminiSessionState.Error(t.message ?: "Error de WebSocket")
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                if (_state.value !is GeminiSessionState.Idle) {
                    _state.value = GeminiSessionState.Idle
                }
            }
        })
    }

    fun disconnect() {
        webSocket?.close(1000, "User stopped session")
        webSocket = null
        isSetupComplete = false
        _state.value = GeminiSessionState.Idle
    }

    fun sendAudioChunk(pcm16kData: ByteArray) {
        sendMediaChunk("audio/pcm;rate=16000", pcm16kData)
    }

    fun sendVideoFrame(jpegData: ByteArray) {
        sendMediaChunk("image/jpeg", jpegData)
    }

    private fun sendSetup(ws: WebSocket, settings: BridgeSettings, profile: PromptProfile) {
        val prompt = settings.customSystemPrompt.trim().ifEmpty { profile.systemPrompt }
        val setup = JSONObject().apply {
            put("setup", JSONObject().apply {
                put("model", settings.modelName)
                put("generationConfig", JSONObject().apply {
                    put("responseModalities", JSONArray().put("AUDIO"))
                    put("speechConfig", JSONObject().apply {
                        put("voiceConfig", JSONObject().apply {
                            put("prebuiltVoiceConfig", JSONObject().apply {
                                put("voiceName", settings.voiceName)
                            })
                        })
                    })
                })
                put("systemInstruction", JSONObject().apply {
                    put("parts", JSONArray().put(JSONObject().put("text", prompt)))
                })
                put("inputAudioTranscription", JSONObject())
                put("outputAudioTranscription", JSONObject())
            })
        }
        ws.send(setup.toString())
    }

    private fun sendMediaChunk(mimeType: String, data: ByteArray) {
        if (!isSetupComplete) return
        val encoded = Base64.encodeToString(data, Base64.NO_WRAP)
        val payload = JSONObject().apply {
            put("realtimeInput", JSONObject().apply {
                put("mediaChunks", JSONArray().put(
                    JSONObject().apply {
                        put("mimeType", mimeType)
                        put("data", encoded)
                    }
                ))
            })
        }
        webSocket?.send(payload.toString())
    }

    private fun handleServerMessage(text: String) {
        val json = runCatching { JSONObject(text) }.getOrNull() ?: return

        if (json.has("setupComplete")) {
            isSetupComplete = true
            _state.value = GeminiSessionState.Active
            return
        }

        val serverContent = json.optJSONObject("serverContent") ?: return

        if (serverContent.optBoolean("interrupted", false)) {
            onInterrupted?.invoke()
        }

        serverContent.optJSONObject("inputTranscription")?.optString("text")?.takeIf { it.isNotEmpty() }?.let {
            _transcripts.value = _transcripts.value + TranscriptEntry(TranscriptEntry.Speaker.INPUT, it)
        }

        serverContent.optJSONObject("outputTranscription")?.optString("text")?.takeIf { it.isNotEmpty() }?.let {
            _transcripts.value = _transcripts.value + TranscriptEntry(TranscriptEntry.Speaker.GEMINI, it)
        }

        val parts = serverContent.optJSONObject("modelTurn")?.optJSONArray("parts") ?: return
        for (i in 0 until parts.length()) {
            val inlineData = parts.optJSONObject(i)?.optJSONObject("inlineData") ?: continue
            val b64 = inlineData.optString("data")
            if (b64.isNotEmpty()) {
                val bytes = Base64.decode(b64, Base64.DEFAULT)
                onAudioOutput?.invoke(bytes)
            }
        }
    }
}
