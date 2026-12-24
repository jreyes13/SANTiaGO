const MODES = {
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
    title: "Intérprete en Tiempo Real (Checo ↔ Español)",
    desc: "Modo especializado con prompts estrictos de traducción simultánea sin comentarios ni relleno.",
    bullets: [
      "Oído Privado: escucha checo y te traduce al español directamente en tus gafas.",
      "Bidireccional: español → checo por altavoz del móvil y checo → español en tus gafas.",
      "Subtítulos en tiempo real para apoyar la conversación."
    ]
  }
};

const panel = document.getElementById("mode-detail");
const tabs = document.querySelectorAll(".tab");

function renderMode(key) {
  const m = MODES[key];
  if (!m || !panel) return;
  panel.innerHTML = `
    <h3>${m.title}</h3>
    <p>${m.desc}</p>
    <ul>${m.bullets.map(b => `<li>${b}</li>`).join("")}</ul>
  `;
}

tabs.forEach(tab => {
  tab.addEventListener("click", () => {
    tabs.forEach(t => t.classList.remove("active"));
    tab.classList.add("active");
    renderMode(tab.dataset.mode);
  });
});

renderMode("live");
