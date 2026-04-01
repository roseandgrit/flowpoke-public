---
title: Flowpoke Floating Widget UI Fixes
category: ui-bugs
tags:
  - NSPanel
  - floating-widget
  - menu-bar
  - SwiftUI
  - macOS
date: 2024-12-30
status: resolved
component: FloatingWidget, MenuBarView
---

# Flowpoke Floating Widget UI Fixes

Session Date: December 30, 2024

## Overview

Multiple UI issues with the Flowpoke floating widget and menu bar popover have been resolved.

## Issues & Status

| Issue | Status | Solution |
|-------|--------|----------|
| Menu bar text invisible (black) | ✅ Fixed | White NSAttributedString |
| Stat boxes too dark | ✅ Fixed | `Color.white.opacity(0.2)` |
| Black border around widget | ✅ Fixed | TransparentHostingView + purple shadow/stroke |
| Widget position off-screen | ✅ Fixed | Hardcoded dimensions in restorePosition() |
| Single-click not working | 🔧 In Progress | Various attempts |
| Widget not visible | ✅ Fixed | Simpler panel code |

---

## 1. Menu Bar Text Color ✅ FIXED

**Problem:** Menu bar icon and time display were black, invisible on dark menu bars.

**File:** `App/AppDelegate.swift`

**Solution:**
```swift
// Create attributed string with icon + time (white for dark menu bars)
let textAttributes: [NSAttributedString.Key: Any] = [
    .foregroundColor: NSColor.white
]

let attrString = NSMutableAttributedString()
attrString.append(NSAttributedString(attachment: attachment))
attrString.append(NSAttributedString(string: " \(timeText)", attributes: textAttributes))

button.attributedTitle = attrString
button.contentTintColor = .white
```

**Key insight:** Use `NSAttributedString` with explicit color, not just setting image tint.

---

## 2. Stat Boxes Too Dark ✅ FIXED

**Problem:** Focus and Distractions stat boxes used `theme.surface` which was too dark.

**File:** `Views/MenuBarView.swift`

**Solution:**
```swift
// StatBox background
.background(Color.white.opacity(0.2))

// Chat input background
.background(Color.white.opacity(0.2))

// Allowed apps badges
.background(Color.white.opacity(0.2))
```

**Key insight:** Semi-transparent white works better than theme surface colors for overlay elements.

---

## 3. Black Border Around Widget ✅ FIXED

**Problem:** Black rectangular border appears around the floating widget in both blob and full modes.

**Files:**
- `Infrastructure/FloatingPanel.swift`
- `Views/FloatingWidgetView.swift`

**Root Cause:**
1. NSPanel's native shadow system was creating dark artifacts around edges
2. Standard NSHostingView wasn't properly handling transparency
3. The visual effect of black shadows made border artifacts more visible

**Solution - Part 1: FloatingPanel.swift**

Created custom `TransparentHostingView` subclass and configured panel for full transparency:

```swift
// In FloatingPanel init:
hasShadow = false  // SwiftUI handles shadows now
titlebarAppearsTransparent = true
titleVisibility = .hidden

// Force transparency on content view layer
contentView.wantsLayer = true
contentView.layer?.backgroundColor = .clear
contentView.layer?.borderWidth = 0
contentView.layer?.borderColor = nil
contentView.layer?.isOpaque = false
contentView.layer?.masksToBounds = false
```

Custom hosting view ensures transparency:

```swift
class TransparentHostingView<Content: View>: NSHostingView<Content> {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.backgroundColor = .clear
        window?.isOpaque = false
    }

    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.clear.setFill()
        dirtyRect.fill()
        super.draw(dirtyRect)
    }
}
```

**Solution - Part 2: FloatingWidgetView.swift**

Changed shadow colors from black to theme-colored purple, and added subtle stroke overlay:

```swift
// Blob mode
.overlay(
    Circle()
        .stroke(theme.primary.opacity(0.5), lineWidth: 1)
)
.shadow(color: theme.primary.opacity(0.4), radius: 10, x: 0, y: 4)

// Full widget mode
.overlay(
    RoundedRectangle(cornerRadius: theme.cornerRadius)
        .stroke(theme.primary.opacity(0.3), lineWidth: 1)
)
.shadow(color: theme.primary.opacity(0.3), radius: theme.shadowRadius, x: 0, y: 4)
```

**Key Insights:**
1. Purple shadows blend with the theme instead of creating visible dark edges
2. Subtle stroke overlay masks any remaining compositor artifacts
3. The `TransparentHostingView` ensures the NSHostingView doesn't draw opaque backgrounds
4. Overriding `draw()` to fill with clear first prevents any default background drawing

---

## 4. Single-Click Not Working 🔧 IN PROGRESS

**Problem:** Clicking on the floating widget doesn't open the menu bar popover.

**Files:** `Views/FloatingWidgetView.swift`, `Infrastructure/FloatingPanel.swift`

**Attempts Made:**

1. **onTapGesture:**
```swift
.onTapGesture {
    openPopover()
}
```
Result: Doesn't fire - NSPanel absorbs events.

2. **contentShape for hit testing:**
```swift
.contentShape(Circle())
.contentShape(RoundedRectangle(cornerRadius: theme.cornerRadius))
```
Result: No improvement.

3. **Button wrapper:**
```swift
Button(action: openPopover) {
    // content
}
.buttonStyle(.plain)
```
Result: No improvement.

4. **Custom NSHostingView with acceptsFirstMouse:**
```swift
class ClickThroughHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
}
```
Result: Widget stopped appearing entirely (reverted).

5. **Mouse event tracking at panel level:**
```swift
override func mouseDown(with event: NSEvent) {
    mouseDownLocation = event.locationInWindow
    super.mouseDown(with: event)
}

override func mouseUp(with event: NSEvent) {
    // Check distance < 5pts for click vs drag
    if distance < 5 && event.clickCount == 1 {
        onClickAction?()
    }
}
```
Result: Widget stopped appearing (reverted).

**Root Cause Analysis:**
- NSPanel with `.nonactivatingPanel` style has complex event handling
- `isMovableByWindowBackground = true` intercepts mouse events for dragging
- SwiftUI gestures in NSHostingView don't reliably pass through

**Possible Solutions to Try:**
- NSClickGestureRecognizer on the panel
- Separate click vs drag handling at window level
- NSTrackingArea for hover/click detection
- Make panel activating briefly on click

---

## 5. Widget Not Visible ✅ FIXED

**Problem:** After click handling changes, widget stopped appearing.

**Solution:** Reverted to simpler panel initialization without custom click handling.

**Key Constraints (Must Keep):**
```swift
// CONSTANT frame size - changing this crashes NSHostingView
.frame(width: 260, height: 64)

// Simple panel setup
styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless]
```

**Known Issue:** Frame size changes cause NSHostingView constraint crashes. Always keep frame constant.

---

## 6. Widget Position Off-Screen ✅ FIXED

**Problem:** Widget kept appearing at x=1708 (off-screen on 1728px laptop) even after clearing saved positions.

**File:** `Infrastructure/FloatingPanel.swift`

**Root Cause:**
The `frame.width` was **0** when `restorePosition()` was called during `init()`. This caused the position calculation to be wrong:

```swift
// Old broken calculation:
let x = visibleFrame.maxX - frame.width - 20
// Became: 1728 - 0 - 20 = 1708 (off-screen!)
```

The widget was positioned at 1708, but the widget is 260px wide, so it appeared at coordinates 1708-1968, which is outside a 1728px screen.

**Solution:**

Use hardcoded widget dimensions instead of relying on `frame.width/height`:

```swift
private func restorePosition() {
    let mainScreen = NSScreen.main ?? NSScreen.screens.first!
    let visibleFrame = mainScreen.visibleFrame

    // Use known widget size (frame might be 0 at init time)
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

Same fix applied to `screenDidChange()`:

```swift
@objc private func screenDidChange() {
    guard let mainScreen = NSScreen.main else { return }
    let visibleFrame = mainScreen.visibleFrame

    // Use known widget size
    let widgetWidth: CGFloat = 260
    let widgetHeight: CGFloat = 64

    let widgetCenter = NSPoint(x: frame.midX, y: frame.midY)
    let isOnAnyScreen = NSScreen.screens.contains { screen in
        screen.visibleFrame.contains(widgetCenter)
    }

    if !isOnAnyScreen {
        let x = visibleFrame.maxX - widgetWidth - 20
        let y = visibleFrame.maxY - widgetHeight - 20
        setFrameOrigin(NSPoint(x: x, y: y))
    }
}
```

**Key Insights:**
1. Never trust `frame.width/height` during `init()` - NSPanel may not have laid out yet
2. Use hardcoded constants that match your SwiftUI `.frame(width:height:)` values
3. Clear stale UserDefaults positions on launch to prevent inherited bad state
4. The 20px padding from screen edge ensures the widget is always fully visible

**Related:** See `widget-position-monitor-switch.md` for the multi-monitor position persistence issue (separate but related problem).

---

## Architecture Notes

### FloatingPanel Structure
```
FloatingPanel (NSPanel)
  └── NSHostingView<AnyView>
        └── FloatingWidgetView (SwiftUI)
              ├── blobOnlyContent (64x64 circle)
              └── collapsedContent (260x64 bar)
```

### Event Flow Problem
```
User Click
  → NSPanel (intercepts for dragging)
  → NSHostingView (may not forward)
  → SwiftUI Button/Gesture (never receives)
```

### Working vs Broken

| Approach | Works? | Notes |
|----------|--------|-------|
| Panel drag | ✅ | `isMovableByWindowBackground = true` |
| Context menu | ✅ | Right-click works |
| Double-click blocked | ✅ | Prevents crash |
| Single-click action | ❌ | Events intercepted |

---

## Files Modified This Session

1. `App/AppDelegate.swift` - Menu bar text color
2. `Views/MenuBarView.swift` - Stat box backgrounds, chat input
3. `Infrastructure/FloatingPanel.swift` - TransparentHostingView, position fixes, shadow settings
4. `Views/FloatingWidgetView.swift` - Purple shadows, stroke overlays, click handling attempts

---

## Remaining Issues

### Single-Click Not Working
The only remaining issue is single-click on the widget to open the menu bar popover. Current workarounds:
- Double-click works (opens popover)
- Right-click context menu works
- Dragging works

**Next to try:**
- NSClickGestureRecognizer on the panel
- NSTrackingArea for hover/click detection
- Separate click region from drag region

---

## Related Documentation

- [CLAUDE.md](/.claude/CLAUDE.md) - Project context and known issues
- [widget-position-monitor-switch.md](./widget-position-monitor-switch.md) - Multi-monitor position persistence
- [FloatingPanel.swift](/Infrastructure/FloatingPanel.swift) - Panel implementation
