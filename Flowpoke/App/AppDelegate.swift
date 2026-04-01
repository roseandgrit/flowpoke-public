import SwiftUI
import AppKit
import UserNotifications

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var monitoringTimer: Timer?
    private var calendarRefreshTimer: Timer?

    /// Floating widget panel controller
    private var floatingPanelController: FloatingPanelController?

    /// Alert escalation tracking
    private var alertLevel: AlertLevel = .first
    private var lastAlertTime: Date?
    private var breakEndTime: Date?

    /// Full screen mode tracking
    private var wasInFullScreen: Bool = false
    private var fullScreenNudgeShown: Bool = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Set activation policy based on user preference
        let showInDock = UserDefaults.standard.bool(forKey: "showInDock")
        NSApp.setActivationPolicy(showInDock ? .regular : .accessory)

        // Prevent duplicate menu bar icons by allowing only one process instance.
        if let bundleID = Bundle.main.bundleIdentifier {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
            if running.count > 1 {
                print("Flowpoke: Another instance is already running, exiting duplicate.")
                NSApp.terminate(nil)
                return
            }
        }

        // Clean up preferences from old bundle IDs
        cleanUpStaleDomains()

        // Setup menu bar
        setupMenuBar()
        updateMenuBarDisplay()  // Initial display

        // Setup floating widget
        setupFloatingWidget()

        // Initialize services
        initializeServices()

        // Request permissions
        requestPermissions()

        // Start monitoring
        startMonitoring()

        // Periodic menu bar refresh for daily total (every 60 seconds)
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            let appState = AppState.shared
            // Only update if no active session (session updates via notification)
            if appState.currentSession == nil || appState.currentSession?.duration == nil {
                self?.updateMenuBarDisplay()
            }
            // Note: Todoist task refresh is handled by AppState's auto-refresh timer (60 min)
            // and stale-check on app activation (5 min threshold)
        }

        // Setup notifications (include reminder category)
        NotificationService.shared.setupNotificationCategories()
        _ = ReminderService.shared  // Initialize reminder service

        // Observe calendar connection
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleCalendarConnected),
            name: .calendarConnected,
            object: nil
        )

        // Observe session time updates to sync menu bar
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleSessionTimeUpdated),
            name: .sessionTimeUpdated,
            object: nil
        )

        // Observe widget click to open popover
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleWidgetClicked),
            name: .openPopoverFromWidget,
            object: nil
        )
    }

    @objc private func handleWidgetClicked() {
        // Show popover from widget click - use async to ensure we're outside any event tracking
        DispatchQueue.main.async { [weak self] in
            self?.showPopover()
        }
    }

    /// Show the popover (without toggle behavior)
    private func showPopover() {
        guard let popover = popover, let button = statusItem?.button else { return }

        // Refresh tasks before showing
        AppState.shared.refreshTodoStatus()

        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    @objc private func handleSessionTimeUpdated() {
        updateMenuBarDisplay()
    }

    // MARK: - Floating Widget

    private func setupFloatingWidget() {
        floatingPanelController = FloatingPanelController()

        // Only show if enabled in settings
        if AppState.shared.showFloatingWidget {
            floatingPanelController?.show(
                content: FloatingWidgetView()
                    .environmentObject(AppState.shared)
            )
        }
    }

    /// Toggle floating widget visibility
    func toggleFloatingWidget() {
        floatingPanelController?.toggle()
    }

    /// Show or hide the floating widget
    func setFloatingWidgetVisible(_ visible: Bool) {
        if visible {
            floatingPanelController?.show(
                content: FloatingWidgetView()
                    .environmentObject(AppState.shared)
            )
        } else {
            floatingPanelController?.hide()
        }
    }

    @objc private func handleCalendarConnected() {
        print("Flowpoke: Calendar connected, starting refresh timer")
        startCalendarRefresh()
        refreshCalendarAndCheckMeetings()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        stopMonitoring()
        calendarRefreshTimer?.invalidate()
        calendarRefreshTimer = nil
    }

    // MARK: - Initialization

    private func initializeServices() {
        // Initialize database (creates tables if needed)
        _ = DatabaseService.shared

        // Initialize Calendar service (uses macOS Calendar / EventKit)
        let calendarService = CalendarService.shared
        if calendarService.isConnected {
            Task {
                await calendarService.fetchTodayEvents()
            }
            startCalendarRefresh()
        }

        // Initial to-do status refresh
        AppState.shared.refreshTodoStatus()

        print("Flowpoke: Services initialized")
    }

    private func startCalendarRefresh() {
        // Refresh calendar events every 5 minutes
        calendarRefreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.refreshCalendarAndCheckMeetings()
        }
    }

    private func refreshCalendarAndCheckMeetings() {
        let calendarService = CalendarService.shared

        guard calendarService.isConnected else { return }

        Task {
            await calendarService.fetchTodayEvents()

            // Check if currently in a meeting
            await MainActor.run {
                let appState = AppState.shared

                if let currentEvent = appState.currentEvent {
                    // Auto-set meeting mode if we're in a calendar event
                    if appState.focusState == .idle {
                        appState.focusState = .inMeeting
                        print("Flowpoke: Auto-detected meeting: \(currentEvent.title)")
                    }
                } else if appState.focusState == .inMeeting {
                    // Meeting ended, go back to idle
                    appState.focusState = .idle
                    print("Flowpoke: Meeting ended")
                }

                // Check for upcoming meeting alerts (5 min warning)
                if let nextEvent = appState.nextEvent,
                   nextEvent.minutesUntilStart <= 5,
                   nextEvent.minutesUntilStart > 0 {
                    NotificationService.shared.sendUpcomingMeetingAlert(event: nextEvent)
                }
            }
        }
    }

    /// Remove UserDefaults data from old bundle identifiers
    private func cleanUpStaleDomains() {
        let staleDomains = [
            "com.flowpoke.Flowpoke",
            "com.example.FlowPoke",
            "Flowpoke"
        ]
        for domain in staleDomains {
            UserDefaults.standard.removePersistentDomain(forName: domain)
        }
    }

    private func requestPermissions() {
        // Do not auto-prompt Accessibility on launch; prompt only by explicit user action.
        let activityMonitor = ActivityMonitor.shared
        if !activityMonitor.hasAccessibilityPermissions {
            print("Flowpoke: Accessibility permissions missing (no auto-prompt)")
        } else {
            print("Flowpoke: Accessibility permissions granted")
        }

        // Request notification permissions
        NotificationService.shared.requestPermissions()
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            updateMenuBarDisplay()
            button.action = #selector(togglePopover)
            button.target = self
        }

        popover = NSPopover()
        popover?.contentSize = NSSize(width: 280, height: 200)
        popover?.behavior = .transient
        popover?.contentViewController = NSHostingController(
            rootView: MenuBarView()
                .environmentObject(AppState.shared)
        )
    }

    /// Update menu bar to show icon + session time (0 when idle, countdown when active)
    private func updateMenuBarDisplay() {
        guard let button = statusItem?.button else { return }

        let appState = AppState.shared
        let timeText: String
        let isActiveSession: Bool

        // Show session countdown if active session with duration
        if let session = appState.currentSession, session.duration != nil {
            let remaining = Int(appState.sessionTimeRemaining)
            let mins = remaining / 60
            let secs = remaining % 60
            timeText = String(format: "%d:%02d", mins, secs)
            isActiveSession = true
        } else {
            // No active session — show 0
            timeText = "0"
            isActiveSession = false
        }

        // Build attributed string with colored icon + white text
        let iconName = isActiveSession ? "circle.fill" : "circle"
        let iconColor = isActiveSession ? NSColor.systemPurple : NSColor.white

        let attrString = NSMutableAttributedString()

        // Icon as text attachment with color
        let attachment = NSTextAttachment()
        if let image = NSImage(systemSymbolName: iconName, accessibilityDescription: "Flowpoke") {
            let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
                .applying(NSImage.SymbolConfiguration(paletteColors: [iconColor]))
            attachment.image = image.withSymbolConfiguration(config)
        }
        attrString.append(NSAttributedString(attachment: attachment))

        // Time text in white
        let textAttrs: [NSAttributedString.Key: Any] = [.foregroundColor: NSColor.white]
        attrString.append(NSAttributedString(string: " \(timeText)", attributes: textAttrs))

        button.attributedTitle = attrString
        button.image = nil
    }

    @objc func togglePopover() {
        guard let popover = popover, let button = statusItem?.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            // Refresh tasks before showing
            AppState.shared.refreshTodoStatus()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    /// Close the popover (called from MenuBarView when opening Settings)
    func closePopover() {
        popover?.performClose(nil)
    }

    // MARK: - Activity Monitoring

    private func startMonitoring() {
        let monitor = ActivityMonitor.shared

        guard monitor.hasAccessibilityPermissions else {
            print("Flowpoke: Cannot start monitoring - no Accessibility permissions")
            return
        }

        // Monitor active app every second
        monitoringTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.checkActivity()
        }

        print("Flowpoke: Monitoring started")
    }

    private func stopMonitoring() {
        monitoringTimer?.invalidate()
        monitoringTimer = nil
        print("Flowpoke: Monitoring stopped")
    }

    private func checkActivity() {
        let monitor = ActivityMonitor.shared
        monitor.updateCurrentActivity()

        let appState = AppState.shared
        appState.currentApp = monitor.currentApp
        appState.currentWindowTitle = monitor.currentWindowTitle

        // Log activity to database (skip system processes that aren't real user activity)
        let ignoredApps: Set<String> = [
            "loginwindow", "ScreenSaverEngine", "LockScreen",
            "universalAccessAuthWarn", "SecurityAgent", "UserNotificationCenter"
        ]
        if !monitor.currentApp.isEmpty, !ignoredApps.contains(monitor.currentApp) {
            let activity = Activity(
                appName: monitor.currentApp,
                windowTitle: monitor.currentWindowTitle,
                durationSeconds: 1,
                category: monitor.getCurrentAppCategory(),
                sessionId: appState.currentSession?.id
            )
            DatabaseService.shared.saveActivity(activity)
        }

        // Check for distractions if in focus session
        if let session = appState.currentSession, session.isActive {
            checkForDistraction(session: session, currentApp: monitor.currentApp)

            // Check for full screen mode if enabled
            if session.forceFullScreen {
                checkFullScreenMode()
            }
        }
    }

    // MARK: - Full Screen Mode

    private func checkFullScreenMode() {
        let isCurrentlyFullScreen = isAnyWindowFullScreen()

        if wasInFullScreen && !isCurrentlyFullScreen && !fullScreenNudgeShown {
            // User left full screen - show nudge
            showFullScreenNudge()
            fullScreenNudgeShown = true

            // Reset after a delay so we can nudge again if they leave again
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

            // Check if window is full screen by comparing bounds to screen
            if let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
               let screen = NSScreen.main {
                let windowWidth = bounds["Width"] ?? 0
                let windowHeight = bounds["Height"] ?? 0
                let screenFrame = screen.frame

                // Consider it full screen if window covers most of the screen
                let isFullScreen = windowWidth >= screenFrame.width - 10 &&
                                   windowHeight >= screenFrame.height - 50

                if isFullScreen {
                    return true
                }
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

    private func checkForDistraction(session: FocusSession, currentApp: String) {
        let appState = AppState.shared
        let monitor = ActivityMonitor.shared

        // Check if we're on a break
        if let breakEnd = breakEndTime, Date() < breakEnd {
            // Still on break, don't alert
            return
        } else if breakEndTime != nil {
            // Break ended
            breakEndTime = nil
        }

        let isAllowed = monitor.isCurrentAppAllowed(allowedApps: session.allowedApps)

        if !isAllowed {
            // We're in a non-allowed app
            if !appState.isDistracted {
                // Just started being distracted - show first alert immediately
                appState.isDistracted = true
                appState.distractionStartTime = Date()
                appState.undisturbedFocusStart = nil  // Deep flow broken
                alertLevel = .first
                lastAlertTime = Date()
                showEscalatingAlert(app: currentApp, duration: 0)
            }

            // Update distraction duration
            if let startTime = appState.distractionStartTime {
                appState.distractionDuration = Date().timeIntervalSince(startTime)

                // Check for escalation
                checkAlertEscalation(app: currentApp, duration: appState.distractionDuration)
            }

            // Update distraction time stats
            appState.todayDistractionTime += 1
            // Periodically save to UserDefaults (every 10 seconds)
            if Int(appState.todayDistractionTime) % 10 == 0 {
                appState.saveDistractionTime()
            }
        } else {
            // We're in an allowed app - increment focus time
            appState.todayFocusTime += 1
            // Focus time is also tracked via database activities, but we track in-memory for responsiveness

            // We're back in an allowed app
            if appState.isDistracted {
                // Track this as last productive app
                appState.lastProductiveApp = currentApp

                // Reset distraction state
                appState.isDistracted = false
                appState.distractionDuration = 0
                appState.distractionStartTime = nil
                appState.distractionAlertSent = false
                appState.undisturbedFocusStart = Date()  // Restart deep flow timer

                // Dismiss any active alert and reset escalation
                AlertController.shared.dismiss()
                alertLevel = .first
                lastAlertTime = nil
            } else {
                // Track productive app even when not coming from distraction
                appState.lastProductiveApp = currentApp
            }
        }
    }

    private func checkAlertEscalation(app: String, duration: TimeInterval) {
        let appState = AppState.shared

        guard let lastAlert = lastAlertTime else { return }
        let timeSinceLastAlert = Date().timeIntervalSince(lastAlert)

        switch alertLevel {
        case .first:
            // Check if it's time for second alert
            let secondDelay = Double(appState.alertSecondDelaySeconds)
            if timeSinceLastAlert >= secondDelay {
                alertLevel = .second
                lastAlertTime = Date()
                showEscalatingAlert(app: app, duration: duration)
            }

        case .second:
            // Check if it's time for third alert
            let thirdDelay = Double(appState.alertThirdDelayMinutes * 60)
            if timeSinceLastAlert >= thirdDelay {
                alertLevel = .third
                lastAlertTime = Date()
                showEscalatingAlert(app: app, duration: duration)
            }

        case .third:
            // Already at max level, keep showing persistent alert
            // Update the duration display periodically
            if timeSinceLastAlert >= 10 {
                lastAlertTime = Date()
                showEscalatingAlert(app: app, duration: duration)
            }
        }
    }

    private func showEscalatingAlert(app: String, duration: TimeInterval) {
        let appState = AppState.shared

        AlertController.shared.showAlert(
            appName: app,
            duration: duration,
            level: alertLevel,
            breakMinutes: appState.breakDurationMinutes,
            onBackToWork: { [weak self] in
                self?.handleBackToWork()
            },
            onTakeBreak: { [weak self] in
                self?.handleTakeBreak()
            },
            onAllowApp: { [weak self] in
                self?.handleAllowApp(app)
            }
        )

        appState.currentAlertLevel = alertLevel.rawValue
        appState.distractionAlertSent = true
    }

    private func handleAllowApp(_ app: String) {
        let appState = AppState.shared

        // Add the app to the current session's allowed list
        appState.addAppToCurrentSession(app)

        // Reset alert state
        alertLevel = .first
        lastAlertTime = nil
        appState.currentAlertLevel = 0

        print("Flowpoke: Allowed \(app) for this session")
    }

    private func handleBackToWork() {
        let appState = AppState.shared

        // Switch to last productive app
        if !appState.lastProductiveApp.isEmpty {
            switchToApp(named: appState.lastProductiveApp)
        }

        // Reset alert state
        alertLevel = .first
        lastAlertTime = nil
        appState.currentAlertLevel = 0
    }

    private func handleTakeBreak() {
        let appState = AppState.shared

        // Set break end time
        let breakMinutes = appState.breakDurationMinutes
        breakEndTime = Date().addingTimeInterval(Double(breakMinutes * 60))

        // Reset alert state (will resume after break)
        alertLevel = .first
        lastAlertTime = nil
        appState.currentAlertLevel = 0

        print("Flowpoke: Taking \(breakMinutes) minute break until \(breakEndTime!)")
    }

    private func switchToApp(named appName: String) {
        let workspace = NSWorkspace.shared
        let apps = workspace.runningApplications

        // Find the app by name
        if let app = apps.first(where: { $0.localizedName == appName }) {
            app.activate(options: [.activateIgnoringOtherApps])
            print("Flowpoke: Switched to \(appName)")
        } else {
            print("Flowpoke: Could not find app '\(appName)' to switch to")
        }
    }

    // MARK: - Menu Bar Icon

    func updateMenuBarIcon(state: FocusState) {
        guard let button = statusItem?.button else { return }

        let symbolName: String
        var tintColor: NSColor = .labelColor

        switch state {
        case .idle:
            symbolName = "circle.dotted"
        case .focusing:
            symbolName = "circle.fill"
            tintColor = .systemPurple
        case .onBreak:
            symbolName = "pause.circle.fill"
            tintColor = .systemOrange
        case .inMeeting:
            symbolName = "video.circle.fill"
            tintColor = .systemBlue
        }

        if let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Flowpoke - \(state.rawValue)") {
            let config = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
            let configuredImage = image.withSymbolConfiguration(config)
            button.image = configuredImage
            button.contentTintColor = tintColor
        }
    }
}

enum FocusState: String {
    case idle = "Idle"
    case focusing = "Focusing"
    case onBreak = "On Break"
    case inMeeting = "In Meeting"
}
