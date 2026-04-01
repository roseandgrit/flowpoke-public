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

## The Problem

NSPanel with `isMovableByWindowBackground = true` enters a modal event tracking loop that:
1. Captures all mouse events
2. Blocks the main thread
3. Prevents UI updates (like showing a popover) from within the loop

## Root Cause

When `isMovableByWindowBackground = true` is set on an NSPanel, mouseDown triggers a synchronous modal drag tracking loop that completely locks the main thread. You cannot call UI-updating methods from inside this loop, even with `DispatchQueue.main.async`.

## Working Solution: Approach #16

Use `NotificationCenter` to post a notification **inside** the event tracking loop, which gets **delivered and processed** after the loop exits. This escapes the modal context.

### Part 1: Define Notification

**File:** `Flowpoke/Services/CalendarService.swift`

```swift
extension Notification.Name {
    static let openPopoverFromWidget = Notification.Name("openPopoverFromWidget")
}
```

### Part 2: Post Notification on Click

**File:** `Flowpoke/Infrastructure/FloatingPanel.swift`

```swift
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

            // POST NOTIFICATION - escapes event tracking context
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

**TransparentHostingView forwards events to panel:**

```swift
class TransparentHostingView<Content: View>: NSHostingView<Content> {
    override func mouseDown(with event: NSEvent) {
        if let panel = window as? FloatingPanel {
            panel.handleMouseDown(with: event)
        } else {
            super.mouseDown(with: event)
        }
    }
}
```

### Part 3: Observe & Show Popover

**File:** `Flowpoke/App/AppDelegate.swift`

```swift
func applicationDidFinishLaunching(_ notification: Notification) {
    // ... existing code ...
    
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

## Why This Works

**The Timeline:**

```
1. User clicks widget
2. TransparentHostingView.mouseDown() called
3. Forwards to FloatingPanel.handleMouseDown()
4. Enters modal event tracking loop (main thread LOCKED)
5. Click detected (distance < threshold)
6. >>> NotificationCenter.post(...) (QUEUED, not executed yet) <<<
7. Loop exits on mouseUp (normal behavior)
8. handleMouseDown() returns
9. Modal context is RELEASED
10. >>> Notification delivered (main thread now FREE) <<<
11. AppDelegate.handleWidgetClicked() executes
12. showPopover() executes successfully
13. Popover displays to user
```

The key: The notification is **posted inside the loop** but **delivered after the loop exits**. This achieves context escape.

## Why Previous Approaches Failed

| Approach | Issue |
|----------|-------|
| #14-15: Direct calls / DispatchQueue | Main thread still locked by modal loop |
| #1-12: Event handlers / gestures | Modal loop consumes events before dispatch |
| All others | Tried to update UI from within the locked context |

**The Problem:** You cannot update the UI while in the NSPanel's modal event tracking context, regardless of how you try to dispatch the update.

**The Solution:** Use an async mechanism (NotificationCenter) that decouples from the synchronous tracking loop.

## Key Insights

1. **Context Matters** - The same function fails or succeeds depending on execution context
2. **Async Decoupling** - NotificationCenter provides the decoupling needed
3. **Event Loop Principles** - Modal loops lock the main thread; you must escape them
4. **Notification Priority** - NotificationCenter posts are processed with appropriate precedence

---

See also:
- `floating-widget-click-detection.md` - Full issue tracking (16 approaches)
- `EXTRACTION_SUMMARY.txt` - Detailed technical analysis
- `BEST_PRACTICES_MACOS_WIDGETS.md` - Widget development guidelines
