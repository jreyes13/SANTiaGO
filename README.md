# SANTiaGO

App puente (*bridge*) nativa para **iOS** y **Android** que conecta las gafas **Ray-Ban Meta (Gen 3)** con **Google Gemini Live API**, incluyendo conversación multimodal en tiempo real (audio + cámara POV) y **modo intérprete en tiempo real Checo ↔ Español**.

### ¿Por qué **SANTiaGO**?
* **SANT:** Como un santo o compañero fiel que está siempre contigo.
* **ia:** Porque utiliza la Inteligencia Artificial multimodal (voz y visión).
* **GO:** Porque está pensado para funcionar **ya**, sin fricción y en tiempo real.

---

## Estructura del Monorepo

```text
SANTiaGO/
├── docs/
│   ├── architecture.md          # Arquitectura compartida, audio routing y máquina de estados
│   └── gemini-live-protocol.md  # Contrato WebSocket BidiGenerateContent y prompts
├── ios/                         # App nativa Swift / SwiftUI + Meta DAT iOS SDK
├── android/                     # App nativa Kotlin / Jetpack Compose + Meta DAT Android SDK
└── web/                         # Web estática informativa para jreyes13.net/santiago/
```

---

## Despliegue Web (`jreyes13.net/santiago/`)

La carpeta `web/` contiene una web estática sin dependencias externas (`index.html`, `styles.css`, `app.js`) con rutas relativas (`./`), lista para servirse directamente bajo el subdirectorio `/santiago/` en tu servidor web, Cloudflare Pages o GitHub Pages.

---

## Requisitos Previos

1. **Google AI Studio API Key:** Necesaria para conectar con `BidiGenerateContent` (Gemini Live API).
2. **Meta Wearables Developer Center:**
   - Acceso al **Meta Wearables Device Access Toolkit (DAT)**.
   - En las gafas: activar **Developer Mode** dentro de la app oficial **Meta AI**.
3. **Entorno de desarrollo:**
   - **iOS:** Xcode (probado con Xcode 27.3+) + Swift Package Manager (`https://github.com/meta/meta-wearables-dat-ios`).
   - **Android:** Android Studio + JDK 17/19 + GitHub Personal Access Token (`read:packages`) para descargar `meta-wearables-dat-android` desde GitHub Packages.

---

## Hoja de Ruta

- [x] **Fase 0 — Especificación y Arquitectura:** Diseño compartido de modos, protocolo Gemini Live y enrutamiento de audio.
- [ ] **Fase 1 — Base iOS (`ios/`) y Android (`android/`):** Estructura de proyectos, almacenamiento seguro de API Key, pantalla de ajustes y cliente WebSocket `GeminiLiveClient`.
- [ ] **Fase 2 — Modo Mock & Audio Móvil:** Probar Gemini Live + Intérprete Checo ↔ Español usando el micro/cámara del móvil y el Mock Device del SDK de Meta.
- [ ] **Fase 3 — Integración Hardware Ray-Ban Meta Gen 3:** Conexión con `MWDATCore` / `MWDATCamera`, stream de frames y enrutamiento Bluetooth HFP/A2DP.
- [ ] **Fase 4 — Pulido en Campo:** Ajuste de latencia, VAD/*barge-in*, ahorro de batería y pruebas reales de conversación en checo.
