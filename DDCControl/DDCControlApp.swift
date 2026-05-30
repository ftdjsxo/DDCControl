import SwiftUI

@main
struct DDCControlApp: App {
    @State private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("DDC", systemImage: "display") {
            ContentView()
                .environment(appState)
        }
        .menuBarExtraStyle(.window)

        Window("Impostazioni", id: "settings") {
            SettingsView()
                .environment(appState)
        }
        .defaultSize(width: 520, height: 480)
    }
}
