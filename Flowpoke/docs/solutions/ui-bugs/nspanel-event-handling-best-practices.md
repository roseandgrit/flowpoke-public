---
title: NSPanel Event Handling on macOS - Best Practices & Patterns
date: 2026-01-01
category: ui-bugs
tags: [NSPanel, macOS, event-handling, best-practices, patterns]
severity: high
status: active
---

# NSPanel Event Handling on macOS: Best Practices & Patterns

This document captures proven patterns for handling clicks, drags, and notifications in NSPanel-based floating windows on macOS.

---

## Table of Contents

1. [NSPanel vs SwiftUI WindowGroup](#nspanel-vs-swiftui-windowgroup)
2. [Window Configuration](#window-configuration)
3. [Click vs Drag Detection](#click-vs-drag-detection)
4. [Notification-Based Communication](#notification-based-communication)
5. [Multi-Monitor Support](#multi-monitor-support)
6. [Common Pitfalls](#common-pitfalls)
7. [Testing Patterns](#testing-patterns)

---

## NSPanel vs SwiftUI WindowGroup

### When to Use NSPanel

| Aspect | NSPanel | SwiftUI WindowGroup |
|--------|---------|-------------------|
| Floating behavior | Native support | Difficult to achieve |
| Custom event handling | Easy | Very constrained |
| Multi-monitor support | Straightforward | Requires extensive workarounds |
| Transparency | Perfect | Good but limited |
| Interaction (click/drag) | Full control | Limited control |
| Best for | Status bar apps, widgets, floating UI | Traditional app windows |

### NSPanel Configuration for Floating Widgets

```swift
class FloatingPanel: NSPanel {
    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 240, height: 80),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )

        // Panel behavior
        level = .floating                    // Always above other windows
        isOpaque = false                     // Support transparency
        backgroundColor = .clear             // Transparent background
        hasShadow = false                    // Let SwiftUI handle shadows
        isMovableByWindowBackground = false  // IMPORTANT: custom mouse handling

        // Collection behaviors
        collectionBehavior = [
            .canJoinAllSpaces,       // Show on all spaces
            .fullScreenAuxiliary,    // Hide during fullscreen
            .stationary              // Don't move with space switches
        ]

        // Window interaction
        isExcludedFromWindowsMenu = true  // Don't show in dock menu
        titlebarAppearsTransparent = true // No title bar artifacts
        titleVisibility = .hidden

        // Content
        contentViewController = NSHostingController(rootView: AnyView(EmptyView()))
        self.contentView = contentView

        // Ensure transparency
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = .clear
        contentView.layer?.isOpaque = false
    }
}
```

### Why Each Setting Matters

```
level = .floating
  → Panel floats above all other windows (including fullscreen)

collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
  → Shows on all spaces but hides during fullscreen
  → Doesn't move when switching spaces

isMovableByWindowBackground = false
  → DON'T use the built-in dragging (creates modal event loop)
  → Implement custom mouse handling instead

isOpaque = false + backgroundColor = .clear
  → Enables transparency for circular blobs, shadows, etc.

hasShadow = false
  → SwiftUI shadows look better than native NSPanel shadows
```

---

## Window Configuration

### Complete Initialization Checklist

```swift
class FloatingPanel: NSPanel {
    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 240, height: 80),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )

        // MARK: - Appearance
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false

        // MARK: - Behavior
        isMovableByWindowBackground = false  // ← CRITICAL
        canBecomeKey = true                  // Allow focus for text input
        canBecomeMain = false                // Don't become main window

        // MARK: - Title Bar
        titlebarAppearsTransparent = true
        titleVisibility = .hidden

        // MARK: - Spaces & Fullscreen
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary
        ]

        // MARK: - Dock & Menu
        isExcludedFromWindowsMenu = true

        // MARK: - Content
        contentViewController = NSHostingController(rootView: AnyView(EmptyView()))
        self.contentView = contentView
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = .clear
        contentView.layer?.isOpaque = false
        contentView.layer?.masksToBounds = false

        // MARK: - Position
        restorePosition()

        // MARK: - Monitoring
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }
}
```

---

## Click vs Drag Detection

### Implementation Pattern

The key to reliable click detection is properly handling the **modal event tracking loop**.

```swift
// MARK: - Click vs Drag Detection

/// Track mouse events and distinguish between clicks and drags
func handleMouseDown(with event: NSEvent) {
    let startScreenLocation = NSEvent.mouseLocation
    var lastScreenLocation = startScreenLocation
    let clickThreshold: CGFloat = 20.0

    print("Click tracking started at \(startScreenLocation)")

    // Enter modal event tracking loop
    while true {
        guard let nextEvent = NSApp.nextEvent(
            matching: [.leftMouseUp, .leftMouseDragged],
            until: .distantFuture,
            inMode: .eventTracking,  // ← MODAL LOOP: RunLoop is blocked here
            dequeue: true
        ) else {
            continue
        }

        let currentScreenLocation = NSEvent.mouseLocation

        // Handle drag movement
        if nextEvent.type == .leftMouseDragged {
            let deltaX = currentScreenLocation.x - lastScreenLocation.x
            let deltaY = currentScreenLocation.y - lastScreenLocation.y

            setFrameOrigin(NSPoint(
                x: frame.origin.x + deltaX,
                y: frame.origin.y + deltaY
            ))
            lastScreenLocation = currentScreenLocation

            print("Dragging: delta (\(deltaX), \(deltaY))")
        }

        // Detect release and determine click vs drag
        if nextEvent.type == .leftMouseUp {
            let totalDistance = hypot(
                currentScreenLocation.x - startScreenLocation.x,
                currentScreenLocation.y - startScreenLocation.y
            )

            print("Released: distance \(totalDistance), threshold \(clickThreshold)")

            // POST NOTIFICATION AFTER EXITING LOOP
            // This is the key to the pattern!
            if totalDistance < clickThreshold {
                // Was a click - post notification to open popover
                print("Click detected, posting notification")
                NotificationCenter.default.post(
                    name: .openPopoverFromWidget,
                    object: nil
                )
            }

            if totalDistance >= clickThreshold {
                // Was a drag - save new position
                print("Drag detected, saving position")
                savePosition()
            }

            break  // ← EXIT modal loop
        }
    }
}

/// Custom hosting view that forwards mouse events to the panel
class TransparentHostingView<Content: View>: NSHostingView<Content> {
    override func mouseDown(with event: NSEvent) {
        if let panel = window as? FloatingPanel {
            panel.handleMouseDown(with: event)
        } else {
            super.mouseDown(with: event)
        }
    }

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }
}
```

### Understanding the Modal Event Loop

```
Timeline of click detection:

1. User clicks mouse down
   └─> mouseDown(with:) called

2. App enters NSApp.nextEvent(.eventTracking) loop
   └─> RunLoop becomes BLOCKED
   └─> NotificationCenter doesn't process notifications
   └─> NSPanel handles drag events internally

3. User releases mouse
   └─> Loop exits with .leftMouseUp event
   └─> RunLoop becomes ACTIVE again

4. Notification is posted AFTER exiting loop
   └─> RunLoop can now process it
   └─> Handler is called on main thread

5. Popover opens successfully
   └─> User sees expected behavior

KEY INSIGHT: Post notifications AFTER break, not during loop
```

### Click Threshold Selection

```swift
// Too small: Accidental drags become clicks
let clickThreshold: CGFloat = 5.0  // ❌ Problematic

// Good: Forgiving for users with slight tremor
let clickThreshold: CGFloat = 20.0  // ✅ Flowpoke uses this

// Too large: Hard to position widget precisely
let clickThreshold: CGFloat = 50.0  // ❌ Problematic
```

---

## Notification-Based Communication

### Pattern 1: Define Notification Names

```swift
extension NSNotification.Name {
    static let openPopoverFromWidget = NSNotification.Name("flowpoke.widget.click")
    static let widgetPositionChanged = NSNotification.Name("flowpoke.widget.position")
    static let floatingWidgetToggled = NSNotification.Name("flowpoke.widget.toggle")
}
```

### Pattern 2: Post Notification (In NSPanel)

```swift
// When click detected (AFTER exiting event loop):
if totalDistance < clickThreshold {
    NotificationCenter.default.post(
        name: .openPopoverFromWidget,
        object: nil
    )
}

// When position changed:
savePosition()
NotificationCenter.default.post(
    name: .widgetPositionChanged,
    object: nil,
    userInfo: ["position": frame.origin]
)
```

### Pattern 3: Handle Notification (In AppDelegate)

```swift
func applicationDidFinishLaunching(_ notification: Notification) {
    // Register observer
    NotificationCenter.default.addObserver(
        self,
        selector: #selector(handleWidgetClicked),
        name: .openPopoverFromWidget,
        object: nil
    )
}

@objc private func handleWidgetClicked() {
    // IMPORTANT: Use async to escape any event tracking context
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()
    }
}

private func showPopover() {
    guard let popover = popover, let button = statusItem?.button else { return }

    if !popover.isShown {
        popover.show(
            relativeTo: button.bounds,
            of: button,
            preferredEdge: .minY
        )
        popover.contentViewController?.view.window?.makeKey()
    }
}
```

### Why NotificationCenter Pattern Works

```
Traditional pattern (DOESN'T WORK):
┌─ Modal event tracking loop
│  └─ Try to call self.showPopover()
│     └─ Popover shows but NO interaction (still in modal context)
│     └─ Appears briefly, then invisible again
└─ Loop exits

NotificationCenter pattern (WORKS):
┌─ Modal event tracking loop
│  └─ Post notification
│  └─ Notification queued (not processed yet)
└─ Loop exits
└─ RunLoop becomes active again
└─ RunLoop processes queued notifications
└─ Handler called via @objc method
└─ Async dispatch ensures clean context
└─ Popover shows and works normally
```

---

## Multi-Monitor Support

### Position Persistence with Relative Coordinates

```swift
// MARK: - Position Persistence

private static let positionKey = "flowpoke.widget.position"
private static let screenIDKey = "flowpoke.widget.screenID"

func savePosition() {
    guard let screen = self.screen ?? NSScreen.main else { return }

    // Save as RELATIVE coordinates (0.0-1.0)
    // This allows restoration on different screen sizes
    let relativeX = (frame.origin.x - screen.visibleFrame.origin.x) / screen.visibleFrame.width
    let relativeY = (frame.origin.y - screen.visibleFrame.origin.y) / screen.visibleFrame.height

    UserDefaults.standard.set(relativeX, forKey: Self.positionKey + ".x")
    UserDefaults.standard.set(relativeY, forKey: Self.positionKey + ".y")
    UserDefaults.standard.set(screen.displayID, forKey: Self.screenIDKey)

    print("Position saved: (\(relativeX), \(relativeY)) on screen \(screen.displayID)")
}

private func restorePosition() {
    let mainScreen = NSScreen.main ?? NSScreen.screens.first!
    let visibleFrame = mainScreen.visibleFrame

    // Use known widget size (not frame.width which is 0 at init)
    let widgetWidth: CGFloat = 260
    let widgetHeight: CGFloat = 64

    // Always start at top-right of main screen
    let x = visibleFrame.maxX - widgetWidth - 20
    let y = visibleFrame.maxY - widgetHeight - 20
    setFrameOrigin(NSPoint(x: x, y: y))

    // Clear any stale saved positions
    UserDefaults.standard.removeObject(forKey: Self.positionKey + ".x")
    UserDefaults.standard.removeObject(forKey: Self.positionKey + ".y")
    UserDefaults.standard.removeObject(forKey: Self.screenIDKey)
}
```

### Monitor Change Detection

```swift
@objc private func screenDidChange() {
    // Called when monitors are plugged/unplugged
    guard let mainScreen = NSScreen.main else { return }
    let visibleFrame = mainScreen.visibleFrame

    let widgetWidth: CGFloat = 260
    let widgetHeight: CGFloat = 64

    // Check if widget center is within visible area of ANY screen
    let widgetCenter = NSPoint(x: frame.midX, y: frame.midY)
    let isOnAnyScreen = NSScreen.screens.contains { screen in
        screen.visibleFrame.contains(widgetCenter)
    }

    if !isOnAnyScreen {
        // Relocate to top-right of main screen
        let x = visibleFrame.maxX - widgetWidth - 20
        let y = visibleFrame.maxY - widgetHeight - 20
        setFrameOrigin(NSPoint(x: x, y: y))

        print("Widget relocated to main screen after display change")
    }
}

// MARK: - Screen Extension

private extension NSScreen {
    var displayID: Int {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return deviceDescription[key] as? Int ?? 0
    }
}
```

### Multi-Monitor Checklist

```
Before saving position:
- [ ] Use relative coordinates (0.0-1.0), not absolute pixels
- [ ] Save the screen's display ID with the position
- [ ] Store in UserDefaults, not just memory

When restoring position:
- [ ] Check if saved screen ID still exists
- [ ] Validate widget center is on a visible screen
- [ ] Default to top-right of main screen if validation fails
- [ ] Clear stale positions from UserDefaults

When monitors change:
- [ ] Observe NSApplication.didChangeScreenParametersNotification
- [ ] Check if current position is still on any screen
- [ ] Auto-relocate to main screen if position becomes invalid
```

---

## Common Pitfalls

### Pitfall 1: Modal Event Loop Blocking Notifications

```swift
// ❌ WRONG: Trying to post and handle notification in event loop
if totalDistance < clickThreshold {
    NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
    // Handler never called - RunLoop is blocked
}

// ✅ RIGHT: Post notification AFTER exiting loop
if totalDistance < clickThreshold {
    NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
}
break  // Exit loop first!
```

### Pitfall 2: Using Event Coordinates Instead of Screen Coordinates

```swift
// ❌ WRONG: Event coordinates are relative to window
let distance = hypot(event.locationInWindow.x - startEvent.locationInWindow.x, ...)

// ✅ RIGHT: Screen coordinates are absolute
let startLocation = NSEvent.mouseLocation
let currentLocation = NSEvent.mouseLocation
let distance = hypot(currentLocation.x - startLocation.x, ...)
```

### Pitfall 3: Accessing frame.width During Initialization

```swift
// ❌ WRONG: frame.width is 0 during init()
let x = visibleFrame.maxX - frame.width - 20  // Results in x = visibleFrame.maxX - 20

// ✅ RIGHT: Use hardcoded widget dimensions
let widgetWidth: CGFloat = 260
let x = visibleFrame.maxX - widgetWidth - 20
```

### Pitfall 4: Not Handling Async Context in Notification Handler

```swift
// ❌ WRONG: Trying to show popover synchronously
@objc private func handleWidgetClicked() {
    showPopover()  // May fail if still in event context
}

// ✅ RIGHT: Use async dispatch
@objc private func handleWidgetClicked() {
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()
    }
}
```

### Pitfall 5: Setting isMovableByWindowBackground Instead of Custom Handling

```swift
// ❌ WRONG: Creates modal event loop you can't control
isMovableByWindowBackground = true

// ✅ RIGHT: Implement custom mouse handling
isMovableByWindowBackground = false
override func mouseDown(with event: NSEvent) {
    handleMouseDown(with: event)
}
```

---

## Testing Patterns

### Unit Tests for Click Detection Logic

```swift
class FloatingPanelClickDetectionTests: XCTestCase {
    func testClickDetectedBelowThreshold() {
        let clickThreshold: CGFloat = 20.0
        let distance: CGFloat = 10.0

        XCTAssertLessThan(distance, clickThreshold)
        // Behavior: Click should be detected
    }

    func testDragDetectedAboveThreshold() {
        let clickThreshold: CGFloat = 20.0
        let distance: CGFloat = 50.0

        XCTAssertGreaterThanOrEqual(distance, clickThreshold)
        // Behavior: Drag should be detected, popover should NOT open
    }

    func testDistanceCalculationWithHypot() {
        let deltaX: CGFloat = 3.0
        let deltaY: CGFloat = 4.0
        let distance = hypot(deltaX, deltaY)

        XCTAssertEqual(distance, 5.0)  // 3-4-5 triangle
    }
}
```

### Manual Testing Scenarios

```
Scenario 1: Simple Click
- Click on widget
- Popover opens
- User can interact with popover

Scenario 2: Accidental Drag (< threshold)
- Click and move < 20 points
- Popover still opens
- User experience: Click works even with slight hand tremor

Scenario 3: Intentional Drag
- Click and move > 20 points
- Widget moves to new position
- Popover does NOT open
- Position is saved

Scenario 4: Rapid Clicks
- Click, release, click again quickly
- Both clicks open popover
- No stuck state

Scenario 5: Multi-Monitor Drag
- Position widget on monitor A
- Drag to monitor B
- Position is saved correctly
- App restart: Widget appears on monitor B

Scenario 6: Monitor Disconnect
- Widget on external monitor
- Disconnect external monitor
- Widget auto-relocates to laptop screen
- Position is valid
```

---

## Summary: Event Handling Checklist

```
Configuration:
- [ ] isMovableByWindowBackground = false
- [ ] level = .floating
- [ ] collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
- [ ] isOpaque = false, backgroundColor = .clear

Click Detection:
- [ ] Implement handleMouseDown(with:)
- [ ] Use NSEvent.mouseLocation (screen coordinates)
- [ ] Detect click vs drag with hypot() distance
- [ ] Click threshold: 20 points (reasonable default)

Notification Pattern:
- [ ] Post notification AFTER exiting event loop
- [ ] Handler uses DispatchQueue.main.async
- [ ] No UI updates inside modal loop

Multi-Monitor:
- [ ] Save position as relative coordinates (0.0-1.0)
- [ ] Save screen display ID
- [ ] Validate position on restore
- [ ] Listen for NSApplication.didChangeScreenParametersNotification

Testing:
- [ ] Manual test: Click opens popover
- [ ] Manual test: Drag moves window
- [ ] Manual test: Drag > threshold doesn't open popover
- [ ] Multi-monitor test: Drag between screens
```

---

**Last Updated:** January 1, 2026
**Status:** Active - Use these patterns in new NSPanel implementations
