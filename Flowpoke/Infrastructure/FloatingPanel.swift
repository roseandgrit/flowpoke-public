import SwiftUI
import AppKit

/// A floating panel that stays above other windows and can be dragged around.
/// - Floats above normal windows (`.floating` level)
/// - Hides during fullscreen apps
/// - Saves position to UserDefaults
/// - Relocates to primary screen if saved position is off-screen
class FloatingPanel: NSPanel {

    // MARK: - Debug Logging

    private static func debugLog(_ message: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(timestamp)] \(message)\n"
        let path = NSHomeDirectory() + "/.flowpoke-debug.log"
        if let handle = FileHandle(forWritingAtPath: path) {
            handle.seekToEndOfFile()
            handle.write(line.data(using: .utf8)!)
            handle.closeFile()
        } else {
            FileManager.default.createFile(atPath: path, contents: line.data(using: .utf8))
        }
    }

    // MARK: - Position Persistence

    private static let positionKey = "flowpoke.widget.position"
    private static let screenIDKey = "flowpoke.widget.screenID"
    private var lastSavedOrigin: NSPoint?
    private var savePositionDebouncer: Timer?
    private var isInitializing: Bool = true  // Prevent position save during init
    var isResizingForExpansion: Bool = false  // Don't save position during expand/collapse
    var preExpansionOrigin: NSPoint?  // Snap back here on collapse

    // MARK: - Click Handling

    var onClickInRightArea: (() -> Void)?
    private var mouseDownLocation: NSPoint?
    private var mouseDownTime: Date?


    // MARK: - Initialization

    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 240, height: 80),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )

        // Panel behavior
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false  // SwiftUI handles shadows
        isMovableByWindowBackground = true  // Enable native dragging

        // Ensure no title bar artifacts
        titlebarAppearsTransparent = true
        titleVisibility = .hidden

        // Collection behaviors for proper handling
        collectionBehavior = [
            .canJoinAllSpaces,      // Show on all spaces
            .fullScreenAuxiliary,   // Hide during fullscreen
            .stationary             // Don't move with space switches
        ]

        // Don't show in Dock or app switcher
        isExcludedFromWindowsMenu = true

        // Set content
        contentViewController = NSHostingController(rootView: AnyView(EmptyView()))
        self.contentView = contentView

        // Force transparency on content view layer
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = .clear
        contentView.layer?.borderWidth = 0
        contentView.layer?.borderColor = nil
        contentView.layer?.isOpaque = false
        contentView.layer?.masksToBounds = false

        // Migrate from old relative coordinates (0.0-1.0) to absolute pixels
        Self.migratePositionIfNeeded()

        // Restore position or default to bottom-left
        restorePosition()

        // Allow position saving after a short delay (after SwiftUI settles)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.isInitializing = false
            Self.debugLog("Flowpoke: Initialization complete, position saving enabled")
        }

        // Observe screen changes
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )

        // Observe window moves (native dragging bypasses setFrameOrigin override)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidMove),
            name: NSWindow.didMoveNotification,
            object: self
        )
    }

    @objc private func windowDidMove(_ notification: Notification) {
        debouncedSavePosition()
    }

    // MARK: - Position Management

    /// One-time migration: old saves used relative coords (0.0-1.0), new uses absolute pixels.
    /// If saved values look like relative coords, clear them so we fall back to default bottom-left.
    private static func migratePositionIfNeeded() {
        let defaults = UserDefaults.standard
        guard defaults.object(forKey: positionKey + ".migrated") == nil else { return }
        defaults.set(true, forKey: positionKey + ".migrated")
        defaults.synchronize()

        if let x = defaults.object(forKey: positionKey + ".x") as? Double,
           let y = defaults.object(forKey: positionKey + ".y") as? Double {
            // Relative coords are 0.0-1.0 (or slightly negative). Absolute coords are 20+.
            if abs(x) <= 1.5 && abs(y) <= 1.5 {
                defaults.removeObject(forKey: positionKey + ".x")
                defaults.removeObject(forKey: positionKey + ".y")
                defaults.removeObject(forKey: screenIDKey)
                defaults.synchronize()
                Self.debugLog("Flowpoke: Migrated from relative to absolute positioning (cleared stale coords)")
            }
        }
    }

    /// Save current position to UserDefaults (absolute pixel coordinates)
    func savePosition() {
        guard let screen = self.screen ?? NSScreen.main else { return }

        let defaults = UserDefaults.standard
        defaults.set(Double(frame.origin.x), forKey: Self.positionKey + ".x")
        defaults.set(Double(frame.origin.y), forKey: Self.positionKey + ".y")
        defaults.set(screen.displayID, forKey: Self.screenIDKey)
        defaults.synchronize()  // Force flush — pkill -9 during deploys can lose unflushed data
    }

    /// Restore position from UserDefaults or default to bottom-left
    private func restorePosition() {
        let widgetWidth: CGFloat = 320
        let blobMode = UserDefaults.standard.bool(forKey: "blobOnlyMode")
        let widgetHeight: CGFloat = blobMode ? 180 : 74

        let defaults = UserDefaults.standard
        defaults.synchronize()  // Force read from cfprefsd
        let savedX = defaults.object(forKey: Self.positionKey + ".x") as? Double
        let savedY = defaults.object(forKey: Self.positionKey + ".y") as? Double
        let savedScreenID = defaults.object(forKey: Self.screenIDKey) as? Int
        Self.debugLog("Flowpoke: restorePosition reading: x=\(savedX as Any), y=\(savedY as Any), screen=\(savedScreenID as Any)")

        // Try to restore saved absolute position
        if let absX = savedX, let absY = savedY, let screenID = savedScreenID {
            let x = CGFloat(absX)
            let y = CGFloat(absY)

            // Validate against full screen frame (not visibleFrame) since the widget
            // is a floating panel that can sit over the Dock and menu bar
            let testPoint = NSPoint(x: x + widgetWidth/2, y: y + widgetHeight/2)

            // Check saved screen first
            if let savedScreen = NSScreen.screens.first(where: { $0.displayID == screenID }),
               savedScreen.frame.contains(testPoint) {
                let newFrame = NSRect(x: x, y: y, width: widgetWidth, height: widgetHeight)
                setFrame(newFrame, display: true)
                lastSavedOrigin = NSPoint(x: x, y: y)
                Self.debugLog("Flowpoke: Restored widget to (\(Int(x)), \(Int(y))) on screen \(screenID)")
                return
            }

            // Check ANY screen (in case screen IDs changed)
            if NSScreen.screens.contains(where: { $0.frame.contains(testPoint) }) {
                let newFrame = NSRect(x: x, y: y, width: widgetWidth, height: widgetHeight)
                setFrame(newFrame, display: true)
                lastSavedOrigin = NSPoint(x: x, y: y)
                Self.debugLog("Flowpoke: Restored widget to (\(Int(x)), \(Int(y))) on different screen")
                return
            }

            // Position is off all screens - clear stale data
            defaults.removeObject(forKey: Self.positionKey + ".x")
            defaults.removeObject(forKey: Self.positionKey + ".y")
            defaults.removeObject(forKey: Self.screenIDKey)
            Self.debugLog("Flowpoke: Cleared stale position (off-screen)")
        }

        // Default to bottom-left of main screen
        let mainScreen = NSScreen.main ?? NSScreen.screens.first!
        let visibleFrame = mainScreen.visibleFrame
        let x = visibleFrame.minX + 20
        let y = visibleFrame.minY + 20
        let newFrame = NSRect(x: x, y: y, width: widgetWidth, height: widgetHeight)
        setFrame(newFrame, display: true)
        lastSavedOrigin = NSPoint(x: x, y: y)
        Self.debugLog("Flowpoke: Widget default position at (\(Int(x)), \(Int(y))), visibleFrame.minY=\(Int(visibleFrame.minY))")
    }

    @objc private func screenDidChange() {
        guard let mainScreen = NSScreen.main else { return }

        // Check if widget center is within the FULL frame of ANY screen.
        // Use .frame not .visibleFrame — the widget is a floating panel that
        // can sit over the Dock/menu bar, so visibleFrame gives false negatives.
        let widgetCenter = NSPoint(x: frame.midX, y: frame.midY)
        let isOnAnyScreen = NSScreen.screens.contains { screen in
            screen.frame.contains(widgetCenter)
        }

        if !isOnAnyScreen {
            // Relocate to bottom-left of main screen
            let visibleFrame = mainScreen.visibleFrame
            let x = visibleFrame.minX + 20
            let y = visibleFrame.minY + 20
            setFrameOrigin(NSPoint(x: x, y: y))
            Self.debugLog("Flowpoke: Widget relocated to bottom-left after display change")
        }
    }

    // MARK: - Screen Clamping

    /// Ensure the widget stays within the visible screen area
    func clampToScreen() {
        guard let screen = self.screen ?? NSScreen.main else { return }
        let visibleFrame = screen.visibleFrame
        var newOrigin = frame.origin

        if frame.maxX > visibleFrame.maxX {
            newOrigin.x = visibleFrame.maxX - frame.width
        }
        if newOrigin.x < visibleFrame.origin.x {
            newOrigin.x = visibleFrame.origin.x
        }
        if frame.maxY > visibleFrame.maxY {
            newOrigin.y = visibleFrame.maxY - frame.height
        }
        if newOrigin.y < visibleFrame.origin.y {
            newOrigin.y = visibleFrame.origin.y
        }

        if newOrigin != frame.origin {
            setFrameOrigin(newOrigin)
        }
    }

    // MARK: - Window Behavior

    /// Only accept key window status when expanded (text fields need it).
    /// When collapsed, refuse key so we don't steal focus from other apps.
    var isExpandedForKey: Bool = false
    override var canBecomeKey: Bool { isExpandedForKey }
    override var canBecomeMain: Bool { false }

    // Save position when window moves (handles native drag)
    override func setFrameOrigin(_ point: NSPoint) {
        Self.debugLog("Flowpoke: setFrameOrigin(\(Int(point.x)), \(Int(point.y))) init=\(isInitializing) resize=\(isResizingForExpansion)")
        super.setFrameOrigin(point)
        debouncedSavePosition()
    }

    override func setFrame(_ frameRect: NSRect, display flag: Bool) {
        Self.debugLog("Flowpoke: setFrame(\(Int(frameRect.origin.x)), \(Int(frameRect.origin.y)), \(Int(frameRect.size.width)), \(Int(frameRect.size.height))) init=\(isInitializing) resize=\(isResizingForExpansion)")
        super.setFrame(frameRect, display: flag)
        debouncedSavePosition()
    }

    /// Debounced position save to avoid excessive writes during drag
    private func debouncedSavePosition() {
        // Don't save during initialization or expand/collapse animations
        guard !isInitializing, !isResizingForExpansion else { return }

        savePositionDebouncer?.invalidate()
        let timer = Timer(timeInterval: 0.5, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            // Only save if position actually changed
            if self.lastSavedOrigin != self.frame.origin {
                self.lastSavedOrigin = self.frame.origin
                self.savePosition()
                Self.debugLog("Flowpoke: Position saved at (\(Int(self.frame.origin.x)), \(Int(self.frame.origin.y)))")
            }
        }
        // Use .common mode so timer fires during native drag (eventTracking mode)
        RunLoop.current.add(timer, forMode: .common)
        savePositionDebouncer = timer
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // Manual mouse handling for click vs drag detection
    func handleMouseDown(with event: NSEvent) {
        let startScreenLocation = NSEvent.mouseLocation
        var lastScreenLocation = startScreenLocation
        let clickThreshold: CGFloat = 20.0  // Generous threshold for testing

        // Track mouse until released
        while true {
            guard let nextEvent = NSApp.nextEvent(
                matching: [.leftMouseUp, .leftMouseDragged],
                until: .distantFuture,
                inMode: .eventTracking,
                dequeue: true
            ) else { continue }

            let currentScreenLocation = NSEvent.mouseLocation

            if nextEvent.type == .leftMouseDragged {
                // Move the window as user drags
                let deltaX = currentScreenLocation.x - lastScreenLocation.x
                let deltaY = currentScreenLocation.y - lastScreenLocation.y
                setFrameOrigin(NSPoint(x: frame.origin.x + deltaX, y: frame.origin.y + deltaY))
                lastScreenLocation = currentScreenLocation
            }

            if nextEvent.type == .leftMouseUp {
                // Check total distance from start
                let totalDistance = hypot(
                    currentScreenLocation.x - startScreenLocation.x,
                    currentScreenLocation.y - startScreenLocation.y
                )

                // Post notification to open popover - this escapes the event tracking context
                if totalDistance < clickThreshold {
                    NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
                }

                if totalDistance >= clickThreshold {
                    // Was a drag - clamp to screen bounds then save
                    clampToScreen()
                    savePosition()
                }
                break
            }
        }
    }

    // Prevent zoom (crashes borderless panels)
    override func performZoom(_ sender: Any?) {}
    override func zoom(_ sender: Any?) {}
}

// MARK: - Screen Extension

private extension NSScreen {
    /// Unique identifier for this screen
    var displayID: Int {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return deviceDescription[key] as? Int ?? 0
    }
}

// MARK: - Transparent Hosting View

/// Custom NSHostingView that ensures full transparency and allows native window dragging
class TransparentHostingView<Content: View>: NSHostingView<Content> {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Ensure transparency after moving to window
        window?.backgroundColor = .clear
        window?.isOpaque = false
    }

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { true }  // Allow native dragging

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        dirtyRect.fill()
        super.draw(dirtyRect)
    }
}

// MARK: - Non-Dragging Area

/// NSView that prevents mouse-down from triggering window drag.
/// Wrap SwiftUI content that needs its own drag gestures (e.g. task reorder).
private class NoDragView: NSView {
    override var mouseDownCanMoveWindow: Bool { false }
}

/// SwiftUI wrapper: content inside this won't trigger window-background dragging,
/// so onDrag/onDrop and other gestures work correctly in floating panels.
struct WindowDragDisabled<Content: View>: NSViewRepresentable {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    func makeNSView(context: Context) -> NSView {
        let host = NSHostingView(rootView: content)
        host.translatesAutoresizingMaskIntoConstraints = false

        let container = NoDragView()
        container.addSubview(host)
        NSLayoutConstraint.activate([
            host.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            host.topAnchor.constraint(equalTo: container.topAnchor),
            host.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        return container
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let host = nsView.subviews.first as? NSHostingView<Content> {
            host.rootView = content
        }
    }
}

// MARK: - Clickable Overlay View

/// A transparent view that captures clicks without allowing window dragging
/// This is used to create a clickable area on the floating widget
class ClickableOverlayView: NSView {
    var onClick: (() -> Void)?

    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        onClick?()
    }

    override func draw(_ dirtyRect: NSRect) {
        // Fully transparent - just captures clicks
        NSColor.clear.setFill()
        dirtyRect.fill()
    }
}

// MARK: - FloatingPanelController

/// Controller to manage the floating panel with SwiftUI content
class FloatingPanelController {
    private var panel: FloatingPanel?
    private var hostingView: NSView?
    private var opacityTimer: Timer?
    private var lastOpacity: Double = 0.95
    private var expandedObserver: NSObjectProtocol?

    init() {
        // Observe widget expansion changes
        expandedObserver = NotificationCenter.default.addObserver(
            forName: .widgetExpandedChanged,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleExpandedChange(notification)
        }
    }

    deinit {
        opacityTimer?.invalidate()
        if let observer = expandedObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    private func handleExpandedChange(_ notification: Notification) {
        guard let panel = panel,
              let userInfo = notification.userInfo,
              let height = userInfo["height"] as? CGFloat else { return }

        let isExpanded = userInfo["expanded"] as? Bool ?? false
        panel.isExpandedForKey = isExpanded

        // Suppress position saves during the entire resize animation
        panel.isResizingForExpansion = true

        let isExpanding = height > panel.frame.height
        if isExpanding {
            // Remember where we were so we can snap back on collapse
            panel.preExpansionOrigin = panel.frame.origin
        }

        // Animate the panel size change
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.3
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)

            var newFrame = panel.frame

            if !isExpanding, let savedOrigin = panel.preExpansionOrigin {
                // Collapsing — snap back to pre-expansion position
                newFrame.origin = savedOrigin
                newFrame.size.height = height
            } else {
                // Expanding — clamp to screen bounds
                newFrame.size.height = height

                if let screen = panel.screen ?? NSScreen.main {
                    let visibleFrame = screen.visibleFrame

                    if newFrame.maxY > visibleFrame.maxY {
                        newFrame.origin.y = visibleFrame.maxY - newFrame.size.height
                    }
                    if newFrame.origin.y < visibleFrame.origin.y {
                        newFrame.origin.y = visibleFrame.origin.y
                    }
                    if newFrame.maxX > visibleFrame.maxX {
                        newFrame.origin.x = visibleFrame.maxX - newFrame.size.width
                    }
                    if newFrame.origin.x < visibleFrame.origin.x {
                        newFrame.origin.x = visibleFrame.origin.x
                    }
                }
            }

            panel.animator().setFrame(newFrame, display: true)
        }, completionHandler: { [weak panel] in
            panel?.isResizingForExpansion = false
            if !isExpanding {
                panel?.preExpansionOrigin = nil
            }
        })
    }

    private func startOpacityTimer() {
        guard opacityTimer == nil else { return }
        opacityTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            self?.checkOpacity()
        }
        RunLoop.current.add(opacityTimer!, forMode: .common)
    }

    private func checkOpacity() {
        guard let panel = panel else { return }

        let opacity = UserDefaults.standard.double(forKey: "widgetOpacity")
        let effectiveOpacity = opacity > 0 ? opacity : 0.95

        // Only update if changed
        if abs(effectiveOpacity - lastOpacity) > 0.01 {
            lastOpacity = effectiveOpacity
            panel.alphaValue = effectiveOpacity
        }
    }

    /// Show the floating panel with given SwiftUI content
    func show<Content: View>(content: Content) {
        if panel == nil {
            let hostingView = TransparentHostingView(rootView: content)
            hostingView.wantsLayer = true
            hostingView.layer?.backgroundColor = .clear
            hostingView.layer?.isOpaque = false

            self.hostingView = hostingView
            panel = FloatingPanel(contentView: hostingView)

            // Set click handler on panel
            panel?.onClickInRightArea = {
                if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
                    appDelegate.togglePopover()
                }
            }

            // Apply initial opacity from saved setting
            let savedOpacity = UserDefaults.standard.double(forKey: "widgetOpacity")
            lastOpacity = savedOpacity > 0 ? savedOpacity : 0.95
            panel?.alphaValue = lastOpacity

            // Start the opacity timer now that panel exists
            startOpacityTimer()
        }

        panel?.orderFront(nil)
    }

    /// Hide the floating panel
    func hide() {
        panel?.orderOut(nil)
    }

    /// Toggle visibility
    func toggle() {
        if panel?.isVisible == true {
            hide()
        } else {
            panel?.orderFront(nil)
        }
    }

    /// Get the panel window (for positioning alerts relative to it)
    var window: NSWindow? { panel }
}
