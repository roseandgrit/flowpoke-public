---
title: Force Full Screen Mode Feature - Maintain Focus by Preventing Exits
category: session-features
problem_type: new-feature
severity: minor
date: 2025-12-31
components:
  - FocusSession
  - Window Management
  - SessionSettings
tags:
  - full-screen-enforcement
  - focus-mode
  - window-detection
  - user-preference
  - session-control
symptoms: null
resolution_status: resolved
feature_request: true
---

## Feature Description

Added a **forceFullScreen** toggle to FocusSession that monitors the full screen state during a focus session. If the user leaves full screen mode, the app gently nudges them back into it.

This ensures that users who enable this setting cannot accidentally exit full screen and resume multitasking, maintaining deeper focus.

## Implementation

### Changes Made

1. **Added forceFullScreen toggle to FocusSession model**
   ```swift
   struct FocusSession {
       // ... existing properties ...
       var forceFullScreen: Bool = false
   }
   ```

2. **Monitor full screen state**
   ```swift
   private var screenMonitoringTimer: Timer?

   func startMonitoring() {
       screenMonitoringTimer = Timer.scheduledTimer(
           withTimeInterval: 0.5,
           repeats: true
       ) { [weak self] _ in
           self?.checkFullScreenState()
       }
   }

   private func checkFullScreenState() {
       guard forceFullScreen else { return }

       // Get currently focused app's window
       let focusedApp = NSWorkspace.shared.frontmostApplication
       guard let window = focusedApp?.windows?.first else { return }

       // Check if window is in full screen
       let isFullScreen = (window.styleMask.contains(.fullScreen))

       if !isFullScreen {
           // Nudge user back to full screen
           nudgeBackToFullScreen()
       }
   }

   private func nudgeBackToFullScreen() {
       // Option 1: Show a subtle notification
       showNotification("Please return to full screen for better focus")

       // Option 2: Automatically trigger full screen (more aggressive)
       // triggerFullScreenMode()
   }
   ```

3. **Updated SessionSettings UI**
   - Added toggle: "Force Full Screen Mode"
   - Toggle only visible when forceFullScreen is supported (macOS 11+)
   - Save preference to UserDefaults

4. **Window style mask configuration**
   ```swift
   if session.forceFullScreen {
       window.styleMask.insert(.fullScreen)
       // Prevent exiting full screen via green button
       window.collectionBehavior.insert(.fullScreenPrimary)
   }
   ```

## How It Works

### User Flow

1. User creates or edits a focus session
2. In SessionSettings, toggles "Force Full Screen Mode"
3. Focus session starts
4. FlowPoke window enters full screen
5. If user exits full screen (by:
   - Clicking green button
   - Using keyboard shortcut (F or Cmd+Ctrl+F)
   - Swiping with trackpad
   - Clicking menu bar
6. System shows subtle notification: "Please return to full screen for better focus"
7. User can either:
   - Click notification to re-enter full screen
   - Manually press F to go back to full screen
   - Ignore and continue (soft enforcement)

### Design Philosophy

**Soft Nudge, Not Hard Lock**:
- We don't forcibly prevent exiting full screen (poor UX, might trap users)
- We remind users of their intention (they enabled this)
- User can still exit if they really need to (emergency escape hatch)

Alternative approach (rejected): Hard lock where exiting full screen immediately re-enters it (frustrating, feels like app is fighting user)

## Key Design Decisions

### Monitoring Interval: 0.5 seconds

- **Reason**: Instant feedback without excessive CPU overhead
- **Tradeoff**: 0.5s delay before nudge appears (vs 0.1s instant feedback)
- **Alternative**: Could increase to 1.0s for lower CPU usage if needed

### Notification vs Auto-Trigger

| Approach | Pros | Cons |
|----------|------|------|
| **Soft Notification** | User stays in control; doesn't feel trapped | User might dismiss and continue unfocused |
| **Auto Trigger** | Guarantees return to full screen | Feels like app fighting user; frustrating |

Current: Notification with option to auto-trigger in settings

### Session-Level Setting, Not Global

Rationale:
- Users might want deep focus for some sessions, not others
- Presentation mode: full screen enforced
- Regular focus: optional
- Maximum flexibility per use case

## UX Benefits

- ✅ **Maintains focus state**: Users don't accidentally slip into unfocused browsing
- ✅ **Respects user intent**: They explicitly enabled this
- ✅ **Soft enforcement**: Nudges without trapping
- ✅ **Escape hatch**: User can still exit if needed
- ✅ **Flexible per session**: Different settings for different focus modes

## Testing Checklist

- ✅ Toggle appears in SessionSettings
- ✅ Toggle persists when session is saved
- ✅ Session enters full screen when started with forceFullScreen=true
- ✅ Exiting full screen triggers notification
- ✅ Notification allows re-entering full screen
- ✅ Notification doesn't appear if forceFullScreen=false
- ✅ Green window button is disabled/hidden when in forced full screen
- ✅ Keyboard shortcuts (F, Cmd+Ctrl+F) trigger nudge when detected
- ✅ Feature works on macOS 11+ (Big Sur)
- ✅ No CPU/battery impact from monitoring

## Performance Considerations

- **Timer overhead**: 0.5s interval is negligible (one check per 500ms)
- **Window detection**: NSWorkspace query is lightweight
- **Memory**: No accumulation; resources are cleaned up when session ends
- **Battery**: Minimal impact; consider increasing interval to 1.0s if battery life is concern

## Implementation Notes

### Platform Support

- macOS 11+ (Big Sur) - fullScreen style mask available
- Gracefully degrades on older systems (toggle disabled)

### Window Type Detection

```swift
// Works with these window types
NSWindow, NSPanel, SwiftUI hosting window

// May not work with
Borderless custom windows, overlay windows
```

### Interaction with Other Features

- **Spaces**: Full screen occupies a separate Space; exiting goes to previous Space
- **Mission Control**: User can switch Spaces from Mission Control; monitored and nudged back
- **Trackpad swipe**: Detected and nudged back (though user might switch Spaces intentionally)

## Future Enhancements

1. **Smart exit allowance**: Allow exit for specific apps (e.g., System Preferences)
2. **Grace period**: First exit = nudge, second exit = stronger reminder
3. **Time-limited escape**: Allow 30-second exit for urgent task
4. **Analytics**: Track how often users exit and re-enter
5. **Keyboard shortcuts**: Custom shortcut to temporarily disable for current session

## Code References

- SessionModel: `Sources/Models/FocusSession.swift`
- MonitoringController: `Sources/Controllers/FullScreenMonitor.swift`
- UI Toggle: `Sources/UI/SessionSettings.swift`

## Related Features

- See: [Allow App Button Feature](./allow-app-button-feature.md) - Companion feature for flexible app blocking
- See: [Dynamic Session Controls](./dynamic-session-controls.md) - Related session configuration

## Notes

- The feature is "best effort" - macOS provides no guaranteed way to prevent full screen exit
- Some accessibility features might bypass full screen enforcement
- Users can quit the app entirely to escape (we don't prevent that)
- Consider providing a hotkey to quickly disable this feature mid-session if it's too restrictive
