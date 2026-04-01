import Foundation
import AppKit
import Combine

/// Monitors active application and window title using Accessibility APIs
class ActivityMonitor: ObservableObject {
    static let shared = ActivityMonitor()
    private static let didPromptAccessibilityKey = "didPromptAccessibilityPermission"

    @Published var currentApp: String = ""
    @Published var currentWindowTitle: String = ""
    @Published var isMonitoring: Bool = false

    private var timer: Timer?
    private var cancellables = Set<AnyCancellable>()

    private init() {}

    // MARK: - Permissions

    /// Check if accessibility permissions are granted
    var hasAccessibilityPermissions: Bool {
        AXIsProcessTrusted()
    }

    /// Request accessibility permissions.
    /// By default this only prompts once to avoid repeatedly opening System Settings.
    func requestAccessibilityPermissions(force: Bool = false) {
        if !force &&
            UserDefaults.standard.bool(forKey: Self.didPromptAccessibilityKey) &&
            !hasAccessibilityPermissions {
            return
        }

        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        AXIsProcessTrustedWithOptions(options as CFDictionary)
        UserDefaults.standard.set(true, forKey: Self.didPromptAccessibilityKey)
    }

    // MARK: - Monitoring

    /// Start monitoring active app and window
    func startMonitoring(interval: TimeInterval = 1.0) {
        guard hasAccessibilityPermissions else {
            return
        }

        guard !isMonitoring else { return }

        isMonitoring = true

        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.updateCurrentActivity()
        }

        // Initial update
        updateCurrentActivity()
    }

    /// Stop monitoring
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        isMonitoring = false
    }

    /// Get current active application and window title
    func updateCurrentActivity() {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return }

        let appName = frontApp.localizedName ?? "Unknown"

        // Get window title using Accessibility API
        let windowTitle = getActiveWindowTitle(for: frontApp) ?? ""

        DispatchQueue.main.async {
            self.currentApp = appName
            self.currentWindowTitle = windowTitle
        }
    }

    /// Get the title of the active window for an application
    private func getActiveWindowTitle(for app: NSRunningApplication) -> String? {
        let pid = app.processIdentifier

        // Create AXUIElement for the application
        let appElement = AXUIElementCreateApplication(pid)

        // Get the focused window
        var focusedWindow: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(appElement, kAXFocusedWindowAttribute as CFString, &focusedWindow)

        guard result == .success, let window = focusedWindow else {
            return nil
        }

        // Get the window title
        var title: CFTypeRef?
        let titleResult = AXUIElementCopyAttributeValue(window as! AXUIElement, kAXTitleAttribute as CFString, &title)

        guard titleResult == .success, let titleString = title as? String else {
            return nil
        }

        return titleString
    }

    // MARK: - Distraction Detection

    /// Check if current app is in the allowed list (always includes global alwaysAllowed apps)
    func isCurrentAppAllowed(allowedApps: [String]) -> Bool {
        // Combine session allowed apps with global always-allowed apps
        let allAllowed = allowedApps + FocusSession.alwaysAllowed

        return allAllowed.contains { allowed in
            currentApp.localizedCaseInsensitiveContains(allowed) ||
            allowed.localizedCaseInsensitiveContains(currentApp)
        }
    }

    /// Get category for current app
    func getCurrentAppCategory() -> AppCategory {
        defaultAppCategories[currentApp] ?? .uncategorized
    }
}

// MARK: - Activity Logging

extension ActivityMonitor {
    /// Log current activity to database
    func logActivity(sessionId: UUID? = nil) {
        let activity = Activity(
            appName: currentApp,
            windowTitle: currentWindowTitle,
            durationSeconds: 1, // Will be aggregated
            category: getCurrentAppCategory(),
            sessionId: sessionId
        )

        // TODO: Save to DatabaseService
        _ = activity
    }
}
