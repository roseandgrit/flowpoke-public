import SwiftUI
import AppKit

/// Alert level for escalating notifications
enum AlertLevel: Int {
    case first = 1   // Instant, subtle
    case second = 2  // +30s, more noticeable
    case third = 3   // +2m, persistent

    var opacity: Double {
        switch self {
        case .first: return 0.95
        case .second: return 0.98
        case .third: return 1.0
        }
    }

    var scale: CGFloat {
        switch self {
        case .first: return 1.0
        case .second: return 1.02
        case .third: return 1.05
        }
    }
}

/// A floating alert panel that appears at the top of the screen
class AlertOverlayPanel: NSPanel {

    private var hostingView: NSHostingView<AnyView>?
    private var autoDismissTimer: Timer?

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 80),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )

        // Panel behavior
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true

        // Collection behaviors
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary
        ]

        // Don't show in Dock or app switcher
        isExcludedFromWindowsMenu = true
    }

    /// Show the alert with given content
    func show<Content: View>(
        content: Content,
        relativeTo window: NSWindow? = nil,
        autoDismissAfter seconds: TimeInterval = 0
    ) {
        // Create hosting view
        let hostingView = NSHostingView(rootView: AnyView(content))
        hostingView.wantsLayer = true
        hostingView.layer?.cornerRadius = 12
        hostingView.layer?.masksToBounds = true

        self.hostingView = hostingView
        self.contentView = hostingView

        // Size to fit content
        let size = hostingView.fittingSize
        setContentSize(size)

        // Position at top center of screen
        positionAtTopCenter(ofScreenWith: window)

        // Show with animation
        alphaValue = 0
        orderFront(nil)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            self.animator().alphaValue = 1.0
        }

        // Auto-dismiss if requested
        if seconds > 0 {
            autoDismissTimer?.invalidate()
            autoDismissTimer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
                self?.dismiss()
            }
        }
    }

    /// Update the content (for escalation)
    func updateContent<Content: View>(_ content: Content) {
        hostingView?.rootView = AnyView(content)

        // Resize if needed
        if let hostingView = hostingView {
            let size = hostingView.fittingSize
            setContentSize(size)
        }
    }

    /// Dismiss the alert
    func dismiss() {
        autoDismissTimer?.invalidate()
        autoDismissTimer = nil

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.15
            self.animator().alphaValue = 0
        }, completionHandler: {
            self.orderOut(nil)
        })
    }

    /// Position at top center of the screen containing the given window
    private func positionAtTopCenter(ofScreenWith window: NSWindow?) {
        let screen = window?.screen ?? NSScreen.main ?? NSScreen.screens.first!
        let visibleFrame = screen.visibleFrame

        let x = visibleFrame.midX - frame.width / 2
        let y = visibleFrame.maxY - frame.height - 20

        setFrameOrigin(NSPoint(x: x, y: y))
    }

    // MARK: - Window Behavior

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Alert Controller

/// Controller to manage alert display and escalation
class AlertController {
    static let shared = AlertController()

    private var panel: AlertOverlayPanel?
    private var currentLevel: AlertLevel = .first

    private init() {}

    /// Show a distraction alert
    func showAlert(
        appName: String,
        duration: TimeInterval,
        level: AlertLevel,
        breakMinutes: Int,
        onBackToWork: @escaping () -> Void,
        onTakeBreak: @escaping () -> Void,
        onAllowApp: @escaping () -> Void
    ) {
        currentLevel = level

        if panel == nil {
            panel = AlertOverlayPanel()
        }

        let alertView = AlertView(
            appName: appName,
            duration: duration,
            level: level,
            breakMinutes: breakMinutes,
            onBackToWork: { [weak self] in
                self?.dismiss()
                onBackToWork()
            },
            onTakeBreak: { [weak self] in
                self?.dismiss()
                onTakeBreak()
            },
            onAllowApp: { [weak self] in
                self?.dismiss()
                onAllowApp()
            }
        )

        panel?.show(content: alertView)
    }

    /// Update existing alert (for escalation)
    func updateAlert(
        appName: String,
        duration: TimeInterval,
        level: AlertLevel,
        breakMinutes: Int,
        onBackToWork: @escaping () -> Void,
        onTakeBreak: @escaping () -> Void,
        onAllowApp: @escaping () -> Void
    ) {
        currentLevel = level

        let alertView = AlertView(
            appName: appName,
            duration: duration,
            level: level,
            breakMinutes: breakMinutes,
            onBackToWork: { [weak self] in
                self?.dismiss()
                onBackToWork()
            },
            onTakeBreak: { [weak self] in
                self?.dismiss()
                onTakeBreak()
            },
            onAllowApp: { [weak self] in
                self?.dismiss()
                onAllowApp()
            }
        )

        if panel?.isVisible == true {
            panel?.updateContent(alertView)
        } else {
            panel?.show(content: alertView)
        }
    }

    /// Dismiss the alert
    func dismiss() {
        panel?.dismiss()
        currentLevel = .first
    }

    /// Check if alert is currently visible
    var isVisible: Bool {
        panel?.isVisible ?? false
    }
}

// MARK: - Alert View

struct AlertView: View {
    let appName: String
    let duration: TimeInterval
    let level: AlertLevel
    let breakMinutes: Int
    let onBackToWork: () -> Void
    let onTakeBreak: () -> Void
    let onAllowApp: () -> Void

    @StateObject private var themeManager = ThemeManager.shared

    var theme: Theme { themeManager.current }

    var body: some View {
        HStack(spacing: 16) {
            // Warning icon
            Image(systemName: level == .third ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 24))
                .foregroundColor(warningColor)

            // App info
            VStack(alignment: .leading, spacing: 2) {
                Text(appName)
                    .font(.headline)
                    .foregroundColor(theme.text)

                Text(formatDuration(duration))
                    .font(.caption)
                    .foregroundColor(theme.textSecondary)
            }

            Spacer()

            // Actions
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

                Button(action: onBackToWork) {
                    Text("Back to Work")
                        .font(.caption)
                        .fontWeight(.medium)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(theme.accent)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)

                Button(action: onTakeBreak) {
                    Text("\(breakMinutes)m break")
                        .font(.caption)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(theme.surface)
                        .foregroundColor(theme.text)
                        .cornerRadius(8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .background(backgroundView)
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.3), radius: 10)
        .scaleEffect(level.scale)
        .animation(.spring(response: 0.3), value: level)
    }

    private var warningColor: Color {
        switch level {
        case .first: return .orange.opacity(0.8)
        case .second: return .orange
        case .third: return .red
        }
    }

    @ViewBuilder
    private var backgroundView: some View {
        if let gradientColors = theme.gradientColors {
            LinearGradient(
                colors: gradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .opacity(level.opacity)
        } else {
            theme.background
                .opacity(level.opacity)
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60

        if mins > 0 {
            return "\(mins)m \(secs)s on this app"
        } else {
            return "\(secs)s on this app"
        }
    }
}

#Preview {
    AlertView(
        appName: "Twitter",
        duration: 125,
        level: .second,
        breakMinutes: 5,
        onBackToWork: {},
        onTakeBreak: {},
        onAllowApp: {}
    )
    .frame(width: 400)
}
