import SwiftUI

/// Simplified menu bar popover with essential controls only
struct SimpleMenuBarView: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var themeManager = ThemeManager.shared
    @Environment(\.openSettings) private var openSettings

    var theme: Theme { themeManager.current }

    var body: some View {
        VStack(spacing: 0) {
            // Current status
            statusSection
                .padding()

            Divider()
                .background(theme.textSecondary.opacity(0.3))

            // Quick actions
            actionsSection
                .padding()
        }
        .frame(width: 280)
        .background(popoverBackground)
        .foregroundColor(theme.text)
    }

    @ViewBuilder
    private var popoverBackground: some View {
        if let gradientColors = theme.gradientColors {
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else if theme.blurRadius > 0 {
            VisualEffectBlur(material: .popover, blendingMode: .behindWindow)
        } else {
            theme.background
        }
    }

    // MARK: - Status

    private var statusSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Today's time
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Today")
                        .font(.caption)
                        .foregroundColor(theme.textSecondary)

                    Text(formatTime(appState.todayFocusTime))
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }

                Spacer()

                // Status indicator
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 8, height: 8)

                        Text(statusText)
                            .font(.caption)
                            .fontWeight(.medium)
                    }

                    Text(appState.currentApp)
                        .font(.caption2)
                        .foregroundColor(theme.textSecondary)
                        .lineLimit(1)
                }
            }

            // Current session info (if active)
            if let session = appState.currentSession {
                HStack {
                    Text(session.taskName)
                        .font(.caption)
                        .foregroundColor(theme.accent)

                    Spacer()

                    if session.duration != nil {
                        Text(formatSessionTime(appState.sessionTimeRemaining))
                            .font(.caption)
                            .monospacedDigit()
                            .foregroundColor(theme.textSecondary)
                    }

                    Button(action: { appState.endFocusSession() }) {
                        Image(systemName: "stop.fill")
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                    .buttonStyle(.plain)
                }
                .padding(8)
                .background(theme.surface)
                .cornerRadius(8)
            }
        }
    }

    // MARK: - Actions

    private var actionsSection: some View {
        HStack {
            Button(action: toggleWidget) {
                Label(
                    appState.showFloatingWidget ? "Hide Widget" : "Show Widget",
                    systemImage: appState.showFloatingWidget ? "eye.slash" : "eye"
                )
                .font(.caption)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: openSettingsWindow) {
                Label("Settings", systemImage: "gear")
                    .font(.caption)
            }
            .buttonStyle(.plain)

            Spacer()

            Button(action: { NSApplication.shared.terminate(nil) }) {
                Label("Quit", systemImage: "power")
                    .font(.caption)
                    .foregroundColor(.red)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Helpers

    private var statusColor: Color {
        if appState.isDistracted {
            return .orange
        } else if appState.currentSession != nil {
            return .green
        } else {
            return theme.accent
        }
    }

    private var statusText: String {
        if appState.isDistracted {
            return "Distracted"
        } else if appState.currentSession != nil {
            return "Focusing"
        } else {
            return "Idle"
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let hours = Int(seconds) / 3600
        let minutes = Int(seconds) / 60 % 60

        if hours > 0 {
            return String(format: "%d:%02d", hours, minutes)
        } else {
            return String(format: "%dm", minutes)
        }
    }

    private func formatSessionTime(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", minutes, secs)
    }

    private func toggleWidget() {
        appState.showFloatingWidget.toggle()
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
            appDelegate.setFloatingWidgetVisible(appState.showFloatingWidget)
        }
    }

    private func openSettingsWindow() {
        // Close the popover first
        if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
            appDelegate.closePopover()
        }

        // Open settings
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            openSettings()

            // Bring settings window to front
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                NSApp.activate(ignoringOtherApps: true)
                for window in NSApp.windows {
                    if window.title.contains("Settings") || window.identifier?.rawValue.contains("settings") == true {
                        window.makeKeyAndOrderFront(nil)
                        window.orderFrontRegardless()
                        break
                    }
                }
            }
        }
    }
}

#Preview {
    SimpleMenuBarView()
        .environmentObject(AppState.shared)
}
