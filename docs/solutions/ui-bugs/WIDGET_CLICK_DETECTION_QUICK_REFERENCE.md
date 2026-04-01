---
title: Widget Click Detection - Quick Reference
category: ui-bugs
date: 2026-01-01
status: QUICK_REFERENCE
---

# Widget Click Detection - Quick Reference

## The Problem (One Sentence)
NSPanel's `isMovableByWindowBackground` enters a modal event tracking loop that blocks all UI updates, preventing popover display when clicked.

## The Solution (One Sentence)
Post a NotificationCenter notification from inside the tracking loop, observe it outside to escape the modal context and display the popover.

---

## Why Previous Approaches Failed

| Approach | Method | Why It Failed |
|----------|--------|---------------|
| #1-3 | SwiftUI gestures, mouseDown override | Events consumed by modal tracking loop |
| #4-9 | Event monitors, gesture recognizers | Modal context prevents event dispatch to handlers |
| #10-12 | Overlay views, manual tracking | Still inside tracking loop context |
| #14-15 | Direct function call, DispatchQueue.main.async | `togglePopover()` needs free main thread, still locked by tracking |

**All failed because they tried to update UI while still in the event tracking loop.**

## Why Approach #16 Works

```
[Event Tracking Loop] → Post Notification → [Loop Exits] → [Notification Handler Runs] → UI Updates
```

The notification is **queued asynchronously**, so the handler runs **after** the tracking loop exits.

---

## Implementation (3 Steps)

### Step 1: Define Notification
```swift
// CalendarService.swift
extension Notification.Name {
    static let openPopoverFromWidget = Notification.Name("openPopoverFromWidget")
}
```

### Step 2: Post from Click Detection
```swift
// FloatingPanel.swift
if totalDistance < clickThreshold {
    NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
}
```

### Step 3: Observe & Show Popover
```swift
// AppDelegate.swift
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

---

## Key Insight

**Don't fight the event context → Escape it.**

When a synchronous operation fails because you're in the wrong context, use an async mechanism (notifications, dispatch queues, timers) to execute after the context exits.

---

## Files

- **Notification Definition:** `/Flowpoke/Services/CalendarService.swift`
- **Click Detection:** `/Flowpoke/Infrastructure/FloatingPanel.swift` → `handleMouseDown()`
- **Popover Display:** `/Flowpoke/App/AppDelegate.swift` → `handleWidgetClicked()`

---

## Testing

1. Click floating widget → Popover should appear
2. Drag widget → Should move (distance > 20px) without opening popover
3. Quick click → Should open popover (distance < 20px)
4. Release and click again → Should work repeatedly

---

## References

- Full analysis: `WIDGET_CLICK_DETECTION_WORKING_SOLUTION.md`
- Original issue tracking: `floating-widget-click-detection.md`
