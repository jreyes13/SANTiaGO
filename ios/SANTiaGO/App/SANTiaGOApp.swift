import SwiftUI

@main
struct SANTiaGOApp: App {
    init() {
        try? MetaDatWearablesProvider.ensureConfigured()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    MetaDatWearablesProvider.handleIncomingURL(url)
                }
        }
    }
}
