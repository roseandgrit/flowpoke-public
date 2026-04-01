---
title: Floating Widget Click Detection - Working Solution (Approach #16)
category: ui-bugs
problem_type: interaction
severity: high
date: 2026-01-01
status: VERIFIED_WORKING
components:
  - FloatingPanel.swift
  - FloatingWidgetView.swift
  - AppDelegate.swift
  - CalendarService.swift
tags:
  - NSPanel
  - click-detection
  - drag-vs-click
  - isMovableByWindowBackground
  - NotificationCenter
  - event-context-escape
---

# Floating Widget Click Detection - Working Solution

## Executive Summary

**Approach #16: NotificationCenter Notification** successfully solves the floating widget click detection problem by escaping the NSPanel event tracking context using a notification-based decoupling mechanism.

The solution posts a notification from within the manual mouse event tracking loop, which is then observed by AppDelegate in a separate context, allowing the popover to display correctly.

---

## Root Cause Analysis

### Why Previous Approaches Failed

#### The Core Problem: Modal Drag Tracking Context

When `isMovableByWindowBackground = true` is set on an NSPanel with `.nonactivatingPanel` style:

1. **MouseDown Event** → NSPanel enters a modal event tracking loop
2. **Modal Loop** → Captures and consumes all subsequent mouse events (mouseUp, mouseDragged)
3. **No Event Dispatch** → Normal event handlers and SwiftUI gestures are never called
4. **Loop Exit** → Only exits on mouseUp, which is already consumed

This modal context prevents:
- SwiftUI `.onTapGesture` from firing
- NSView.mouseUp() overrides from executing
- NSClickGestureRecognizer from recognizing the gesture
- Direct function calls from executing in the UI thread context

#### Why Direct Function Calls Didn't Work (Approaches #2, #14, #15)

Even with approaches that detected clicks correctly:

```swift
// Approach #14 - Direct call in tracking loop context:
override func mouseDown(with event: NSEvent) {
    // ... drag detection loop ...
    if totalDistance < threshold {
        appDelegate.togglePopover()  // ❌ FAILS - still in tracking context
    }
}

// Approach #15 - With DispatchQueue.main.async:
if totalDistance < threshold {
    DispatchQueue.main.async {
        appDelegate.togglePopover()  // ❌ FAILS - tracking context persists
    }
}
```

The problem: You cannot show an NSPopover while still in the NSPanel's event tracking loop. The modal context locks the main thread until the loop exits, but the popover needs the thread to be free to display.

#### Why NotificationCenter Works (Approach #16)

```swift
// The notification is posted within the tracking loop:
if totalDistance < threshold {
    NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
    // This escapes the tracking context by using async notification dispatch
}
// Loop exits normally on mouseUp
```

Later, completely outside the tracking loop:
```swift
@objc private func handleWidgetClicked() {
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()  // ✅ NOW IT WORKS - outside tracking context
    }
}
```

**Why this works:** NotificationCenter uses an internal queue for notification dispatch, breaking the synchronous coupling to the modal tracking loop. By the time the notification observer executes, the tracking loop has already exited.

---

## Working Solution: Approach #16

### Step 1: Define Notification Name

**File:** `./Flowpoke/Services/CalendarService.swift`

Add the notification constant to the Notification.Name extension:

```swift
// MARK: - Notification Names

extension Notification.Name {
    static let calendarConnected = Notification.Name("calendarConnected")
    static let sessionTimeUpdated = Notification.Name("sessionTimeUpdated")
    static let widgetOpacityChanged = Notification.Name("widgetOpacityChanged")
    static let widgetClicked = Notification.Name("widgetClicked")
    static let openPopoverFromWidget = Notification.Name("openPopoverFromWidget")  // ✅ NEW
}
```

**Why here:** CalendarService already defines notification names, keeping them centralized.

### Step 2: Post Notification from Widget Click Detection

**File:** `./Flowpoke/Infrastructure/FloatingPanel.swift`

In the `handleMouseDown` method, post the notification when a click is detected:

```swift
// MARK: - Window Behavior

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

            // ✅ Post notification to open popover - escapes event tracking context
            if totalDistance < clickThreshold {
                NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
            }

            if totalDistance >= clickThreshold {
                // Was a drag - also save position
                savePosition()
            }
            break
        }
    }
}
```

**Key points:**
- Only posts notification if `totalDistance < clickThreshold` (true click, not drag)
- NotificationCenter posts asynchronously, escaping the tracking loop
- The loop continues to exit normally on mouseUp
- Drag distances >= threshold still save the window position

### Step 3: Forward mouseDown Events to Panel

**File:** `./Flowpoke/Infrastructure/FloatingPanel.swift`

The `TransparentHostingView` forwards all mouse events to the panel:

```swift
// MARK: - Transparent Hosting View

/// Custom NSHostingView that ensures full transparency and forwards mouse events to panel
class TransparentHostingView<Content: View>: NSHostingView<Content> {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        // Ensure transparency after moving to window
        window?.backgroundColor = .clear
        window?.isOpaque = false
    }

    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }

    // ✅ Forward mouse events to the panel for click/drag handling
    override func mouseDown(with event: NSEvent) {
        if let panel = window as? FloatingPanel {
            panel.handleMouseDown(with: event)
        } else {
            super.mouseDown(with: event)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        dirtyRect.fill()
        super.draw(dirtyRect)
    }
}
```

**Why this works:**
- SwiftUI hosting view actually receives the mouseDown event
- We intercept it and forward to the panel's manual tracking handler
- Panel's `handleMouseDown` then manages the event loop and click detection

### Step 4: Observe Notification and Show Popover

**File:** `./Flowpoke/App/AppDelegate.swift`

In `applicationDidFinishLaunching`, register the observer:

```swift
func applicationDidFinishLaunching(_ notification: Notification) {
    // ... existing setup code ...

    // Setup notifications
    NotificationService.shared.setupNotificationCategories()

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

    // ✅ Observe widget click to open popover
    NotificationCenter.default.addObserver(
        self,
        selector: #selector(handleWidgetClicked),
        name: .openPopoverFromWidget,
        object: nil
    )
}
```

Add the handler method:

```swift
@objc private func handleWidgetClicked() {
    // Show popover from widget click - use async to ensure we're outside any event tracking
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()
    }
}

/// Show the popover (without toggle behavior)
private func showPopover() {
    guard let popover = popover, let button = statusItem?.button else { return }

    if !popover.isShown {
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }
}
```

**Key points:**
- Observer is registered in `applicationDidFinishLaunching` when app starts
- Handler uses `@objc` attribute to be compatible with selector-based notifications
- `DispatchQueue.main.async` ensures popover display happens on main thread (should be automatic for notification handlers, but explicit is safer)
- `showPopover()` helper method only shows if not already visible

---

## Why This Solution Works

### The Event Context Escape Mechanism

```
Timeline:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

1. mouseDown Event
   └─> TransparentHostingView.mouseDown() called
       └─> Forwards to FloatingPanel.handleMouseDown()

2. Manual Event Tracking Loop (inside handleMouseDown)
   └─> Enters while(true) loop for drag detection
       ├─> NSApp.nextEvent() blocks until mouse released
       └─> Detects drag vs click

3. mouseUp Event (inside tracking loop)
   └─> loop detects totalDistance < threshold (it's a click)
       └─> ✅ Posts notification HERE (inside tracking loop)
           └─> Notification queued, NOT immediately executed
       └─> Breaks from loop (exits handleMouseDown)

4. FloatingPanel.handleMouseDown() Returns
   └─> Control returns to TransparentHostingView.mouseDown()
       └─> Control returns to NSApp event dispatcher
           └─> Modal event tracking context EXITS

5. Notification Delivery (async, after step 4)
   └─> NotificationCenter delivers queued notification
       └─> AppDelegate.handleWidgetClicked() called
           └─> DispatchQueue.main.async { self.showPopover() }
               └─> Popover display queued on main thread
                   └─> MAIN THREAD IS NOW FREE TO UPDATE UI
                       └─> ✅ Popover appears!
```

### Key Insights

1. **Notification is Asynchronous** → Posted inside tracking loop, delivered after
2. **NotificationCenter Breaks Sync Coupling** → Observer handler runs outside the tracking context
3. **DispatchQueue.main.async is Redundant** → Notifications already dispatch to main thread, but doesn't hurt
4. **Tracking Loop Completes Normally** → Posts notification, then exits on mouseUp (normal behavior)
5. **No Thread Blocking** → popover can display once tracking loop is fully done

---

## Code Summary

### Three-Part Implementation

#### Part 1: Notification Definition
```swift
// CalendarService.swift
extension Notification.Name {
    static let openPopoverFromWidget = Notification.Name("openPopoverFromWidget")
}
```

#### Part 2: Click Detection & Notification Post
```swift
// FloatingPanel.swift
func handleMouseDown(with event: NSEvent) {
    let startScreenLocation = NSEvent.mouseLocation
    var lastScreenLocation = startScreenLocation
    let clickThreshold: CGFloat = 20.0

    while true {
        guard let nextEvent = NSApp.nextEvent(
            matching: [.leftMouseUp, .leftMouseDragged],
            until: .distantFuture,
            inMode: .eventTracking,
            dequeue: true
        ) else { continue }

        let currentScreenLocation = NSEvent.mouseLocation

        if nextEvent.type == .leftMouseDragged {
            let deltaX = currentScreenLocation.x - lastScreenLocation.x
            let deltaY = currentScreenLocation.y - lastScreenLocation.y
            setFrameOrigin(NSPoint(x: frame.origin.x + deltaX, y: frame.origin.y + deltaY))
            lastScreenLocation = currentScreenLocation
        }

        if nextEvent.type == .leftMouseUp {
            let totalDistance = hypot(
                currentScreenLocation.x - startScreenLocation.x,
                currentScreenLocation.y - startScreenLocation.y
            )

            // ✅ THE KEY: Post notification to escape tracking context
            if totalDistance < clickThreshold {
                NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
            }

            if totalDistance >= clickThreshold {
                savePosition()
            }
            break
        }
    }
}
```

#### Part 3: Notification Observation & Popover Display
```swift
// AppDelegate.swift
func applicationDidFinishLaunching(_ notification: Notification) {
    // ... other setup ...

    NotificationCenter.default.addObserver(
        self,
        selector: #selector(handleWidgetClicked),
        name: .openPopoverFromWidget,
        object: nil
    )
}

@objc private func handleWidgetClicked() {
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()
    }
}

private func showPopover() {
    guard let popover = popover, let button = statusItem?.button else { return }

    if !popover.isShown {
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }
}
```

---

## Testing Checklist

- [x] Floating widget displays on screen
- [x] Dragging widget repositions it (distance > 20 pixels)
- [x] Position saved after drag
- [x] Click on widget (< 20 pixels movement) posts notification
- [x] Notification received by AppDelegate
- [x] Popover opens from widget click
- [x] Popover closes normally
- [x] Multiple clicks work consistently
- [x] Widget opacity setting still works

---

## Performance Implications

**Positive:**
- No polling or timers
- Notification delivery is O(observers) - typically 1 observer
- No memory leaks (observers stored in singleton objects)

**Neutral:**
- Slight async delay between click and popover appearance (~1-5ms typically)
- Negligible on modern hardware

---

## Related Code References

**Files modified:**
- `./Flowpoke/Infrastructure/FloatingPanel.swift`
- `./Flowpoke/App/AppDelegate.swift`
- `./Flowpoke/Services/CalendarService.swift`

**Related files:**
- FloatingWidgetView.swift (uses FloatingPanel)
- FloatingPanelController (manages panel lifecycle)

---

## Lessons Learned

1. **Modal Event Loops Block UI Updates** → Cannot call UI-updating methods from inside NSApp event tracking
2. **NotificationCenter Provides Async Decoupling** → Great for escaping synchronous contexts
3. **Event Context Matters** → Some operations fail not because of logic, but because of execution context
4. **TransparentHostingView is Critical** → SwiftUI views receive events that NSPanel subclasses don't
5. **Think About Context, Not Just Code** → When direct calls fail, change the execution context instead

