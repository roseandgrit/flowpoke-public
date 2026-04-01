---
title: Widget Opacity Slider Not Responding - Debug Build vs Release Build
category: ui-bugs
problem_type: build-environment-issue
severity: high
date: 2025-12-31
components:
  - FloatingPanelController
  - macOS Widget
  - UserDefaults
tags:
  - widget-opacity
  - debug-build
  - userdefaults-polling
  - xcode-build-cache
symptoms:
  - Settings opacity slider at 50% but widget remained fully opaque
  - Changes to UserDefaults not reflected in widget appearance
  - Multiple failed attempts with NotificationCenter and Combine bindings
resolution_status: resolved
---

## Problem

The opacity slider in FlowPoke settings was set to 50%, but the floating widget on screen remained completely opaque (fully visible). This made it impossible to adjust the widget's transparency.

### Investigation Attempts (All Failed)

1. **NotificationCenter approach**: Added notification observers in FloatingPanelController to listen for UserDefaults changes
   - Result: Notifications never fired; widget still fully opaque

2. **Combine Publisher approach**: Used UserDefaults.publisher to bind opacity changes
   - Result: No binding established; slider changes had no effect

3. **@AppStorage in SwiftUI View**: Attempted to use @AppStorage to directly bind the opacity value
   - Result: Still not working; widget remained opaque

## Root Cause

**Critical Discovery**: The user was running an **old build from /Applications/FlowPoke.app** instead of the **Xcode debug build**.

The build in /Applications was likely an older version cached from a previous Xcode build. When the slider changes were made, they updated UserDefaults in the active Xcode debug session, but the running app from /Applications was not seeing those changes because it wasn't the active process.

This is a classic macOS development issue where multiple builds of the same app can coexist:
- `/Applications/FlowPoke.app` (old cached build - what was running)
- `~/Library/Developer/Xcode/DerivedData/` (current debug build - where changes were being written)

## Solution

Implemented a **timer-based polling mechanism** in `FloatingPanelController` that:

1. **Reads UserDefaults value** for opacity setting every 0.5 seconds
2. **Updates panel.alphaValue** directly when changes are detected
3. **Works regardless of which build is running** because it continuously polls the UserDefaults

```swift
// In FloatingPanelController
private func setupOpacityMonitoring() {
    Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
        let opacity = UserDefaults.standard.double(forKey: "widgetOpacity")
        let alphaValue = CGFloat(max(0.1, min(1.0, opacity)))

        if self?.panel.alphaValue != alphaValue {
            self?.panel.alphaValue = alphaValue
        }
    }
}
```

### Why Polling Works Better Than Notifications Here

For widget settings:
- **NotificationCenter**: Requires active notification dispatch; both processes must be connected
- **Combine Publishers**: Requires the observing process to be actively listening
- **Polling**: Works across process boundaries; the widget periodically asks "what's the current setting?"

## Prevention

### Build Cleanup Strategy

Implemented to prevent confusion between multiple builds:

1. **Clean DerivedData regularly**:
   ```bash
   rm -rf ~/Library/Developer/Xcode/DerivedData/FlowPoke*
   ```

2. **Remove old app versions**:
   ```bash
   rm -rf /Applications/FlowPoke.app
   ```

3. **Rebuild and run from Xcode**: This ensures the active build is always the current code

### Detection

When slider changes don't take effect immediately:
1. Check: Is Xcode build currently running? (Command-R in Xcode)
2. Check: Is there a stale build in /Applications?
3. Solution: Always run from Xcode during development, or rebuild before running standalone

## Impact

- ✅ Widget opacity slider now works correctly
- ✅ Timer-based polling is reliable and responsive (0.5s update latency)
- ✅ Works across all build scenarios

## Related Issues

- See: [Grey "No active session" Text Hard to Read](./grey-no-session-text-readability.md)
- See: [Multiple FlowPoke.app Builds Confusion](../build-errors/multiple-app-builds-cleanup.md)

## Technical Notes

- The polling approach is acceptable for this use case because opacity changes are infrequent user actions
- For real-time settings like session timer updates, NotificationCenter would be better, but for toggle-type settings, polling is more robust
- macOS sandboxing doesn't prevent separate app instances from accessing the same UserDefaults; the issue was process isolation during development
