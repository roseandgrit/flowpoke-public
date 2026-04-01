---
title: Floating Widget Click Detection
category: ui-bugs
problem_type: interaction
severity: high
date: 2025-12-31
status: SOLVED
components:
  - FloatingPanel.swift
  - FloatingWidgetView.swift
tags:
  - NSPanel
  - click-detection
  - drag-vs-click
  - isMovableByWindowBackground
---

# Floating Widget Click Detection

## Problem

The floating widget needs to support both:
1. **Dragging** - to reposition the widget on screen
2. **Clicking** - to open the popover/dashboard

These two interactions conflict because `isMovableByWindowBackground = true` on NSPanel captures all mouse events for dragging, preventing clicks from reaching SwiftUI views.

## Approaches Tried (Session 1: Dec 31, 2025)

### 1. SwiftUI onTapGesture
**Code:** Added `.onTapGesture { openPopover() }` to the widget content
**Result:** ❌ Never fires - `isMovableByWindowBackground` intercepts all mouse events

### 2. Override mouseDown/mouseUp in NSPanel
**Code:**
```swift
override func mouseDown(with event: NSEvent) {
    mouseDownLocation = event.locationInWindow
    super.mouseDown(with: event)
}

override func mouseUp(with event: NSEvent) {
    // Check distance moved, if < threshold, it's a click
    if distance < 5.0 {
        NotificationCenter.default.post(name: .widgetClicked, object: nil)
    }
}
```
**Result:** ❌ mouseUp never called - the internal drag tracking loop consumes it

### 3. Override sendEvent in NSPanel
**Code:**
```swift
override func sendEvent(_ event: NSEvent) {
    switch event.type {
    case .leftMouseDown: // track location
    case .leftMouseUp: // detect click vs drag
    }
    super.sendEvent(event)
}
```
**Result:** ❌ Events not reaching the override - likely consumed by drag tracking

### 4. NSEvent.addLocalMonitorForEvents
**Code:**
```swift
eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { event in
    // Detect clicks within panel frame
}
```
**Result:** ❌ Monitor sees mouseDown but drag tracking consumes mouseUp

### 5. Local Monitor with leftMouseDragged tracking
**Code:**
```swift
eventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp, .leftMouseDragged]) { event in
    // Track isDragging state during drag events
    // If no drag events seen, it's a click
}
```
**Result:** ❌ Still not detecting clicks properly

### 6. NSClickGestureRecognizer on contentView
**Code:**
```swift
let clickRecognizer = NSClickGestureRecognizer(target: self, action: #selector(handleClick))
contentView?.addGestureRecognizer(clickRecognizer)
```
**Result:** ❌ Gesture recognizer never fires - drag handling takes priority

### 7. Disable isMovableByWindowBackground + SwiftUI DragGesture
**Code:**
```swift
isMovableByWindowBackground = false  // In FloatingPanel

// In FloatingWidgetView:
.gesture(DragGesture().onChanged { /* move window */ })
```
**Result:** ❌ Neither drag nor click works - events not reaching SwiftUI

### 8. SwiftUI Button for chevron
**Code:**
```swift
Button(action: openPopover) {
    Image(systemName: "chevron.down.circle.fill")
}
.buttonStyle(.plain)
```
**Result:** ❌ Button never receives clicks - isMovableByWindowBackground blocks it

### 9. Double-click handler in mouseDown
**Code:**
```swift
override func mouseDown(with event: NSEvent) {
    if event.clickCount == 2 {
        appDelegate.togglePopover()
        return
    }
    super.mouseDown(with: event)
}
```
**Result:** ❌ Double-click not detected (possibly consumed by drag tracking)

## Approaches Tried (Session 2: Jan 1, 2026)

### 10. ClickableOverlayView with mouseDownCanMoveWindow = false
**Code:**
```swift
class ClickableOverlayView: NSView {
    var onClick: (() -> Void)?
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) { onClick?() }
}
// Added as subview covering widget
```
**Result:** ❌ Overlay blocked events but didn't receive clicks - isMovableByWindowBackground still intercepted

### 11. Disable isMovableByWindowBackground + mouseDownCanMoveWindow on hosting view
**Code:**
```swift
isMovableByWindowBackground = false  // on panel
override var mouseDownCanMoveWindow: Bool { true }  // on TransparentHostingView
```
**Result:** ❌ Neither drag nor click worked

### 12. Manual mouse tracking loop in panel's mouseDown
**Code:**
```swift
override func mouseDown(with event: NSEvent) {
    while true {
        let nextEvent = NSApp.nextEvent(matching: [.leftMouseUp, .leftMouseDragged], ...)
        // Track drag vs click based on distance moved
    }
}
```
**Result:** ❌ mouseDown never called - events consumed by hosting view

### 13. Forward mouseDown from TransparentHostingView to panel
**Code:**
```swift
// In TransparentHostingView:
override func mouseDown(with event: NSEvent) {
    if let panel = window as? FloatingPanel {
        panel.handleMouseDown(with: event)
    }
}
```
**Result:** ✅ PARTIAL SUCCESS - mouseDown now called! Drag works, click detection works (beeps heard)

### 14. Call togglePopover from panel's mouse handler
**Code:**
```swift
// In handleMouseDown, on mouseUp:
if let appDelegate = NSApplication.shared.delegate as? AppDelegate {
    appDelegate.togglePopover()
}
```
**Result:** ❌ AppDelegate found (beep confirms), but popover doesn't open

### 15. DispatchQueue.main.async for togglePopover
**Code:**
```swift
DispatchQueue.main.async {
    appDelegate.togglePopover()
}
```
**Result:** ❌ Still doesn't open popover

### 16. NotificationCenter post instead of direct call
**Code:**
```swift
// In FloatingPanel handleMouseDown:
if totalDistance < clickThreshold {
    NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
}

// In AppDelegate - observe the notification:
NotificationCenter.default.addObserver(
    self,
    selector: #selector(handleWidgetClicked),
    name: .openPopoverFromWidget,
    object: nil
)

@objc private func handleWidgetClicked() {
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()
    }
}
```
**Result:** ✅ SUCCESS - Popover opens when clicking the widget!

## Current State

**What works:**
- Drag detection ✅
- Click detection ✅
- Popover opens from widget click ✅
- AppDelegate is accessible ✅
- togglePopover() is being called ✅

**Solution:**
The key insight was that calling `togglePopover()` directly from within the manual event tracking loop (even with `DispatchQueue.main.async`) wasn't working. The solution was to use `NotificationCenter` to completely decouple the click handling from the popover display:

1. Widget posts a notification when clicked
2. AppDelegate observes the notification
3. AppDelegate's handler uses `DispatchQueue.main.async` to show the popover

This fully escapes the event tracking context and allows the popover to display normally.

## Root Cause Analysis

The `isMovableByWindowBackground = true` property on NSPanel causes the window to enter a **modal drag tracking loop** on mouseDown. This loop:
1. Captures all subsequent mouse events
2. Moves the window based on mouse movement
3. Only exits on mouseUp
4. Does not dispatch events to normal handlers during tracking

The `.nonactivatingPanel` style mask may also affect event handling.

## Prevention Strategies

When building similar floating panels in the future:

1. **Avoid `isMovableByWindowBackground = true`** if you need click handling - implement manual drag with `NSApp.nextEvent` loop instead
2. **Use NotificationCenter for cross-context communication** - it cleanly escapes event tracking contexts
3. **Forward events from hosting views** - `TransparentHostingView.mouseDown()` forwarding to panel was essential
4. **Test click vs drag early** - this interaction conflict should be discovered in initial development

## Key Lessons

1. **Event tracking loops block the RunLoop** - can't update UI from inside them
2. **`DispatchQueue.main.async` alone isn't enough** - must fully decouple via notification
3. **NotificationCenter posts are queued** - delivered after the event loop exits
4. **TransparentHostingView bridges SwiftUI to AppKit** - critical translation layer

## Files Modified

- `Flowpoke/Infrastructure/FloatingPanel.swift` - Manual event tracking, notification posting
- `Flowpoke/App/AppDelegate.swift` - Notification observer, `showPopover()` method
- `Flowpoke/Services/CalendarService.swift` - Added `.openPopoverFromWidget` notification name

## Related Documentation

- [macOS Floating Widget Best Practices](../../BEST_PRACTICES_MACOS_WIDGETS.md)
- NSPanel with `.nonactivatingPanel` has limited event handling
- `isMovableByWindowBackground` creates modal event tracking
- SwiftUI views inside NSHostingView may not receive events normally in floating panels
