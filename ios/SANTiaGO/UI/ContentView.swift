import SwiftUI

struct ContentView: View {
    @StateObject private var geminiClient = GeminiLiveClient()
    @State private var selectedMode: BridgeMode = .liveMultimodal
    @State private var selectedProfile: PromptProfile = .assistant
    @State private var settings = BridgeSettings.load()
    @State private var glassesState: GlassesConnectionState = .disconnected
    @State private var showSettings = false

    @State private var isStarting = false

    // @State: SwiftUI puede recrear la vista y la sesión con las gafas debe sobrevivir.
    @State private var mockProvider = MockWearablesProvider()
    @State private var metaDatProvider = MetaDatWearablesProvider()
    @State private var audioEngine = AudioEngine()

    private var activeProvider: WearablesProvider {
        settings.useMockGlasses ? mockProvider : metaDatProvider
    }

    private var lang: AppLanguage { settings.appLanguage }
    private var isEs: Bool { lang == .spanish }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                glassesStatusCard
                geminiStatusBanner
                modePickerCard
                transcriptBox
                Spacer()
                actionBar
            }
            .padding()
            .background(BrandTheme.surfaceDark.ignoresSafeArea())
            .preferredColorScheme(.dark)
            .navigationTitle("SANTiaGO")
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 0) {
                        Text("SANT").foregroundStyle(BrandTheme.santGold)
                        Text("ia").foregroundStyle(BrandTheme.iaSlateBlue)
                        Text("GO").foregroundStyle(BrandTheme.goSageGreen)
                    }
                    .font(.headline.weight(.heavy))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape.fill")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(settings: $settings)
            }
            .onReceive(mockProvider.connectionStatePublisher) { state in
                if settings.useMockGlasses { glassesState = state }
            }
            .onReceive(metaDatProvider.connectionStatePublisher) { state in
                if !settings.useMockGlasses { glassesState = state }
            }
            .onReceive(metaDatProvider.videoFramePublisher) { jpegData in
                if !settings.useMockGlasses && geminiClient.state == .active {
                    geminiClient.sendVideoFrame(jpegData)
                }
            }
        }
    }

    private var geminiStatusBanner: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(geminiStatusColor)
                .frame(width: 10, height: 10)
            Text(geminiStatusText)
                .font(.caption.weight(.medium))
                .foregroundStyle(geminiClient.state == .idle ? .secondary : .primary)
                .lineLimit(2)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var geminiStatusColor: Color {
        switch geminiClient.state {
        case .idle: return .gray
        case .connecting: return BrandTheme.santGold
        case .active: return BrandTheme.goSageGreen
        case .error: return .red
        }
    }

    private var geminiStatusText: String {
        switch geminiClient.state {
        case .idle: return isEs ? "Gemini Live: en espera" : "Gemini Live: idle"
        case .connecting: return isEs ? "Conectando con Gemini Live..." : "Connecting to Gemini Live..."
        case .active: return isEs ? "Gemini Live ACTIVO • Escuchando..." : "Gemini Live ACTIVE • Listening..."
        case .error(let msg): return "Error: \(msg)"
        }
    }

    private var glassesStatusCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Ray-Ban Meta Gen 2")
                    .font(.headline)
                Text(statusDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(isGlassesConnected ? (isEs ? "Desconectar" : "Disconnect") : (isEs ? "Conectar" : "Connect")) {
                Task {
                    if isGlassesConnected {
                        await activeProvider.disconnect()
                    } else {
                        await activeProvider.connect()
                    }
                }
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var modePickerCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(isEs ? "Modo del Bridge" : "Bridge Mode")
                .font(.subheadline.weight(.semibold))
            Picker(isEs ? "Modo" : "Mode", selection: $selectedMode) {
                ForEach(BridgeMode.allCases) { mode in
                    Text(mode.title(in: lang)).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: selectedMode) { _, newMode in
                selectedProfile = newMode.defaultProfile
            }

            Text(selectedMode.subtitle(in: lang))
                .font(.caption)
                .foregroundStyle(.secondary)

            if selectedMode == .interpreter {
                HStack {
                    Picker(isEs ? "Interlocutor" : "Speaker", selection: $settings.sourceLanguage) {
                        ForEach(SupportedLanguage.allCases) { item in
                            Text(item.label(in: lang)).tag(item)
                        }
                    }
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Picker(isEs ? "Mi idioma" : "My language", selection: $settings.targetLanguage) {
                        ForEach(SupportedLanguage.allCases) { item in
                            Text(item.label(in: lang)).tag(item)
                        }
                    }
                }
                .padding(.top, 4)

                Picker(isEs ? "Audio Intérprete" : "Interpreter Audio", selection: $settings.interpreterRouting) {
                    ForEach(InterpreterRouting.allCases) { route in
                        Text(route.title(in: lang)).tag(route)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.top, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var transcriptBox: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(isEs ? "Transcripción en Vivo" : "Live Transcript")
                .font(.subheadline.weight(.semibold))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if geminiClient.transcripts.isEmpty {
                        Text(isEs
                             ? "Inicia una sesión Gemini Live para ver la transcripción o traducción aquí."
                             : "Start a Gemini Live session to see live transcripts or translations here.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(geminiClient.transcripts) { entry in
                            HStack(alignment: .top) {
                                Text("\(entry.speaker.rawValue):")
                                    .font(.caption.bold())
                                Text(entry.text)
                                    .font(.caption)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 220)
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }

    private var actionBar: some View {
        Button {
            if geminiClient.state == .active || geminiClient.state == .connecting {
                audioEngine.stop()
                Task { await activeProvider.stopVideoStream() }
                geminiClient.disconnect()
            } else {
                let apiKey = KeychainHelper.loadAPIKey()
                audioEngine.onAudioInput = { pcmData in
                    geminiClient.sendAudioChunk(pcmData)
                }
                geminiClient.onAudioOutput = { pcmData in
                    audioEngine.enqueueOutputAudio(pcmData)
                }
                geminiClient.onInterrupted = {
                    audioEngine.interrupt()
                }
                isStarting = true
                Task {
                    defer { isStarting = false }
                    // Primero la cámara: el iPhone cambia a la Wi-Fi de las gafas y ese cambio
                    // cortaría un WebSocket ya abierto.
                    if selectedMode == .liveMultimodal && isGlassesConnected {
                        await activeProvider.startVideoStream(fps: settings.videoFPS)
                    }
                    do {
                        try audioEngine.start(routing: settings.interpreterRouting)
                        geminiClient.connect(apiKey: apiKey, settings: settings, profile: selectedProfile)
                    } catch {
                        await activeProvider.stopVideoStream()
                        print("AudioEngine error: \(error)")
                    }
                }
            }
        } label: {
            Label(
                geminiClient.state == .active
                    ? (isEs ? "Detener Gemini Live" : "Stop Gemini Live")
                    : (isEs ? "Iniciar Gemini Live" : "Start Gemini Live"),
                systemImage: geminiClient.state == .active ? "stop.circle.fill" : "waveform.circle.fill"
            )
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.borderedProminent)
        .tint(geminiClient.state == .active ? .red : BrandTheme.iaSlateBlue)
        .disabled(isStarting)
    }

    private var isGlassesConnected: Bool {
        if case .connected = glassesState { return true }
        return false
    }

    private var statusDescription: String {
        switch glassesState {
        case .disconnected:
            return isEs
                ? "Desconectadas (Modo Mock: \(settings.useMockGlasses ? "ON" : "OFF"))"
                : "Disconnected (Mock Mode: \(settings.useMockGlasses ? "ON" : "OFF"))"
        case .connecting:
            return isEs ? "Conectando con Meta DAT..." : "Connecting to Meta DAT..."
        case .connected(let name, let battery):
            let bat = battery.map { " • \($0)%" } ?? ""
            return "\(name)\(bat)"
        case .error(let msg):
            return "Error: \(msg)"
        }
    }
}
