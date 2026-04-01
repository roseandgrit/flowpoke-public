import Foundation
import ServiceManagement
import Combine

/// Service to manage Launch at Login functionality using SMAppService (macOS 13+)
class LaunchAtLoginService: ObservableObject {
    static let shared = LaunchAtLoginService()

    @Published var isEnabled: Bool = false
    @Published var error: String?

    private init() {
        // Check current status on init
        refreshStatus()
    }

    /// Refresh the current launch at login status
    func refreshStatus() {
        if #available(macOS 13.0, *) {
            let status = SMAppService.mainApp.status
            isEnabled = (status == .enabled)

            switch status {
            case .notRegistered:
                error = nil
            case .enabled:
                error = nil
            case .requiresApproval:
                error = "Requires approval in System Settings"
            case .notFound:
                error = "App not found in Login Items"
            @unknown default:
                error = nil
            }
        } else {
            error = "Launch at Login requires macOS 13+"
        }
    }

    /// Enable or disable launch at login
    func setEnabled(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                    print("Flowpoke: Registered for launch at login")
                } else {
                    try SMAppService.mainApp.unregister()
                    print("Flowpoke: Unregistered from launch at login")
                }
                error = nil
                refreshStatus()
            } catch {
                self.error = error.localizedDescription
                print("Flowpoke: Launch at login error: \(error)")
                refreshStatus()
            }
        } else {
            error = "Launch at Login requires macOS 13+"
        }
    }
}
