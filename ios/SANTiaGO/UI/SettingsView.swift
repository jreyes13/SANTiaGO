import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var settings: BridgeSettings
    @State private var apiKey: String = KeychainHelper.loadAPIKey()
    @State private var resetError: String?

    private var isEs: Bool { settings.appLanguage == .spanish }

    var body: some View {
        NavigationStack {
            Form {
                Section(isEs ? "Idioma de la App" : "App Language") {
                    Picker(isEs ? "Idioma" : "Language", selection: $settings.appLanguage) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.title).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("Google AI Studio") {
                    SecureField("Gemini API Key", text: $apiKey)
                    TextField(isEs ? "Modelo Live" : "Live Model", text: $settings.modelName)
                    TextField(isEs ? "Voz" : "Voice", text: $settings.voiceName)
                }

                Section(isEs ? "Cámara y Gafas" : "Camera & Glasses") {
                    Toggle(isEs ? "Usar Mock Device (sin gafas)" : "Use Mock Device (no glasses)", isOn: $settings.useMockGlasses)
                    HStack {
                        Text(isEs ? "FPS Cámara: \(settings.videoFPS, specifier: "%.1f")" : "Camera FPS: \(settings.videoFPS, specifier: "%.1f")")
                        Slider(value: $settings.videoFPS, in: 0.5...2.0, step: 0.5)
                    }
                    Button(isEs ? "Reiniciar enlace con Meta AI" : "Reset Meta AI Link", role: .destructive) {
                        Task {
                            do {
                                resetError = nil
                                try await MetaDatWearablesProvider.resetRegistration()
                            } catch {
                                resetError = error.localizedDescription
                            }
                        }
                    }
                    if let resetError {
                        Text(resetError).font(.caption).foregroundStyle(.red)
                    }
                }

                Section(isEs ? "System Prompt Personalizado (Opcional)" : "Custom System Prompt (Optional)") {
                    TextEditor(text: $settings.customSystemPrompt)
                        .frame(minHeight: 100)
                }

                Section(isEs ? "Acerca de" : "About") {
                    LabeledContent(isEs ? "Versión" : "Version", value: BuildInfo.version)
                    LabeledContent(isEs ? "Compilada" : "Built", value: BuildInfo.date(in: settings.appLanguage))
                    LabeledContent(isEs ? "Código" : "Commit", value: BuildInfo.commit)
                }
                .textSelection(.enabled)
            }
            .navigationTitle(isEs ? "Ajustes" : "Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(isEs ? "Guardar" : "Save") {
                        KeychainHelper.saveAPIKey(apiKey)
                        settings.save()
                        dismiss()
                    }
                }
            }
        }
    }
}

/// Datos que la fase "Stamp Build Info" graba en Info.plist en cada compilación.
private enum BuildInfo {
    private static func value(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "—"
    }

    static var version: String {
        "\(value("CFBundleShortVersionString")) (\(value("CFBundleVersion")))"
    }

    /// Un "+" final indica que había cambios sin commit.
    static var commit: String {
        #if DEBUG
        value("SANTiaGOCommit") + " · Debug"
        #else
        value("SANTiaGOCommit")
        #endif
    }

    static func date(in language: AppLanguage) -> String {
        guard let date = ISO8601DateFormatter().date(from: value("SANTiaGOBuildDate")) else { return "—" }
        return date.formatted(
            Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: language.rawValue))
        )
    }
}
