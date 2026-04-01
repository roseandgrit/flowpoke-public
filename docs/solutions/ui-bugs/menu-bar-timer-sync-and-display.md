---
title: FlowPoke Menu Bar Timer Sync and Display Fixes
category: ui-bugs
component:
  - AppDelegate
  - AppState
  - FloatingWidgetView
symptoms:
  - Menu bar timer bouncing between two different values
  - Menu bar and widget timers out of sync by 1+ seconds
  - Menu bar text showing black instead of white
  - Focus time counter stuck at 1s, not incrementing
root_cause:
  - Two functions fighting over NSStatusBarButton properties every second
  - Multiple update sources for menu bar display
  - Database query overwriting focus time increments
  - Separate timers for widget and menu bar not synchronized
tags:
  - swift
  - macos
  - menu-bar
  - timer
  - nsstatusitem
  - notification-center
date_fixed: 2025-12-31
severity: high
---

# Menu Bar Timer Sync and Display Fixes

## Problem Summary

The FlowPoke menu bar had multiple timer-related issues:
1. Timer display bouncing/flickering between two values
2. Widget (floating) and menu bar timers showing different times
3. Text appearing black instead of white when no session active
4. Focus time counter not incrementing during sessions

## Root Causes

### 1. Two Functions Fighting Over Button Properties

`updateMenuBarDisplay()` and `updateMenuBarIcon()` were both called every second, each setting different values for `button.image` and `button.contentTintColor`:

```swift
// updateMenuBarDisplay() did:
button.image = nil
button.contentTintColor = .white

// updateMenuBarIcon() did (called from checkActivity every second):
button.image = configuredImage
button.contentTintColor = tintColor  // purple, orange, etc.
```

They overwrote each other's settings causing the bouncing.

### 2. Multiple Update Sources

The menu bar was being updated from:
- `checkActivity()` every second via `monitoringTimer`
- Notification handler when `sessionTimeRemaining` changed
- 60-second periodic timer for daily totals

### 3. Focus Time Overwritten by Database Query

```swift
// This ran every second, overwriting any increments:
appState.todayFocusTime = DatabaseService.shared.getTotalFocusTimeForDate(Date())
```

The direct increment `appState.todayFocusTime += 1` was being wiped out immediately.

### 4. Unsynchronized Timers

Two independent 1-second timers:
- `sessionTimer` in AppState (decrements countdown)
- `monitoringTimer` in AppDelegate (activity logging)

These fired at different moments, causing widget and menu bar to show different values.

## Solution

### 1. Consolidate Menu Bar Updates

Combined icon and text into single attributed string, eliminating the separate `updateMenuBarIcon()` call:

```swift
private func updateMenuBarDisplay() {
    guard let button = statusItem?.button else { return }

    let appState = AppState.shared
    let timeText: String
    let isActiveSession: Bool

    if let session = appState.currentSession, session.duration != nil {
        let remaining = Int(appState.sessionTimeRemaining)
        let mins = remaining / 60
        let secs = remaining % 60
        timeText = String(format: "%d:%02d", mins, secs)
        isActiveSession = true
    } else {
        let usage = DatabaseService.shared.getAppUsageForDate(Date())
        let totalSeconds = usage.reduce(0) { $0 + $1.seconds }
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        timeText = hours > 0 ? "\(hours):\(String(format: "%02d", minutes))" : "\(minutes)m"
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
```

### 2. Single Update Source via Notification

Added notification when session time changes:

```swift
// In AppState.startSessionTimer():
if self.sessionTimeRemaining > 0 {
    self.sessionTimeRemaining -= 1
    NotificationCenter.default.post(name: .sessionTimeUpdated, object: nil)
} else {
    self.endFocusSession()
}

// Notification name extension:
extension Notification.Name {
    static let sessionTimeUpdated = Notification.Name("sessionTimeUpdated")
}

// In AppDelegate:
NotificationCenter.default.addObserver(
    self,
    selector: #selector(handleSessionTimeUpdated),
    name: .sessionTimeUpdated,
    object: nil
)

@objc private func handleSessionTimeUpdated() {
    updateMenuBarDisplay()
}
```

### 3. Remove Database Overwrite

Removed the line that overwrote focus time every second:

```swift
// REMOVED from checkActivity():
// appState.todayFocusTime = DatabaseService.shared.getTotalFocusTimeForDate(Date())
```

Focus time now increments directly in `checkForDistraction()` when user is in an allowed app.

### 4. Remove Duplicate Update Calls

Removed `updateMenuBarIcon()` call from `checkActivity()` since `updateMenuBarDisplay()` now handles everything.

## Prevention Strategy

### Menu Bar Updates

| Scenario | Update Source |
|----------|---------------|
| Active session with duration | `sessionTimeUpdated` notification only |
| No active session | 60-second periodic timer |
| App launch | Initial `updateMenuBarDisplay()` call |
| Session ends | `sessionTimeUpdated` notification |

### Best Practices for NSStatusBarButton

1. **One update function**: Don't split icon and title updates into separate functions
2. **Single source of truth**: Use notifications to sync updates across components
3. **Attributed strings**: Use `attributedTitle` for full control over text color
4. **Avoid `contentTintColor` conflicts**: Use `paletteColors` in symbol configuration instead

## Files Modified

- `Flowpoke/App/AppDelegate.swift` - Consolidated menu bar updates, added notification observer
- `Flowpoke/App/AppState.swift` - Added notification post when session time changes
- `Flowpoke/Services/CalendarService.swift` - Added `sessionTimeUpdated` notification name

## Related

- `docs/solutions/ui-bugs/start-focus-session-theming.md` - Earlier UI fixes
- SwiftUI/AppKit integration patterns for menu bar apps
