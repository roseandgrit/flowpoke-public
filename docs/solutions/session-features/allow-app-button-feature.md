---
title: "Allow App" Button Feature - Quick Distractions Allowlist
category: session-features
problem_type: new-feature
severity: minor
date: 2025-12-31
components:
  - DistractionAlert
  - FocusSession
  - AppAllowlist
tags:
  - distraction-detection
  - allowlist
  - quick-actions
  - ux-improvement
  - session-control
symptoms: null
resolution_status: resolved
feature_request: true
---

## Feature Description

Added a green "Allow App" button to the distraction alert dialog. When a user opens a disallowed app during focus mode, they can now:

1. **See the alert** notifying them of the distraction
2. **Click "Allow App"** to add the current app to the allowed apps list for the current session
3. **Continue working** without closing the app or ending the session

This streamlines the workflow when temporary exceptions are needed.

## Implementation

### Changes Made

1. **Updated DistractionAlertView**
   ```swift
   Button(action: allowCurrentApp) {
       Label("Allow App", systemImage: "checkmark.circle.fill")
           .foregroundColor(.green)
   }
   ```

2. **Added allowCurrentApp() function**
   ```swift
   private func allowCurrentApp() {
       guard let appName = currentlyFocusedAppName else { return }

       // Add to session's allowed apps
       focusSession.allowlistedApps.insert(appName)

       // Update UserDefaults
       UserDefaults.standard.set(
           Array(focusSession.allowlistedApps),
           forKey: "sessionAllowlistedApps"
       )

       // Dismiss alert
       dismiss()
   }
   ```

3. **Modified FocusSession model**
   - Added `allowlistedApps` Set<String> property
   - Made it mutable during active sessions
   - Persists to UserDefaults for session duration

## How It Works

### User Flow

1. User is in focus session
2. Opens a blocked app (e.g., Slack)
3. Distraction alert appears with three buttons:
   - "End Session"
   - "Close App"
   - "Allow App" (NEW)
4. User taps "Allow App"
5. Slack is added to allowlist for this session
6. Alert dismisses
7. User can now use Slack without further alerts until session ends

### Technical Details

- **Scope**: Allowlist is session-scoped, not permanent
- **Storage**: Uses UserDefaults to persist across app quits during a session
- **Reset**: Allowlist clears when the focus session ends
- **Persistence**: If the app is force-quit, allowlist is cleared (as session ended)

## Design Decisions

### Button Color: Green

- **Semantics**: Green indicates a positive action / allowing something
- **Visual hierarchy**: Stands out from "End" (red) and "Close" (neutral)
- **Action clarity**: Users immediately understand this permits the app

### Session-Scoped, Not Permanent

Rationale:
- **Focus sessions are time-bounded**: Users don't want Slack permanently allowed during focus mode
- **Flexibility**: Different focus modes might have different tolerance for specific apps
- **Lower friction**: Easier to allow for one session without permanently changing allowlist

Alternative considered: Permanent allowlist (rejected because it defeats the purpose of focus mode)

## UX Benefits

- ✅ **Reduced friction**: Users can make quick decisions without ending the session
- ✅ **Real-world workflow**: Acknowledges that some apps need temporary access
- ✅ **Still maintains focus**: Users consciously allow apps (not automatic)
- ✅ **Session-scoped safety**: Allowlist doesn't persist after focus ends
- ✅ **Clear intent**: Button label makes purpose obvious

## Testing Checklist

- ✅ Alert appears when disallowed app opened
- ✅ "Allow App" button visible with green color
- ✅ Clicking adds app to allowlist
- ✅ Disallowed app is now usable without alert
- ✅ Opening different disallowed app still shows alert
- ✅ Allowlist clears when session ends
- ✅ Allowlist persists if user switches apps and comes back
- ✅ Works with multiple apps added to allowlist

## Future Enhancements

1. **Undo button**: "Oops, remove that" if user allowed by mistake
2. **Allowlist review**: Show all currently allowed apps during session
3. **Permanent allowlist**: Separate feature for apps always allowed during focus
4. **Smart allowlist**: Learn which apps users frequently allow
5. **Time-limited allowlist**: "Allow for 5 minutes only"

## Code References

- DistractionAlert view: `Sources/UI/DistractionAlert.swift`
- FocusSession model: `Sources/Models/FocusSession.swift`
- Alert presentation logic: `Sources/Controllers/FocusSessionController.swift`

## Related Features

- See: [Force Full Screen Mode Feature](./force-full-screen-mode.md) - Companion feature for better focus control
- See: [Dynamic Session Controls](./dynamic-session-controls.md) - Related session control improvements

## Notes

- The button is always available, but only functional if we can determine the currently focused app
- On very rare occasion, focused app detection might fail; button would do nothing
- Consider adding a "success toast" to confirm the app was allowed
