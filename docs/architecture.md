# SANTiaGO — Arquitectura del Sistema

**SANTiaGO** es un monorepo con dos aplicaciones nativas gemelas (**iOS** en SwiftUI y **Android** en Kotlin/Jetpack Compose) que actúan como puente (*bridge*) entre las gafas **Ray-Ban Meta (Gen 2)** y **Google Gemini Live API**.

---

## 1. Visión General

Las gafas Ray-Ban Meta no permiten reemplazar el asistente nativo (*"Hey Meta"*). Para usar Gemini con el audio y la cámara POV de las gafas, las apps de SANTiaGO se conectan a las gafas mediante el **Meta Wearables Device Access Toolkit (DAT)** (con *Developer Mode* activado en la app oficial Meta AI) y mantienen una sesión bidireccional en tiempo real con **Gemini Live API** por WebSocket.

```text
┌─────────────────────────┐
│   Ray-Ban Meta Gen 2    │
│  (Cámara, Micro, Audio) │
└────────────┬────────────┘
             │ Bluetooth (HFP/A2DP + Meta DAT)
             ▼
┌─────────────────────────────────────────────────────────┐
│               App Nativa SANTiaGO (iOS / Android)        │
│                                                         │
│  ┌─────────────────┐   ┌─────────────────────────────┐  │
│  │  WearablesManager│   │      AudioRoutingEngine     │  │
│  │  (Meta DAT SDK   │   │  - Mic: Gafas HFP / Móvil   │  │
│  │   o Mock Device) │   │  - Out: Gafas / Altavoz     │  │
│  └────────┬────────┘   └──────────────┬──────────────┘  │
│           │ JPEG Frames               │ PCM 16kHz / 24kHz│
│           └───────────┬───────────────┘                 │
│                       ▼                                 │
│           ┌───────────────────────┐                     │
│           │   GeminiLiveClient    │                     │
│           │  (WebSocket Bidi)     │                     │
│           └───────────┬───────────┘                     │
└───────────────────────┼─────────────────────────────────┘
                        │ WSS (Audio + Video + Control)
                        ▼
           ┌─────────────────────────┐
           │    Gemini Live API      │
           │  (BidiGenerateContent)  │
           └─────────────────────────┘
```

---

## 2. Paridad entre iOS y Android

Ambas apps comparten exactamente los mismos módulos lógicos, estados y opciones de configuración:

| Capa | iOS (`ios/`) | Android (`android/`) | Responsabilidad |
| :--- | :--- | :--- | :--- |
| **UI** | SwiftUI | Jetpack Compose (Material 3) | Pantalla principal de sesión, transcripción en vivo, selector de modo y ajustes. |
| **Gafas** | `MWDATCore`, `MWDATCamera` (SPM) | `mwdat-core`, `mwdat-camera` (Maven) | Emparejamiento, permisos, estado de batería/conexión, stream de vídeo y captura de foto. |
| **Audio** | `AVAudioEngine` + `AVAudioSession` | `AudioRecord` / `AudioTrack` + `AudioManager` | Captura PCM 16 kHz mono, reproducción PCM 24 kHz mono, cancelación de eco / *barge-in* y enrutamiento Bluetooth/Altavoz. |
| **Red / IA** | `URLSessionWebSocketTask` | OkHttp `WebSocket` | Conexión a `BidiGenerateContent`, envío de chunks de audio/vídeo y recepción de audio + transcripciones. |
| **Seguridad** | Keychain Services | `EncryptedSharedPreferences` / Android Keystore | Almacenamiento cifrado de la API Key de Google AI Studio. |
| **Background** | Audio Background Mode + CallKit/AVAudioSession | `ForegroundService` (`microphone` + `connectedDevice`) | Mantener la sesión activa con la pantalla del móvil bloqueada. |

---

## 3. Modos de Operación

Ambas plataformas implementan los **4 modos** definidos en la especificación:

1. **Live Multimodal (`live_multimodal`):**
   - Stream continuo de audio bidireccional + frames JPEG de la cámara de las gafas (configurable: `0.5 FPS`, `1 FPS`, `2 FPS`; resolución configurable).
   - Ideal para asistencia contextual en tiempo real (*"¿Qué estoy mirando?"*, lectura de entorno, soporte paso a paso).
2. **Foto + Pregunta (`photo_qa`):**
   - Cámara en reposo para ahorrar batería.
   - Al pulsar el botón de captura (en la app o gesto configurado), toma una foto de alta resolución con las gafas, la envía como frame único y abre turno de voz.
3. **Solo Audio (`audio_only`):**
   - Sin inicialización del stream de vídeo (`MWDATCamera` apagado).
   - Máxima autonomía de batería para conversaciones largas con Gemini Live.
4. **Intérprete en Tiempo Real (`interpreter`):**
   - Especializado inicialmente en **Checo (`cs-CZ`) ↔ Español (`es-ES`)** (extensible a otros pares de idiomas).
   - Dos variantes de enrutamiento de audio:
     - **Oído Privado (1 dirección):** El micrófono de las gafas escucha el checo del entorno y Gemini reproduce la traducción al español únicamente por los altavoces de las gafas.
     - **Conversación Bidireccional (2 direcciones):**
       - *Entrada:* Micrófono de gafas/móvil capta ambos idiomas.
       - *Salida inteligente:* La traducción al **español** sale por las **gafas** (para ti); la traducción al **checo** sale por el **altavoz del móvil** (para tu interlocutor). *(Ver sección 4).*

---

## 4. Retos Técnicos Clave y Soluciones

### 4.1. Enrutamiento de Audio en Modo Intérprete Bidireccional
En iOS y Android, Bluetooth HFP (*Hands-Free Profile*) permite usar micrófono + altavoz de las gafas simultáneamente, pero **no permite enviar un audio distinto al altavoz del móvil mientras mantienes el HFP activo** en todas las pilas Bluetooth sin conmutación explícita.
* **Estrategia:**
  * En **Oído Privado**: todo entra por el micro de las gafas (o micro del móvil si el interlocutor está lejos) y sale por las gafas. Sin conmutación.
  * En **Bidireccional**: usamos el micrófono del móvil (colocado entre ambos interlocutores o en mano) con reproducción por el **altavoz del móvil** para el checo y/o **Bluetooth A2DP/HFP** o conmutación rápida de ruta de salida según el idioma detectado/etiquetado en la respuesta. *(Se validará en pruebas reales con hardware iOS/Android).*

### 4.2. Interrupciones (*Barge-in*)
Gemini Live soporta interrupción nativa cuando el usuario empieza a hablar.
* **Regla del cliente:** Al recibir `serverContent.interrupted == true` (o al detectar voz local si está activo el VAD local), el cliente debe **vaciar inmediatamente el buffer de reproducción de audio** (`AudioTrack.flush()` / `AVAudioPlayerNode.stop()`) para que no siga sonando la frase anterior.

### 4.3. Desarrollo sin Gafas Físicas (Mock Device)
Mientras llegan las Ray-Ban Meta Gen 3, el SDK de Meta DAT incluye un **Mock Device Kit** que simula una conexión de gafas inyectando un vídeo/imagen de prueba y audio del simulador/micrófono del ordenador/móvil.
* Ambas apps incluirán un `WearablesProvider` abstraído tras una interfaz/protocolo para alternar entre `MetaDatProvider` (hardware real) y `MockWearablesProvider` (pruebas en simulador/emulador).

---

## 5. Máquina de Estados de la Sesión

```text
[Disconnected] ──(Connect Glasses / Mock)──▶ [GlassesReady]
      ▲                                            │
      │                                  (Start Gemini Session)
      │                                            ▼
[Error / Reconnecting] ◀──(Socket Drop)── [ConnectingGemini]
                                                   │
                                           (setupComplete)
                                                   ▼
                                            [LiveActive]
                                        (Listening / Speaking)
```
