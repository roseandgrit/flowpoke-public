import SwiftUI

@main
struct FlowpokeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var appState = AppState.shared

    var body: some Scene {
        // Menu bar app - no main window
        // The floating widget is managed by AppDelegate via FloatingPanelController

        Settings {
            SettingsView()
                .environmentObject(appState)
        }

        Window("FlowPoke Stats", id: "stats") {
            DashboardView()
        }
        .windowResizability(.contentSize)
        .defaultSize(width: 480, height: 280)
    }
}
