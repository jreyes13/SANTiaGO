// El español vive en index.html; aquí solo está la traducción al inglés.
const EN = {
  metaTitle: "SANTiaGO: your Ray-Ban Meta, with Gemini",
  metaDescription: "SANTiaGO connects Ray-Ban Meta glasses to Gemini: ask about what you see, take a photo and have it explained, and hear translations in your ear.",
  "nav.what": "What it does",
  "nav.how": "How it works",
  "nav.privacy": "Privacy",
  "hero.title": "Ask your glasses what you're looking at",
  "hero.lead": "SANTiaGO connects Ray-Ban Meta glasses to Gemini. It sees through the glasses' camera, listens to you and answers in your ear.",
  "hero.cta": "See what it does",
  "hero.status": "An iPhone app, currently in testing. Not available to download yet.",
  "live.title": "Talk about what's in front of you",
  "live.desc": "In Live mode, Gemini receives what your glasses see while you talk. Ask the way you'd ask someone walking next to you, and interrupt whenever you like.",
  "live.ask": "“What building is that?”",
  "photo.title": "Take a photo and ask",
  "photo.desc": "A menu in Czech, a sign, a page of small print. Gemini receives only the photos you take, tells you what matters and answers whatever you want to know next.",
  "photo.ask": "“What can I order without meat?”",
  "tr.title": "Hear the translation in your ear",
  "tr.desc": "The other person speaks their language and you hear yours in the glasses, with subtitles on the iPhone. There is also a mode that translates both ways.",
  "tr.langs": "Czech, Spanish, English, French, German, Italian, Portuguese, Polish and Japanese.",
  "voice.title": "And when you don't need the camera, just voice",
  "voice.desc": "Voice mode leaves the camera off and lets you talk with Gemini through the glasses. In every mode, three indicators show at a glance whether it sees you, hears you and is speaking.",
  "how.title": "From your glasses to Gemini, through your iPhone",
  "how.s1t": "The glasses see and hear",
  "how.s1d": "The camera and microphone pick up what's in front of you.",
  "how.s2t": "The iPhone is the bridge",
  "how.s2d": "SANTiaGO sends it to Gemini only while a session is running.",
  "how.s3t": "Gemini answers",
  "how.s3d": "You hear the answer in the glasses and read it on the screen.",
  "need.title": "What you need",
  "need.1": "Compatible Ray-Ban Meta glasses",
  "need.2": "An iPhone with iOS 17.2 or later",
  "need.3": "The Meta AI app with developer mode turned on",
  "need.4": "Your own Gemini key from Google AI Studio; Google may charge you for its use",
  "need.android": "The Android version is in development.",
  "priv.title": "Your conversation goes straight to Google, not through us",
  "priv.1": "Audio and images go from your iPhone to Gemini. SANTiaGO has no server in between.",
  "priv.2": "Your Gemini key is stored encrypted in the iPhone's keychain.",
  "priv.3": "No ads, analytics or tracking.",
  "priv.note": "Ask permission before recording or translating other people. AI can make mistakes.",
  "priv.link": "Privacy policy",
  "foot.motto": "SANT, like a guardian angel. ia, Spanish for AI. GO, to take it with you.",
  "foot.shots": "Screenshots are from the real app, with drawn scenes and sample conversations.",
  "foot.legal": "A personal, independent project, not affiliated with Meta, Ray-Ban or Google. Trademarks belong to their owners.",
  "foot.privacy": "Privacy",
  "foot.terms": "Terms",
  "foot.contact": "Contact",
  "alt.live": "Live mode: the app shows a stone bridge and Gemini's answer",
  "alt.photo": "Photo mode: a menu in Czech explained in English",
  "alt.tr": "Translate mode: a sentence in Czech and its English translation"
};

const STORAGE_KEY = "santiago-lang";
const texts = document.querySelectorAll("[data-i18n]");
const alts = document.querySelectorAll("[data-i18n-alt]");
const meta = document.querySelector('meta[name="description"]');
const ES = { metaTitle: document.title, metaDescription: meta.content };
texts.forEach(el => { ES[el.dataset.i18n] = el.textContent; });
alts.forEach(el => { ES[el.dataset.i18nAlt] = el.alt; });

function initialLang() {
  try {
    const saved = localStorage.getItem(STORAGE_KEY);
    if (saved === "es" || saved === "en") return saved;
  } catch (_) {}
  return (navigator.language || "es").toLowerCase().startsWith("es") ? "es" : "en";
}

function applyLanguage(lang) {
  const dict = lang === "en" ? EN : ES;
  document.documentElement.lang = lang;
  document.title = dict.metaTitle;
  meta.content = dict.metaDescription;
  texts.forEach(el => { el.textContent = dict[el.dataset.i18n]; });
  alts.forEach(el => { el.alt = dict[el.dataset.i18nAlt]; });
  document.querySelectorAll("[data-shot]").forEach(el => {
    el.src = `./img/${el.dataset.shot}-${lang}.webp`;
  });
  document.querySelectorAll(".lang-btn").forEach(btn => {
    btn.setAttribute("aria-pressed", String(btn.dataset.lang === lang));
  });
}

document.querySelectorAll(".lang-btn").forEach(btn => {
  btn.addEventListener("click", () => {
    applyLanguage(btn.dataset.lang);
    try { localStorage.setItem(STORAGE_KEY, btn.dataset.lang); } catch (_) {}
  });
});

applyLanguage(initialLang());
