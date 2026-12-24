import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var settings: BridgeSettings
    @State private var apiKey: String = KeychainHelper.loadAPIKey()

    var body: some View {
        NavigationStack {
            Form {
                Section("Google AI Studio") {
                    SecureField("Gemini API Key", text: $apiKey)
                    TextField("Modelo Live", text: $settings.modelName)
                    TextField("Voz", text: $settings.voiceName)
                }

                Section("Cámara y Gafas") {
                    Toggle("Usar Mock Device (sin gafas)", isOn: $settings.useMockGlasses)
                    HStack {
                        Text("FPS Cámara: \(settings.videoFPS, specifier: "%.1f")")
                        Slider(value: $settings.videoFPS, in: 0.5...2.0, step: 0.5)
                    }
                }

                Section("System Prompt Personalizado (Opcional)") {
                    TextEditor(text: $settings.customSystemPrompt)
                        .frame(minHeight: 100)
                }
            }
            .navigationTitle("Ajustes")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Guardar") {
                        KeychainHelper.saveAPIKey(apiKey)
                        dismiss()
                    }
                }
            }
        }
    }
}
