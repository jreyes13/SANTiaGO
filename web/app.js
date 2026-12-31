const TRANSLATIONS = {
  es: {
    metaTitle: "SANTiaGO — Ray-Ban Meta Gen 2 × Gemini Live Bridge",
    metaDescription:
      "App puente nativa para iOS y Android que conecta las gafas Ray-Ban Meta Gen 2 con Google Gemini Live API, incluyendo traducción simultánea multi-idioma en tiempo real.",
    "nav.why": "Por qué",
    "nav.modes": "Modos",
    "nav.interpreter": "Intérprete",
    "nav.architecture": "Arquitectura",
    "nav.parity": "iOS & Android",
    "hero.title": "Tu puente nativo entre <span>Ray-Ban Meta</span> y <span>Google Gemini</span>",
    "hero.lead":
      'Meta no permite sustituir <em>"Hey Meta"</em> de forma nativa. <strong>SANTiaGO</strong> es un monorepo con dos apps nativas gemelas (<strong>SwiftUI</strong> en iOS y <strong>Jetpack Compose</strong> en Android) que conectan la cámara y el audio de tus gafas directamente a <strong>Gemini Live</strong> en tiempo real.',
    "hero.ctaModes": "Explorar los 4 modos",
    "hero.ctaInterpreter": "Ver Intérprete Multi-idioma",
    "pillars.sant": "Como un santo o ángel de la guarda digital que está siempre contigo.",
    "pillars.ia": "Impulsado por Inteligencia Artificial multimodal (voz y visión).",
    "pillars.go": "Pensado para funcionar <strong>ya</strong>, sin fricción y en tiempo real.",
    "why.title": "¿Por qué hace falta una app bridge?",
    "why.card1Title": "Sin puente (Solo Bluetooth)",
    "why.card1Desc":
      "Las gafas funcionan como auriculares estándar: puedes hablar con Gemini en el móvil, pero <strong>pierdes la cámara POV</strong> de las gafas.",
    "why.card2Title": "Con Meta DAT SDK",
    "why.card2Desc":
      "Activando el <em>Developer Mode</em> en la app Meta AI, el toolkit oficial expone el stream de vídeo, captura de foto y audio hacia nuestra app.",
    "why.card3Title": "Dos apps 100% nativas",
    "why.card3Desc":
      "SwiftUI en iOS y Kotlin/Compose en Android garantizan control total sobre <code>AVAudioSession</code>, <code>ForegroundService</code> y baja latencia.",
    "modes.title": "4 Modos de Operación",
    "modes.sub": "Selecciona un modo para ver cómo gestiona cámara, audio y prompts en ambas plataformas.",
    "modes.tabLive": "Live Multimodal",
    "modes.tabPhoto": "Foto + Pregunta",
    "modes.tabAudio": "Solo Audio",
    "modes.tabInterpreter": "Intérprete Multi-idioma",
    "interpreter.badge": "Caso Estrella • +70 idiomas vía Gemini Live",
    "interpreter.title": "Intérprete Simultáneo Multi-idioma (🇨🇿 Checo, 🇪🇸 Español, 🇬🇧 Inglés…)",
    "interpreter.desc":
      "Elige cualquier par de idiomas (<strong>Checo, Español, Inglés, Francés, Alemán, Italiano, Portugués, Polaco, Japonés</strong>) para conversaciones reales en tiempo real con tus gafas o AirPods:",
    "interpreter.card1Title": "1. Oído Privado (Unidireccional)",
    "interpreter.card1Desc":
      "El micrófono capta el idioma del interlocutor y Gemini Live te susurra la traducción simultánea a tu idioma directamente en las gafas o AirPods, con subtítulos en vivo en la pantalla del móvil.",
    "interpreter.card2Title": "2. Conversación Bidireccional",
    "interpreter.card2Desc":
      "Lo que escuchas se traduce a tu idioma en tus auriculares/gafas; lo que dices sale traducido al idioma de tu interlocutor por el altavoz del móvil.",
    "arch.title": "Arquitectura del Sistema",
    "arch.node1Sub": "Cámara POV • Micro • Altavoces",
    "arch.node2Sub": "MWDATCore / MWDATCamera (o Mock Device)",
    "arch.node3Title": "Bridge Nativo",
    "arch.node3Sub": "Audio PCM 16k/24k • JPEG 0.5–2 FPS • Barge-in",
    "parity.title": "Paridad iOS & Android",
    "parity.colModule": "Módulo",
    "parity.rowUi": "Interfaz",
    "parity.rowGlasses": "Gafas",
    "parity.rowWs": "WebSocket Live",
    "parity.rowAudio": "Audio",
    "parity.rowSecurity": "Seguridad API Key",
    "footer.text": "SANTiaGO • Proyecto personal en <code>jreyes13.net/santiago/</code>",
    modes: {
      live: {
        title: "Live Multimodal (Voz + Cámara continua)",
        desc: "Streaming bidireccional de audio PCM (16 kHz entrada / 24 kHz salida) combinado con frames JPEG de las gafas entre 0.5 y 2 FPS.",
        bullets: [
          "Soporta barge-in: puedes interrumpir a Gemini hablando en cualquier momento.",
          "Ideal para asistencia visual continua mientras caminas o trabajas.",
          "Incluye transcripción en vivo en la pantalla del móvil."
        ]
      },
      photo: {
        title: "Foto + Pregunta (Alta Resolución)",
        desc: "Mantiene la cámara en reposo para ahorrar batería y captura una imagen de alta resolución solo cuando la necesitas.",
        bullets: [
          "Perfecto para leer menús, carteles en checo o documentos con letra pequeña.",
          "Consume mucha menos batería que el streaming continuo de vídeo.",
          "Usa el perfil Lector / Guía Visual por defecto."
        ]
      },
      audio: {
        title: "Solo Audio",
        desc: "Sesión pura de voz con Gemini Live sin inicializar el stream de cámara de las gafas.",
        bullets: [
          "Máxima autonomía para conversaciones largas.",
          "Latencia mínima por WebSocket directo."
        ]
      },
      interpreter: {
        title: "Intérprete en Tiempo Real (Multi-idioma)",
        desc: "Modo especializado con prompts estrictos de traducción simultánea entre cualquier par de idiomas (Checo, Español, Inglés, Francés, Alemán, Italiano, Portugués, Polaco, Japonés…).",
        bullets: [
          "Oído Privado: escucha a tu interlocutor y te traduce a tu idioma directamente en gafas o AirPods.",
          "Bidireccional: tu idioma → idioma del interlocutor por altavoz del móvil y viceversa en tus auriculares.",
          "Subtítulos en tiempo real para apoyar la conversación."
        ]
      }
    }
  },
  en: {
    metaTitle: "SANTiaGO — Ray-Ban Meta Gen 2 × Gemini Live Bridge",
    metaDescription:
      "Native bridge app for iOS and Android connecting Ray-Ban Meta Gen 2 glasses with the Google Gemini Live API, including real-time simultaneous multi-language translation.",
    "nav.why": "Why",
    "nav.modes": "Modes",
    "nav.interpreter": "Interpreter",
    "nav.architecture": "Architecture",
    "nav.parity": "iOS & Android",
    "hero.title": "Your native bridge between <span>Ray-Ban Meta</span> and <span>Google Gemini</span>",
    "hero.lead":
      'Meta doesn\'t allow replacing <em>"Hey Meta"</em> natively. <strong>SANTiaGO</strong> is a monorepo with two twin native apps (<strong>SwiftUI</strong> on iOS and <strong>Jetpack Compose</strong> on Android) that connect your glasses\' camera and audio directly to <strong>Gemini Live</strong> in real time.',
    "hero.ctaModes": "Explore the 4 modes",
    "hero.ctaInterpreter": "See Multi-language Interpreter",
    "pillars.sant": "Like a digital guardian saint or angel that is always with you.",
    "pillars.ia": "Powered by multimodal Artificial Intelligence (voice and vision).",
    "pillars.go": "Built to work <strong>now</strong>, frictionlessly and in real time.",
    "why.title": "Why do you need a bridge app?",
    "why.card1Title": "Without a bridge (Bluetooth only)",
    "why.card1Desc":
      "The glasses act as standard headphones: you can talk to Gemini on your phone, but you <strong>lose the glasses' POV camera</strong>.",
    "why.card2Title": "With Meta DAT SDK",
    "why.card2Desc":
      "By enabling <em>Developer Mode</em> in the Meta AI app, the official toolkit exposes the video stream, photo capture, and audio to our app.",
    "why.card3Title": "Two 100% native apps",
    "why.card3Desc":
      "SwiftUI on iOS and Kotlin/Compose on Android guarantee full control over <code>AVAudioSession</code>, <code>ForegroundService</code>, and low latency.",
    "modes.title": "4 Operation Modes",
    "modes.sub": "Select a mode to see how it manages camera, audio, and prompts across both platforms.",
    "modes.tabLive": "Live Multimodal",
    "modes.tabPhoto": "Photo + Question",
    "modes.tabAudio": "Audio Only",
    "modes.tabInterpreter": "Multi-language Interpreter",
    "interpreter.badge": "Flagship Use Case • 70+ languages via Gemini Live",
    "interpreter.title": "Simultaneous Multi-language Interpreter (🇨🇿 Czech, 🇪🇸 Spanish, 🇬🇧 English…)",
    "interpreter.desc":
      "Pick any language pair (<strong>Czech, Spanish, English, French, German, Italian, Portuguese, Polish, Japanese</strong>) for real-time conversations with your glasses or AirPods:",
    "interpreter.card1Title": "1. Private Ear (One-way)",
    "interpreter.card1Desc":
      "The microphone picks up the other person's language and Gemini Live whispers the simultaneous translation into your language directly in your glasses or AirPods, with live subtitles on your phone screen.",
    "interpreter.card2Title": "2. Two-way Conversation",
    "interpreter.card2Desc":
      "What you hear is translated into your language in your earbuds/glasses; what you say is translated into the other person's language through your phone speaker.",
    "arch.title": "System Architecture",
    "arch.node1Sub": "POV Camera • Mic • Speakers",
    "arch.node2Sub": "MWDATCore / MWDATCamera (or Mock Device)",
    "arch.node3Title": "Native Bridge",
    "arch.node3Sub": "PCM Audio 16k/24k • JPEG 0.5–2 FPS • Barge-in",
    "parity.title": "iOS & Android Parity",
    "parity.colModule": "Module",
    "parity.rowUi": "UI",
    "parity.rowGlasses": "Glasses",
    "parity.rowWs": "Live WebSocket",
    "parity.rowAudio": "Audio",
    "parity.rowSecurity": "API Key Security",
    "footer.text": "SANTiaGO • Personal project at <code>jreyes13.net/santiago/</code>",
    modes: {
      live: {
        title: "Live Multimodal (Voice + Continuous Camera)",
        desc: "Bidirectional PCM audio streaming (16 kHz input / 24 kHz output) combined with JPEG frames from the glasses at 0.5 to 2 FPS.",
        bullets: [
          "Supports barge-in: you can interrupt Gemini by speaking at any time.",
          "Ideal for continuous visual assistance while walking or working.",
          "Includes live transcription on your phone screen."
        ]
      },
      photo: {
        title: "Photo + Question (High Resolution)",
        desc: "Keeps the camera idle to save battery and captures a high-resolution image only when you need it.",
        bullets: [
          "Perfect for reading menus, Czech signs, or fine-print documents.",
          "Uses much less battery than continuous video streaming.",
          "Uses the Reader / Visual Guide profile by default."
        ]
      },
      audio: {
        title: "Audio Only",
        desc: "Pure voice session with Gemini Live without initializing the glasses' camera stream.",
        bullets: [
          "Maximum battery life for long conversations.",
          "Minimal latency over a direct WebSocket."
        ]
      },
      interpreter: {
        title: "Real-time Interpreter (Multi-language)",
        desc: "Specialized mode with strict simultaneous translation prompts between any language pair (Czech, Spanish, English, French, German, Italian, Portuguese, Polish, Japanese…).",
        bullets: [
          "Private Ear: listens to the other person and translates into your language directly in your glasses or AirPods.",
          "Two-way: your language → other person's language on the phone speaker, and vice versa in your earbuds.",
          "Real-time subtitles to support the conversation."
        ]
      }
    }
  }
};

const STORAGE_KEY = "santiago-lang";
const panel = document.getElementById("mode-detail");
const tabs = document.querySelectorAll(".tab");
const langButtons = document.querySelectorAll(".lang-btn");

let currentMode = "live";
let currentLang = resolveInitialLang();

function resolveInitialLang() {
  try {
    const saved = localStorage.getItem(STORAGE_KEY);
    if (saved === "es" || saved === "en") return saved;
  } catch (_) {}
  const browserLang = (navigator.language || "es").toLowerCase();
  return browserLang.startsWith("en") ? "en" : "es";
}

function renderMode(key) {
  currentMode = key;
  const dict = TRANSLATIONS[currentLang];
  const m = dict.modes[key];
  if (!m || !panel) return;
  panel.innerHTML = `
    <h3>${m.title}</h3>
    <p>${m.desc}</p>
    <ul>${m.bullets.map(b => `<li>${b}</li>`).join("")}</ul>
  `;
}

function applyLanguage(lang) {
  currentLang = lang === "en" ? "en" : "es";
  const dict = TRANSLATIONS[currentLang];

  document.documentElement.lang = currentLang;
  document.title = dict.metaTitle;
  const metaDesc = document.querySelector('meta[name="description"]');
  if (metaDesc) metaDesc.setAttribute("content", dict.metaDescription);

  document.querySelectorAll("[data-i18n]").forEach(el => {
    const key = el.getAttribute("data-i18n");
    if (dict[key] !== undefined) el.textContent = dict[key];
  });

  document.querySelectorAll("[data-i18n-html]").forEach(el => {
    const key = el.getAttribute("data-i18n-html");
    if (dict[key] !== undefined) el.innerHTML = dict[key];
  });

  langButtons.forEach(btn => {
    btn.classList.toggle("active", btn.dataset.lang === currentLang);
  });

  renderMode(currentMode);

  try {
    localStorage.setItem(STORAGE_KEY, currentLang);
  } catch (_) {}
}

tabs.forEach(tab => {
  tab.addEventListener("click", () => {
    tabs.forEach(t => t.classList.remove("active"));
    tab.classList.add("active");
    renderMode(tab.dataset.mode);
  });
});

langButtons.forEach(btn => {
  btn.addEventListener("click", () => {
    applyLanguage(btn.dataset.lang);
  });
});

applyLanguage(currentLang);
