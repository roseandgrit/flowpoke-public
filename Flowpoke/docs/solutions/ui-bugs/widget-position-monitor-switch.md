---
title: Widget Position Lost When Switching Monitors
date: 2024-12-30
category: ui-bugs
tags: [NSPanel, multi-monitor, position-persistence, FloatingPanel]
severity: critical
status: resolved
---

# Widget Position Lost When Switching Monitors

> **UPDATE Dec 30, 2024:** Root cause fully identified. See also [floating-widget-fixes-dec-2024.md](../../../docs/solutions/ui-bugs/floating-widget-fixes-dec-2024.md) for the complete fix including the `frame.width = 0` initialization bug.

## Symptoms

- Floating widget becomes invisible after disconnecting external monitor
- Widget appears to "disappear" when going from multi-monitor to laptop-only setup
- No crash, but widget is positioned off-screen (e.g., at x=1708 on a 1728px wide screen)
- User must reset preferences or manually edit plist to recover

## How to Recognize This Issue

1. User reports widget "gone" after unplugging monitor
2. Check widget position in Terminal:
   ```bash
   defaults read com.flowpoke.FlowPoke flowpoke.widget.position.x
   defaults read com.flowpoke.FlowPoke flowpoke.widget.position.y
   defaults read com.flowpoke.FlowPoke flowpoke.widget.screenID
   ```
3. Position values may be near the edge of the saved screen's dimensions
4. `screenID` references a monitor that no longer exists

## Root Cause Analysis

The widget position was saved as **relative coordinates (0-1)** tied to a **specific screen ID**:

1. When the external monitor was disconnected, the saved `screenID` no longer existed
2. The `restorePosition()` function would:
   - Look for the saved screen by ID
   - Fall back to main screen if not found, BUT still use the saved relative coordinates
   - The relative coordinates (e.g., 0.95, 0.90) applied to a different screen size would place the widget off-screen
3. The validation used `intersects()` which could pass even with minimal overlap (e.g., 1 pixel)

Additionally, `screenDidChange()` wasn't robustly checking if the widget center was actually visible.

## The Fix

### 1. Clear Saved Position When Screen Disappears

In `restorePosition()`, if the saved screen ID no longer exists, we now **clear all saved position data** instead of trying to reuse coordinates:

```swift
// Only use saved screen if it still exists
if savedScreenID != 0 {
    if let screen = NSScreen.screens.first(where: { $0.displayID == savedScreenID }) {
        targetScreen = screen
    }
    // If saved screen doesn't exist, clear the saved position to use defaults
    else {
        UserDefaults.standard.removeObject(forKey: Self.positionKey + ".x")
        UserDefaults.standard.removeObject(forKey: Self.positionKey + ".y")
        UserDefaults.standard.removeObject(forKey: Self.screenIDKey)
    }
}
```

### 2. Validate Widget CENTER is on ANY Visible Screen

Changed from `intersects()` to checking if the widget's center point is within any screen's visible frame:

```swift
// Validate: widget center must be on ANY visible screen
let widgetCenter = NSPoint(x: x + frame.width / 2, y: y + frame.height / 2)
let isOnAnyScreen = NSScreen.screens.contains { $0.visibleFrame.contains(widgetCenter) }

if isOnAnyScreen {
    setFrameOrigin(NSPoint(x: x, y: y))
    return
}

print("Flowpoke: Saved position off-screen, using default")
```

### 3. Auto-Relocate on Screen Change

Enhanced `screenDidChange()` to proactively check and relocate:

```swift
@objc private func screenDidChange() {
    guard let mainScreen = NSScreen.main else { return }
    let visibleFrame = mainScreen.visibleFrame

    // Check if widget center is within visible area of ANY screen
    let widgetCenter = NSPoint(x: frame.midX, y: frame.midY)
    let isOnAnyScreen = NSScreen.screens.contains { screen in
        screen.visibleFrame.contains(widgetCenter)
    }

    if !isOnAnyScreen {
        // Relocate to top-right of main screen
        let x = visibleFrame.maxX - frame.width - 20
        let y = visibleFrame.maxY - frame.height - 20
        setFrameOrigin(NSPoint(x: x, y: y))
        savePosition()
        print("Flowpoke: Widget relocated to main screen after display change")
    }
}
```

## Files Modified

- `/Flowpoke/Infrastructure/FloatingPanel.swift`
  - `restorePosition()` - Lines 79-124
  - `screenDidChange()` - Lines 126-145

## Prevention Strategies

### For Future Multi-Monitor Position Persistence

1. **Always validate against ALL screens**: Don't assume saved screen still exists
2. **Use center-point validation**: `intersects()` is too lenient; check if the center is truly visible
3. **Clear stale data**: If saved screen is gone, don't reuse coordinates - they were relative to that screen
4. **Listen to screen change notifications**: `NSApplication.didChangeScreenParametersNotification` catches plugs/unplugs
5. **Default to safe position**: When in doubt, top-right of main screen with padding (20px)

### Testing Checklist

- [ ] Position widget on external monitor, save, disconnect monitor - widget should appear on laptop
- [ ] Position widget on laptop, connect external monitor - widget should stay in place
- [ ] Position widget at edge of screen, disconnect/reconnect - widget should not be cut off
- [ ] App restart with disconnected monitor - widget should appear correctly

## Related Issues

- NSPanel `isMovableByWindowBackground` conflicts with click handling (separate issue)
- Widget black border during certain animations - **FIXED** (see floating-widget-fixes-dec-2024.md)

## Additional Root Cause: frame.width = 0 at Init

In addition to the multi-monitor issue, there was a more fundamental bug: `frame.width` and `frame.height` are **0** when `restorePosition()` is called during `init()`. This caused:

```swift
let x = visibleFrame.maxX - frame.width - 20
// Became: 1728 - 0 - 20 = 1708 (off-screen!)
```

**Final Fix:** Use hardcoded widget dimensions (260x64) instead of `frame.width/height`:

```swift
// Use known widget size (frame might be 0 at init time)
let widgetWidth: CGFloat = 260
let widgetHeight: CGFloat = 64

let x = visibleFrame.maxX - widgetWidth - 20
let y = visibleFrame.maxY - widgetHeight - 20
```

This ensures the widget always appears on-screen regardless of initialization timing.
