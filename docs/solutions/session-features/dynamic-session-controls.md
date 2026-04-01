---
title: FlowPoke Dynamic Session Controls - Allow App & Force Full Screen
category: session-features
component:
  - AlertOverlayPanel
  - AppState
  - AppDelegate
  - FocusSession
  - MenuBarView
  - NotificationService
symptoms:
  - No way to dynamically add apps during active focus session
  - Users had to restart session to add forgotten allowed apps
  - No enforcement mechanism for staying in full screen mode
  - Users leaving full screen without accountability
root_cause:
  - Allowed apps list was immutable once session started
  - No full screen state tracking in FocusSession model
  - Missing UI for dynamic session modification
solution_type: feature-implementation
features:
  - Allow App button on distraction alert overlay
  - Force Full Screen toggle in Start Session sheet
  - Dynamic allowed apps list modification
  - Full screen exit detection with notification nudge
tags:
  - swift
  - macos
  - focus-session
  - swiftui
  - alert-panel
  - user-experience
  - productivity
  - nswindow
  - cgwindowlist
date_implemented: 2025-12-31
severity: enhancement
---

# Dynamic Session Controls - Allow App & Force Full Screen

## Problem Summary

Two features were needed to give users more control during active focus sessions:

1. **Allow App Button**: Users who forgot to add an app to their allowed list had to end their session or ignore alerts. They needed a way to dynamically add apps mid-session.

2. **Force Full Screen Mode**: Users who wanted maximum accountability needed an option to be nudged when leaving full screen mode.

## Feature 1: Allow App Button

### Use Case

When the distraction alert appears for a non-allowed app, users can now click "Allow App" to:
- Add that app to the current session's allowed list
- Dismiss the alert
- Continue working without further distraction alerts for that app

### Implementation

#### 1. AlertView with Allow App Button

Added green "Allow App" button to the alert overlay:

```swift
struct AlertView: View {
    let appName: String
    let duration: TimeInterval
    let level: AlertLevel
    let breakMinutes: Int
    let onBackToWork: () -> Void
    let onTakeBreak: () -> Void
    let onAllowApp: () -> Void  // NEW callback

    var body: some View {
        HStack(spacing: 16) {
            // ... icon and app info ...

            HStack(spacing: 8) {
                Button(action: onAllowApp) {
                    Text("Allow App")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.green.opacity(0.2))
                        .foregroundColor(.green)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)

                // Back to Work and Break buttons...
            }
        }
    }
}
```

#### 2. AlertController Callback Chain

Updated `showAlert()` to pass the new callback:

```swift
func showAlert(
    appName: String,
    duration: TimeInterval,
    level: AlertLevel,
    breakMinutes: Int,
    onBackToWork: @escaping () -> Void,
    onTakeBreak: @escaping () -> Void,
    onAllowApp: @escaping () -> Void  // NEW
) {
    let alertView = AlertView(
        // ... parameters ...
        onAllowApp: { [weak self] in
            self?.dismiss()
            onAllowApp()
        }
    )
    panel?.show(content: alertView)
}
```

#### 3. AppState Session Modification

Added method to modify the current session's allowed apps:

```swift
/// Add an app to the current session's allowed apps list
func addAppToCurrentSession(_ appName: String) {
    guard var session = currentSession else {
        print("Flowpoke: No active session to add app to")
        return
    }

    guard !session.allowedApps.contains(appName) else {
        print("Flowpoke: \(appName) already in allowed apps")
        return
    }

    session.allowedApps.append(appName)
    currentSession = session

    // Reset distraction state since this app is now allowed
    isDistracted = false
    distractionDuration = 0
    distractionStartTime = nil
    distractionAlertSent = false

    print("Flowpoke: Added \(appName) to allowed apps for this session")
}
```

#### 4. AppDelegate Handler

Wired up the callback:

```swift
private func handleAllowApp(_ app: String) {
    let appState = AppState.shared

    appState.addAppToCurrentSession(app)

    // Reset alert state
    alertLevel = .first
    lastAlertTime = nil
    appState.currentAlertLevel = 0

    print("Flowpoke: Allowed \(app) for this session")
}
```

## Feature 2: Force Full Screen Mode

### Use Case

When starting a focus session, users can enable "Force Full Screen" to:
- Receive a notification nudge when they leave full screen mode
- Stay accountable to deep work in a single window

### Implementation

#### 1. FocusSession Model

Added `forceFullScreen` property:

```swift
struct FocusSession: Identifiable, Codable {
    // ... existing properties ...
    var forceFullScreen: Bool  // Lock to one window in full screen

    init(
        // ... parameters ...
        forceFullScreen: Bool = false
    ) {
        // ... assignments ...
    }
}
```

#### 2. StartSessionSheet Toggle UI

Added toggle in the session settings:

```swift
// Force Full Screen toggle
VStack(alignment: .leading, spacing: 6) {
    Toggle(isOn: $forceFullScreen) {
        HStack(spacing: 6) {
            Image(systemName: "arrow.up.left.and.arrow.down.right")
                .font(.caption)
            Text("Force Full Screen")
                .font(.caption)
        }
    }
    .toggleStyle(SwitchToggleStyle(tint: theme.accent))

    if forceFullScreen {
        Text("Nudge if you leave full screen")
            .font(.caption2)
            .foregroundColor(theme.textSecondary)
    }
}
```

#### 3. Full Screen Monitoring in AppDelegate

Added window state tracking:

```swift
class AppDelegate: NSObject, NSApplicationDelegate {
    private var wasInFullScreen: Bool = false
    private var fullScreenNudgeShown: Bool = false

    private func checkActivity() {
        // ... existing activity monitoring ...

        if let session = appState.currentSession, session.isActive {
            checkForDistraction(session: session, currentApp: monitor.currentApp)

            if session.forceFullScreen {
                checkFullScreenMode()
            }
        }
    }

    private func checkFullScreenMode() {
        let isCurrentlyFullScreen = isAnyWindowFullScreen()

        if wasInFullScreen && !isCurrentlyFullScreen && !fullScreenNudgeShown {
            showFullScreenNudge()
            fullScreenNudgeShown = true

            // 30-second cooldown before nudging again
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) { [weak self] in
                self?.fullScreenNudgeShown = false
            }
        }

        wasInFullScreen = isCurrentlyFullScreen
    }

    private func isAnyWindowFullScreen() -> Bool {
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return false }
        guard let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else { return false }

        let appPID = frontApp.processIdentifier

        for window in windows {
            guard let windowPID = window[kCGWindowOwnerPID as String] as? pid_t,
                  windowPID == appPID else { continue }

            if let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
               let screen = NSScreen.main {
                let windowWidth = bounds["Width"] ?? 0
                let windowHeight = bounds["Height"] ?? 0
                let screenFrame = screen.frame

                // Heuristic: window covers most of the screen
                let isFullScreen = windowWidth >= screenFrame.width - 10 &&
                                   windowHeight >= screenFrame.height - 50

                if isFullScreen { return true }
            }
        }
        return false
    }

    private func showFullScreenNudge() {
        NotificationService.shared.sendGenericNotification(
            title: "Focus Mode",
            body: "You left full screen mode. Return to full screen to stay focused."
        )
    }
}
```

#### 4. Generic Notification Method

Added reusable notification helper:

```swift
func sendGenericNotification(title: String, body: String) {
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = nil

    let request = UNNotificationRequest(
        identifier: UUID().uuidString,
        content: content,
        trigger: nil
    )

    UNUserNotificationCenter.current().add(request)
}
```

## Design Decisions

| Decision | Rationale |
|----------|-----------|
| Allow App is session-scoped | The allowed app is only added for the current session, not permanently saved to preferences |
| Full screen uses heuristics | Compares window bounds to screen size with tolerance (10px width, 50px height) to handle menu bars/docks |
| Nudge has 30-second cooldown | Prevents notification spam if user repeatedly exits full screen |
| Generic notification method | Reusable for future nudge types beyond full screen mode |

## Files Modified

- `Flowpoke/Infrastructure/AlertOverlayPanel.swift` - Added Allow App button and callback
- `Flowpoke/App/AppState.swift` - Added `addAppToCurrentSession()` method
- `Flowpoke/App/AppDelegate.swift` - Added handlers and full screen monitoring
- `Flowpoke/Models/FocusSession.swift` - Added `forceFullScreen` property
- `Flowpoke/Views/MenuBarView.swift` - Added Force Full Screen toggle
- `Flowpoke/Services/NotificationService.swift` - Added `sendGenericNotification()`

## Related Documentation

- `docs/solutions/ui-bugs/menu-bar-timer-sync-and-display.md` - Timer and notification patterns
- `docs/solutions/ui-bugs/start-focus-session-theming.md` - Start session modal theming
- `docs/solutions/app-redesign/flowpoke-redesign.md` - Alert escalation system architecture

## Prevention & Best Practices

### For Session Feature Development

1. **Callback Chain Pattern**: When adding new alert actions, follow the AlertView → AlertController → AppState → AppDelegate chain
2. **Session Immutability**: Be careful when modifying session properties mid-flight; create new session objects or use mutable vars
3. **Window Monitoring**: Use `CGWindowListCopyWindowInfo` for cross-app window detection, not NSWindow APIs

### For Full Screen Detection

1. **Use heuristics with tolerance**: Different apps have different window decorations
2. **Track frontmost app only**: Don't check all windows, just the active one
3. **Implement cooldowns**: Prevent notification fatigue with delays between nudges
