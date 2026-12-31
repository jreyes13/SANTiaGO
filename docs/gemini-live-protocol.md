# Especificación del Protocolo Gemini Live y Perfiles

Este documento define el contrato exacto que deben implementar **ambas apps** (`ios/` y `android/`) para comunicarse con **Gemini Live API** (`BidiGenerateContent`).

---

## 1. Conexión WebSocket

* **Endpoint:**
  ```text
  wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key={API_KEY}
  ```
* **Modelo por defecto:** `models/gemini-live-1` *(configurable en Ajustes por si el usuario quiere probar modelos experimentales)*.

---

## 2. Handshake Inicial (`setup`)

Nada más abrir el WebSocket, el cliente envía **un único mensaje JSON** `setup` y espera `setupComplete` antes de empezar a enviar audio o vídeo.

```json
{
  "setup": {
    "model": "models/gemini-live-1",
    "generationConfig": {
      "responseModalities": ["AUDIO"],
      "speechConfig": {
        "voiceConfig": {
          "prebuiltVoiceConfig": {
            "voiceName": "Aoede"
          }
        }
      }
    },
    "systemInstruction": {
      "parts": [
        {
          "text": "<SYSTEM_PROMPT_DEL_PERFIL_ACTIVO>"
        }
      ]
    },
    "inputAudioTranscription": {},
    "outputAudioTranscription": {},
    "contextWindowCompression": { "slidingWindow": {} }
  }
}
```

> **Nota:** Activar `inputAudioTranscription` y `outputAudioTranscription` permite mostrar en la pantalla del móvil los subtítulos en tiempo real tanto de lo que oye Gemini (p. ej. en checo) como de lo que responde (en español).

---

## 3. Formato de Audio y Vídeo

### 3.1. Audio de Entrada (Cliente → Gemini)
* **Formato:** PCM lineal sin comprimir, 16-bit *little-endian*, mono (`audio/pcm;rate=16000`).
* **Tamaño de chunk recomendado:** ~100 ms (3.200 bytes por mensaje) para mantener latencia baja.
* **Payload:**
  ```json
  {
    "realtimeInput": {
      "audio": {
        "mimeType": "audio/pcm;rate=16000",
        "data": "<BASE64_PCM_16KHZ>"
      }
    }
  }
  ```

### 3.2. Vídeo / Imágenes (Cliente → Gemini)
* **Formato:** JPEG comprimido (`image/jpeg`), recomendado `640x480` o `768x768` en modo Live (calidad ~70%) y resolución completa en modo Foto + Pregunta.
* **Frecuencia en Live:** Configurable (`0.5 FPS`, `1 FPS`, `2 FPS`). Por defecto **1 FPS** para equilibrar contexto visual, latencia y consumo.
* **Payload:**
  ```json
  {
    "realtimeInput": {
      "video": {
        "mimeType": "image/jpeg",
        "data": "<BASE64_JPEG>"
      }
    }
  }
  ```

#### Foto + Pregunta
En este modo el vídeo no se envía: cada foto (JPEG, lado mayor de 1536 px) va con su petición en un único turno, para garantizar el orden.
```json
{
  "clientContent": {
    "turns": [{
      "role": "user",
      "parts": [
        { "inlineData": { "mimeType": "image/jpeg", "data": "<BASE64_JPEG>" } },
        { "text": "<PETICIÓN>" }
      ]
    }],
    "turnComplete": true
  }
}
```

### 3.3. Audio y Texto de Salida (Gemini → Cliente)
* **Formato de audio recibido:** PCM 16-bit *little-endian*, mono, **24 kHz** (`audio/pcm;rate=24000`).
* **Eventos clave a manejar en `serverContent`:**
  * `modelTurn.parts[].inlineData`: Bytes base64 de audio PCM 24 kHz → encolar en el reproductor.
  * `inputTranscription.text`: Texto reconocido de la entrada (mostrar en UI).
  * `outputTranscription.text`: Texto de la respuesta/traducción (mostrar en UI).
  * `interrupted: true`: El usuario interrumpió → **detener y vaciar inmediatamente el buffer de audio**.
  * `turnComplete: true`: Fin del turno de respuesta actual.

---

## 4. Perfiles de System Prompt

Las apps incluirán estos perfiles preconfigurados (y editables por el usuario):

### Perfil 1: Asistente General (`assistant`)
> "Eres SANTiaGO, un asistente personal conciso y útil conectado a unas gafas inteligentes. Ves lo que el usuario ve cuando envía imágenes y escuchas su voz. Responde siempre en español de forma natural, breve y directa (máximo 2-3 frases salvo que te pidan detalle), porque tus respuestas se escuchan por audio."

### Perfil 2: Intérprete Checo → Español — Oído Privado (`czech_listen`)
> "Eres un intérprete simultáneo profesional de checo a español. Escucha atentamente el audio. Todo lo que escuches en checo, tradúcelo inmediatamente al español de forma natural, fiel y concisa. No añadas comentarios, explicaciones ni saludos; solo di la traducción al español. Si escuchas español o silencio/ruido sin habla clara en checo, no respondas nada."

### Perfil 3: Intérprete Bidireccional Checo ↔ Español (`czech_bidirectional`)
> "Eres un intérprete simultáneo bidireccional entre checo y español.
> - Cuando escuches CHECO, tradúcelo inmediatamente al ESPAÑOL natural.
> - Cuando escuches ESPAÑOL, tradúcelo inmediatamente al CHECO natural.
> Regla estricta: devuelve únicamente la traducción directa, sin prefijos ('Dice que...'), sin explicaciones y manteniendo el tono del hablante."

### Perfil 4: Lector y Guía Visual (`visual_reader`)
> "Eres un asistente visual de alta precisión. Describe brevemente lo relevante de la imagen que ves desde las gafas o lee en voz alta el texto/cartel/menú que el usuario te indique, traduciéndolo al español si está en otro idioma (como checo o inglés)."
