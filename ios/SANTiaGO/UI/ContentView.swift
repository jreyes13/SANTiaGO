import SwiftUI

struct ContentView: View {
    @StateObject private var geminiClient = GeminiLiveClient()
    @State private var selectedMode: BridgeMode = .liveMultimodal
    @State private var selectedProfile: PromptProfile = .assistant
    @State private var settings = BridgeSettings()
    @State private var glassesState: GlassesConnectionState = .disconnected
    @State private var showSettings = false

    private let wearablesProvider: WearablesProvider = MockWearablesProvider()
    private let audioEngine = AudioEngine()

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                glassesStatusCard
                modePickerCard
                transcriptBox
                Spacer()
                actionBar
            }
            .padding()
            .navigationTitle("SANTiaGO")
            .toolbar {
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
            .onReceive(wearablesProvider.connectionStatePublisher) { state in
                glassesState = state
            }
        }
    }

    private var glassesStatusCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Ray-Ban Meta Gen 3")
                    .font(.headline)
                Text(statusDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(isGlassesConnected ? "Desconectar" : "Conectar") {
                Task {
                    if isGlassesConnected {
                        await wearablesProvider.disconnect()
                    } else {
                        await wearablesProvider.connect()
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
            Text("Modo del Bridge")
                .font(.subheadline.weight(.semibold))
            Picker("Modo", selection: $selectedMode) {
                ForEach(BridgeMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: selectedMode) { _, newMode in
                selectedProfile = newMode.defaultProfile
            }

            Text(selectedMode.subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)

            if selectedMode == .interpreter {
                Picker("Audio Intérprete", selection: $settings.interpreterRouting) {
                    ForEach(InterpreterRouting.allCases) { route in
                        Text(route.title).tag(route)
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
            Text("Transcripción en Vivo")
                .font(.subheadline.weight(.semibold))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if geminiClient.transcripts.isEmpty {
                        Text("Inicia una sesión Gemini Live para ver la transcripción o traducción aquí.")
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
                try? audioEngine.start(routing: settings.interpreterRouting)
                geminiClient.connect(apiKey: apiKey, settings: settings, profile: selectedProfile)
            }
        } label: {
            Label(
                geminiClient.state == .active ? "Detener Gemini Live" : "Iniciar Gemini Live",
                systemImage: geminiClient.state == .active ? "stop.circle.fill" : "waveform.circle.fill"
            )
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
        }
        .buttonStyle(.borderedProminent)
        .tint(geminiClient.state == .active ? .red : .blue)
    }

    private var isGlassesConnected: Bool {
        if case .connected = glassesState { return true }
        return false
    }

    private var statusDescription: String {
        switch glassesState {
        case .disconnected: return "Desconectadas (Modo Mock: \(settings.useMockGlasses ? "ON" : "OFF"))"
        case .connecting: return "Conectando con Meta DAT..."
        case .connected(let name, let battery):
            let bat = battery.map { " • \($0)%" } ?? ""
            return "\(name)\(bat)"
        case .error(let msg): return "Error: \(msg)"
        }
    }
}
