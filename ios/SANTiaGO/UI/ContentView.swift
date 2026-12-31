import SwiftUI

struct ContentView: View {
    @StateObject private var geminiClient = GeminiLiveClient()
    @State private var selectedMode: BridgeMode = .liveMultimodal
    @State private var selectedProfile: PromptProfile = .assistant
    @State private var settings = BridgeSettings.load()
    @State private var glassesState: GlassesConnectionState = .disconnected
    @State private var cameraState: GlassesCameraState = .off
    @State private var lastFrame: UIImage?
    @State private var audioProblem: String?
    @State private var showSettings = false
    @State private var showConversation = false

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
            VStack(spacing: 18) {
                StageView(
                    frame: lastFrame,
                    seeing: seeing,
                    glasses: glassesState,
                    captions: Array(geminiClient.transcripts.suffix(2)),
                    problem: problem,
                    isEs: isEs,
                    onGlassesTap: toggleGlasses,
                    onCaptionsTap: { showConversation = true }
                )
                SignalRow(meter: audioEngine.meter, seeing: seeing, gemini: geminiClient.state, isEs: isEs)
                ModeBar(mode: $selectedMode, lang: lang)
                    .disabled(isRunning || isStarting)
                    .opacity(isRunning || isStarting ? 0.5 : 1)
                if selectedMode == .interpreter {
                    interpreterControls
                }
                MainButton(isRunning: isRunning, isBusy: isStarting, isEs: isEs, action: toggleSession)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
            .background(BrandTheme.surfaceDark.ignoresSafeArea())
            .preferredColorScheme(.dark)
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selectedMode) { _, newMode in
                selectedProfile = newMode.defaultProfile
            }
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
                    .accessibilityLabel(isEs ? "Ajustes" : "Settings")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(settings: $settings)
            }
            .sheet(isPresented: $showConversation) { conversation }
            .onReceive(mockProvider.cameraStatePublisher) { state in
                if settings.useMockGlasses { cameraChanged(state) }
            }
            .onReceive(metaDatProvider.cameraStatePublisher) { state in
                if !settings.useMockGlasses { cameraChanged(state) }
            }
            .onReceive(mockProvider.videoFramePublisher) { jpegData in
                if settings.useMockGlasses { frameArrived(jpegData) }
            }
            .onReceive(mockProvider.connectionStatePublisher) { state in
                if settings.useMockGlasses { glassesState = state }
            }
            .onReceive(metaDatProvider.connectionStatePublisher) { state in
                if !settings.useMockGlasses { glassesState = state }
            }
            .onReceive(metaDatProvider.videoFramePublisher) { jpegData in
                if !settings.useMockGlasses { frameArrived(jpegData) }
            }
        }
    }

    // MARK: - Estado

    private var isRunning: Bool {
        geminiClient.state == .active || geminiClient.state == .connecting
    }

    private var isGlassesConnected: Bool {
        if case .connected = glassesState { return true }
        return false
    }

    /// Verde solo cuando llegan imágenes y Gemini las está recibiendo.
    private var seeing: SignalState {
        switch cameraState {
        case .off: return .off
        case .waiting: return .pending
        case .live: return geminiClient.state == .active ? .on : .pending
        case .failed: return .failed
        }
    }

    private var problem: String? {
        if case .error(let message) = geminiClient.state { return message }
        if case .error(let message) = glassesState { return message }
        if case .failed(let message) = cameraState { return message }
        return audioProblem
    }

    private func cameraChanged(_ state: GlassesCameraState) {
        cameraState = state
        if state == .off { lastFrame = nil }
    }

    private func frameArrived(_ jpegData: Data) {
        lastFrame = UIImage(data: jpegData)
        if geminiClient.state == .active {
            geminiClient.sendVideoFrame(jpegData)
        }
    }

    // MARK: - Acciones

    private func toggleGlasses() {
        Task {
            if isGlassesConnected {
                await activeProvider.disconnect()
            } else {
                await activeProvider.connect()
            }
        }
    }

    private func toggleSession() {
        if isRunning {
            audioEngine.stop()
            Task { await activeProvider.stopVideoStream() }
            geminiClient.disconnect()
            return
        }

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
        audioProblem = nil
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
                audioProblem = error.localizedDescription
            }
        }
    }

    // MARK: - Subvistas

    private var interpreterControls: some View {
        HStack(spacing: 8) {
            languagePicker($settings.sourceLanguage, title: isEs ? "Interlocutor" : "Speaker")
            Image(systemName: settings.interpreterRouting == .bidirectional ? "arrow.left.arrow.right" : "arrow.right")
                .foregroundStyle(.secondary)
            languagePicker($settings.targetLanguage, title: isEs ? "Mi idioma" : "My language")
            Spacer(minLength: 0)
            Picker(isEs ? "Audio Intérprete" : "Interpreter Audio", selection: $settings.interpreterRouting) {
                Image(systemName: "ear")
                    .accessibilityLabel(InterpreterRouting.glassesOnly.title(in: lang))
                    .tag(InterpreterRouting.glassesOnly)
                Image(systemName: "person.2.fill")
                    .accessibilityLabel(InterpreterRouting.bidirectional.title(in: lang))
                    .tag(InterpreterRouting.bidirectional)
            }
            .pickerStyle(.segmented)
            .frame(width: 100)
        }
        .disabled(isRunning || isStarting)
    }

    private func languagePicker(_ selection: Binding<SupportedLanguage>, title: String) -> some View {
        Menu {
            Picker(title, selection: selection) {
                ForEach(SupportedLanguage.allCases) { item in
                    Text(item.label(in: lang)).tag(item)
                }
            }
        } label: {
            Text(selection.wrappedValue.label(in: lang))
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityLabel("\(title): \(selection.wrappedValue.label(in: lang))")
    }

    private var conversation: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(geminiClient.transcripts) { CaptionLine(entry: $0) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
            }
            .defaultScrollAnchor(.bottom)
            .background(BrandTheme.surfaceDark)
            .navigationTitle(isEs ? "Conversación" : "Conversation")
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
    }
}
