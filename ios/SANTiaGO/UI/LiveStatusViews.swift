import SwiftUI

/// Estado de un sentido (ver, oír, hablar). Cada caso cambia color y símbolo.
enum SignalState: Equatable {
    case off, pending, on, failed

    var color: Color {
        switch self {
        case .off: return .white.opacity(0.35)
        case .pending: return BrandTheme.santGold
        case .on: return BrandTheme.signalOn
        case .failed: return BrandTheme.signalError
        }
    }
}

/// Círculo grande con icono. `level` (0...1) hace crecer un halo con el sonido real.
struct SignalOrb: View {
    let state: SignalState
    let icon: String
    let offIcon: String
    let label: String
    var level: Double = 0

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(state.color.opacity(0.25))
                    .scaleEffect(state == .on ? 1 + level * 0.35 : 1)
                    .animation(.easeOut(duration: 0.12), value: level)
                Circle()
                    .fill(state == .on ? state.color : BrandTheme.surfaceCard)
                Circle()
                    .strokeBorder(state.color, lineWidth: 2.5)
                Image(systemName: state == .off || state == .failed ? offIcon : icon)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(state == .on ? BrandTheme.surfaceDark : state.color)
                    .symbolEffect(.pulse, isActive: state == .pending)
            }
            .frame(width: 68, height: 68)
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(state == .off ? Color.white.opacity(0.6) : state.color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}

/// Fila ver / oír / hablar. Observa el medidor aquí para no redibujar toda la pantalla.
struct SignalRow: View {
    @ObservedObject var meter: AudioMeter
    let seeing: SignalState
    let gemini: GeminiSessionState
    let isEs: Bool
    var isPhotoMode = false

    private var hearing: SignalState {
        switch gemini {
        case .active: return meter.isCapturing ? .on : .failed
        case .connecting: return .pending
        case .idle: return .off
        case .error: return .failed
        }
    }

    private var speaking: SignalState {
        meter.isPlaying ? .on : .off
    }

    var body: some View {
        HStack(alignment: .top) {
            SignalOrb(state: seeing, icon: "eye.fill", offIcon: "eye.slash.fill", label: seeingLabel)
            SignalOrb(state: hearing, icon: "mic.fill", offIcon: "mic.slash.fill",
                      label: hearingLabel, level: meter.inputLevel)
            SignalOrb(state: speaking, icon: "speaker.wave.3.fill", offIcon: "speaker.fill",
                      label: speaking == .on ? (isEs ? "Hablando" : "Speaking") : (isEs ? "En silencio" : "Silent"),
                      level: speaking == .on ? 0.5 : 0)
        }
    }

    private var seeingLabel: String {
        switch seeing {
        case .on where isPhotoMode: return isEs ? "Cámara lista" : "Camera ready"
        case .on: return isEs ? "Te veo" : "Seeing"
        case .pending: return isEs ? "Abriendo…" : "Opening…"
        case .off: return isEs ? "Sin ver" : "Not seeing"
        case .failed: return isEs ? "Sin imagen" : "No image"
        }
    }

    private var hearingLabel: String {
        switch hearing {
        case .on:
            // Indica qué micrófono se usa: es fácil hablarle al equivocado.
            return meter.usesBluetoothMic
                ? (isEs ? "Oigo · gafas" : "Hearing · glasses")
                : (isEs ? "Oigo · iPhone" : "Hearing · iPhone")
        case .pending: return isEs ? "Conectando…" : "Connecting…"
        case .off: return isEs ? "Sin oír" : "Not hearing"
        case .failed: return isEs ? "No oigo" : "Can't hear"
        }
    }
}

/// Visor: lo que ven las gafas, con subtítulos encima.
struct StageView: View {
    let frame: UIImage?
    let seeing: SignalState
    let glasses: GlassesConnectionState
    let captions: [TranscriptEntry]
    let problem: String?
    let isEs: Bool
    let onGlassesTap: () -> Void
    let onCaptionsTap: () -> Void
    /// Foto enviada a Gemini; mientras se muestra, tapa el visor en directo.
    var photo: UIImage?
    var onPhotoClose: () -> Void = {}

    var body: some View {
        Color.black.opacity(0.35)
            .overlay {
                if let photo {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .accessibilityLabel(isEs ? "Foto enviada" : "Photo sent")
                } else if let frame {
                    Image(uiImage: frame)
                        .resizable()
                        .scaledToFill()
                        .opacity(seeing == .on ? 1 : 0.4)
                        .accessibilityLabel(isEs ? "Imagen de las gafas" : "Glasses view")
                } else {
                    placeholder
                }
            }
            .overlay(alignment: .topLeading) { glassesChip.padding(12) }
            .overlay(alignment: .topTrailing) {
                if photo != nil {
                    Button(action: onPhotoClose) {
                        Image(systemName: "xmark")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(.black.opacity(0.55), in: Circle())
                    }
                    .padding(10)
                    .accessibilityLabel(isEs ? "Volver a la cámara" : "Back to camera")
                }
            }
            .overlay(alignment: .bottom) { captionsOverlay }
            .clipShape(RoundedRectangle(cornerRadius: 28))
            // La imagen se recorta a la vista, pero sin esto seguiría recibiendo toques fuera del visor.
            .contentShape(RoundedRectangle(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28)
                    .strokeBorder(seeing.color.opacity(seeing == .off ? 0.4 : 1), lineWidth: seeing == .on ? 4 : 2)
            }
            .animation(.easeInOut(duration: 0.25), value: seeing)
    }

    private var isConnected: Bool {
        if case .connected = glasses { return true }
        return false
    }

    private var placeholder: some View {
        Button(action: onGlassesTap) {
            VStack(spacing: 14) {
                Image(systemName: "eyeglasses")
                    .font(.system(size: 76, weight: .light))
                    .symbolEffect(.pulse, isActive: glasses == .connecting)
                if !isConnected && glasses != .connecting {
                    Text(isEs ? "Conectar" : "Connect")
                        .font(.headline)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(BrandTheme.santGold, in: Capsule())
                        .foregroundStyle(BrandTheme.surfaceDark)
                }
            }
            .foregroundStyle(glassesColor)
        }
        .buttonStyle(.plain)
        .disabled(isConnected || glasses == .connecting)
    }

    private var glassesColor: Color {
        switch glasses {
        case .disconnected: return .white.opacity(0.6)
        case .connecting: return BrandTheme.santGold
        case .connected: return BrandTheme.signalOn
        case .error: return BrandTheme.signalError
        }
    }

    private var glassesChip: some View {
        Menu {
            Button(isConnected ? (isEs ? "Desconectar gafas" : "Disconnect glasses")
                               : (isEs ? "Conectar gafas" : "Connect glasses"), action: onGlassesTap)
        } label: {
            HStack(spacing: 6) {
                Circle().fill(glassesColor).frame(width: 9, height: 9)
                Image(systemName: "eyeglasses")
                if case .connected(_, let battery?) = glasses {
                    Text("\(battery)%").font(.caption.weight(.semibold)).monospacedDigit()
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.black.opacity(0.55), in: Capsule())
        }
        .disabled(glasses == .connecting)
        .accessibilityLabel(isConnected ? (isEs ? "Gafas conectadas" : "Glasses connected")
                                        : (isEs ? "Gafas desconectadas" : "Glasses disconnected"))
    }

    @ViewBuilder
    private var captionsOverlay: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(BrandTheme.signalError)
                    .lineLimit(4)
            }
            if !captions.isEmpty {
                Button(action: onCaptionsTap) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(captions) { CaptionLine(entry: $0).lineLimit(3).truncationMode(.head) }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint(isEs ? "Abre la conversación" : "Opens the conversation")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(problem == nil && captions.isEmpty ? 0 : 16)
        .background(.black.opacity(problem == nil && captions.isEmpty ? 0 : 0.65))
    }
}

struct CaptionLine: View {
    let entry: TranscriptEntry

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: entry.speaker == .input ? "mic.fill" : "sparkles")
                .font(.caption)
                .foregroundStyle(entry.speaker == .input ? BrandTheme.iaSlateBlue : BrandTheme.santGold)
            Text(entry.text)
                .font(.callout)
                .foregroundStyle(entry.speaker == .input ? .white.opacity(0.75) : .white)
        }
    }
}

/// Selector de modo con iconos.
struct ModeBar: View {
    @Binding var mode: BridgeMode
    let lang: AppLanguage

    var body: some View {
        HStack(spacing: 6) {
            ForEach(BridgeMode.allCases) { item in
                let selected = item == mode
                Button { mode = item } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.icon).font(.system(size: 19, weight: .semibold))
                        Text(item.shortTitle(in: lang)).font(.caption2.weight(.medium)).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(selected ? BrandTheme.surfaceDark : .white.opacity(0.7))
                    .background(selected ? BrandTheme.santGold : .clear, in: RoundedRectangle(cornerRadius: 14))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title(in: lang))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(BrandTheme.surfaceCard, in: RoundedRectangle(cornerRadius: 18))
    }
}

extension BridgeMode {
    var icon: String {
        switch self {
        case .liveMultimodal: return "eye.fill"
        case .photoQA: return "camera.fill"
        case .audioOnly: return "waveform"
        case .interpreter: return "character.bubble.fill"
        }
    }

    func shortTitle(in lang: AppLanguage) -> String {
        switch self {
        case .liveMultimodal: return lang == .spanish ? "Vivo" : "Live"
        case .photoQA: return lang == .spanish ? "Foto" : "Photo"
        case .audioOnly: return lang == .spanish ? "Voz" : "Voice"
        case .interpreter: return lang == .spanish ? "Traducir" : "Translate"
        }
    }
}

/// Disparador del modo Foto.
struct ShutterButton: View {
    let isEnabled: Bool
    let isCapturing: Bool
    let isEs: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().strokeBorder(.white, lineWidth: 4)
                Circle().fill(.white).padding(8)
                if isCapturing {
                    ProgressView().tint(BrandTheme.surfaceDark)
                } else {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundStyle(BrandTheme.surfaceDark)
                }
            }
            .frame(width: 80, height: 80)
            .opacity(isEnabled || isCapturing ? 1 : 0.35)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isCapturing)
        .accessibilityLabel(isEs ? "Hacer foto" : "Take photo")
    }
}

/// Botón principal: iniciar, cargando o detener.
struct MainButton: View {
    let isRunning: Bool
    let isBusy: Bool
    let isEs: Bool
    var size: CGFloat = 80
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(isRunning ? BrandTheme.signalError : BrandTheme.iaSlateBlue)
                if isBusy {
                    ProgressView().tint(.white).controlSize(.large)
                } else {
                    Image(systemName: isRunning ? "stop.fill" : "play.fill")
                        .font(.system(size: size * 0.375, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .accessibilityLabel(isRunning ? (isEs ? "Detener" : "Stop") : (isEs ? "Iniciar" : "Start"))
    }
}
