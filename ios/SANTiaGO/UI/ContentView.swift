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
    @State private var photo: UIImage?
    @State private var photoProblem: String?
    @State private var isCapturing = false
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
                    onCaptionsTap: { showConversation = true },
                    photo: photo,
                    onPhotoClose: { photo = nil }
                )
                SignalRow(meter: audioEngine.meter, seeing: seeing, gemini: geminiClient.state,
                          isEs: isEs, isPhotoMode: selectedMode == .photoQA)
                ModeBar(mode: $selectedMode, lang: lang)
                    .disabled(isRunning || isStarting)
                    .opacity(isRunning || isStarting ? 0.5 : 1)
                if selectedMode == .interpreter {
                    interpreterControls
                }
                controls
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

    /// Lee el proveedor directamente: `glassesState` se actualiza un instante después.
    private var isProviderConnected: Bool {
        if case .connected = activeProvider.connectionState { return true }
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
        return audioProblem ?? photoProblem
    }

    private func cameraChanged(_ state: GlassesCameraState) {
        cameraState = state
        if state == .off {
            lastFrame = nil
            photo = nil
        }
    }

    private func frameArrived(_ jpegData: Data) {
        lastFrame = UIImage(data: jpegData)
        // En modo Foto el vídeo es solo un visor: Gemini recibe únicamente las fotos.
        if geminiClient.state == .active, selectedMode == .liveMultimodal {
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
        photoProblem = nil
        isStarting = true
        Task {
            defer { isStarting = false }
            // Primero la cámara: el iPhone cambia a la Wi-Fi de las gafas y ese cambio
            // cortaría un WebSocket ya abierto.
            if selectedMode == .photoQA, !isProviderConnected {
                // Sin gafas este modo no sirve de nada: conecta primero o no arranca.
                await activeProvider.connect()
                guard isProviderConnected else { return }
            }
            if selectedMode.usesCamera && isProviderConnected {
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

    private func takePhoto() {
        guard !isCapturing else { return }
        isCapturing = true
        photoProblem = nil
        photo = nil
        Task {
            defer { isCapturing = false }
            let data = await activeProvider.captureHighResPhoto()
            // La sesión pudo detenerse mientras llegaba la foto.
            guard geminiClient.state == .active else { return }
            guard let data, let image = UIImage(data: data),
                  let jpeg = Self.resized(image, maxSide: 1536).jpegData(compressionQuality: 0.8) else {
                photoProblem = isEs ? "No se pudo hacer la foto. Inténtalo otra vez." : "Couldn't take the photo. Try again."
                return
            }
            photo = image
            geminiClient.sendPhoto(
                jpeg,
                request: "This is a new photo from my glasses. Describe what matters in one or two sentences; I may ask about it next."
            )
        }
    }

    /// Reduce la foto para no saturar el WebSocket y aplica su orientación.
    private static func resized(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    // MARK: - Subvistas

    @ViewBuilder
    private var controls: some View {
        if selectedMode == .photoQA && isRunning && !isStarting {
            HStack(spacing: 32) {
                MainButton(isRunning: true, isBusy: false, isEs: isEs, size: 54, action: toggleSession)
                ShutterButton(
                    isEnabled: geminiClient.state == .active && cameraState == .live,
                    isCapturing: isCapturing,
                    isEs: isEs,
                    action: takePhoto
                )
                Color.clear.frame(width: 54, height: 54)
            }
            .sensoryFeedback(.impact, trigger: isCapturing) { _, capturing in capturing }
        } else {
            MainButton(isRunning: isRunning, isBusy: isStarting, isEs: isEs, action: toggleSession)
        }
    }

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
