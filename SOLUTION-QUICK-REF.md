# Flowpoke Redesign - Quick Reference

## What's New

### NSPanel Architecture (NOT SwiftUI WindowGroup)
- `FloatingPanel.swift` - Base class with position persistence
- Saves position as relative coordinates (0.0-1.0) for multi-monitor support
- Automatically relocates if off-screen
- Floats at `.floating` window level

### Alert Escalation System
Three-level progression with configurable delays:
- **Level 1**: Immediate, subtle (orange, 0.95 opacity)
- **Level 2**: After 30 seconds (orange, 1.0 opacity, scale 1.02)
- **Level 3**: After 2 minutes (red, 1.0 opacity, scale 1.05)

User can "Back to Work" or "Take Break" at any level.

### Goal Tracking & Celebration
- Animated progress ring in collapsed widget
- Shows goal percentage and time
- Once-per-day particle celebration when goal reached
- 20 colored particles floating upward for 1.5-2.5 seconds

### Expandable Widget
- **Collapsed**: 220w × 64h - Progress ring + app indicator
- **Expanded**: 280w × 320h - Full dashboard with app breakdown
- Tap to toggle with spring animation
- App usage bars color-coded by category

### Theme System - Amethyst Default
- 7 built-in themes: Amethyst, Violet Hour, Sparkle, Glass, Midnight, Soft, Mono
- Amethyst: Purple/indigo gradient, professional, high contrast
- ThemeManager singleton with UserDefaults persistence

### Singleton State Management
- `AppState.shared` - Global state with @Published properties
- `ThemeManager.shared` - Theme selection
- `AlertController.shared` - Alert coordination
- All persist to UserDefaults

### Activity Monitoring Loop
- 1-second timer in AppDelegate
- Tracks current app and window title
- Logs to SQLite database
- Checks for distractions against allowed apps

---

## File Structure

```
Flowpoke/
├── Infrastructure/
│   ├── FloatingPanel.swift          # NSPanel + position persistence
│   └── AlertOverlayPanel.swift      # Alert display + escalation
├── App/
│   ├── AppDelegate.swift            # Orchestration hub
│   ├── AppState.swift               # Global state singleton
│   └── FlowpokeApp.swift            # Entry point
├── Views/
│   ├── SimpleMenuBarView.swift      # Menu bar popover
│   ├── FloatingWidgetView.swift     # Compact widget + celebration
│   ├── DashboardView.swift          # Full stats (expandable)
│   └── SettingsView.swift           # User preferences
├── Themes/
│   └── Theme.swift                  # 7 themes + ThemeManager
└── Services/
    ├── ActivityMonitor.swift        # Accessibility API wrapper
    ├── DatabaseService.swift        # SQLite logging
    ├── CalendarService.swift        # EventKit integration
    ├── NotificationService.swift    # System notifications
    └── OpenRouterService.swift      # Chat API
```

---

## Core Settings

```swift
// Goal tracking
dailyGoalMinutes: Int = 240            // 4 hours

// Alert escalation
alertSecondDelaySeconds: Int = 30      // When Level 2 triggers
alertThirdDelayMinutes: Int = 2        // When Level 3 triggers (120 seconds)

// Breaks
breakDurationMinutes: Int = 5          // Options: 2, 5, 10, 15, 30

// UI
showFloatingWidget: Bool = true        // Toggle in settings
```

---

## Key Patterns

| Pattern | Files | Purpose |
|---------|-------|---------|
| **NSPanel Hosting** | FloatingPanel.swift, FloatingPanelController | Floating windows with persistence |
| **Escalation** | AlertOverlayPanel.swift, AlertController, AppDelegate | Progressive alert intensity |
| **Goal Tracking** | FloatingWidgetView.swift, AppState | Progress ring + celebration |
| **Expandable Widget** | FloatingWidgetView.swift, DashboardView | Compact ↔ Full stats toggle |
| **Singleton State** | AppState.swift, ThemeManager | Centralized, reactive state |
| **Activity Loop** | AppDelegate (checkActivity) | 1-sec monitoring + escalation |

---

## How It Works: User Flow

### Entering a Focus Session
1. User starts session with allowed apps (e.g., Xcode, Claude, Warp)
2. AppDelegate timer begins 1-sec monitoring loop
3. Widget shows progress ring at 0%

### User Gets Distracted
1. Switches to Twitter (non-allowed app)
2. **Level 1 Alert** appears immediately at top of screen
   - Orange warning, soft animation
   - Shows app name + duration (0 seconds)
   - "Back to Work" or "Take Break" buttons
3. After 30 seconds still in Twitter:
   - **Level 2 Alert** replaces Level 1
   - More opaque, slightly larger
4. After 2 more minutes:
   - **Level 3 Alert** replaces Level 2
   - Red warning, maximum prominence

### User Responds
**Option A: "Back to Work"**
- Switches to last productive app (Claude, Warp, etc.)
- Alert dismisses
- Escalation level resets to 1

**Option B: "Take Break"**
- App allows any usage for 5 minutes
- Escalation resets
- After break ends, monitoring resumes

### Goal Achievement
1. Widget progress ring fills as day progresses
2. When daily goal (4 hours) is reached:
   - 20 colored particles float upward
   - "goal reached!" label appears
   - Celebration only shows once per day
   - Auto-dismisses after 3 seconds

---

## Configuration Examples

### Make Alerts More Persistent
```swift
AppState.shared.alertSecondDelaySeconds = 60    // Wait 1 minute
AppState.shared.alertThirdDelayMinutes = 1      // Then escalate after 1 more minute
AppState.shared.breakDurationMinutes = 15       // Longer breaks
```

### Adjust Goal
```swift
@AppStorage("dailyGoalMinutes") var dailyGoal = 180  // 3 hours instead of 4
```

### Change Theme
```swift
ThemeManager.shared.setTheme(.glass)  // Glassmorphic instead of Amethyst
```

---

## Debugging

### Check Current Panel Position
```swift
if let panel = floatingPanelController?.window {
    print("Panel position: \(panel.frame)")
}
```

### View Alert State
```swift
print("Alert level: \(AlertController.shared.isVisible)")
print("Distraction duration: \(AppState.shared.distractionDuration)")
```

### Activity Monitoring
Check console logs:
```
Flowpoke: Monitoring started
Flowpoke: Focus session started - Deep Work
Flowpoke: Auto-detected meeting: Weekly Standup
```

---

## Next Steps to Extend

1. **Stats Window** - Add historical trends and analytics
2. **Chat Integration** - Wire OpenRouter API for "How much X?" queries
3. **Calendar Blocking** - Auto-focus during calendar events
4. **Pomodoro** - Built-in timer with predefined breaks
5. **Export Data** - JSON/CSV of daily/weekly stats

---

## Files to Study

**If you want to understand...**
- Floating windows → `FloatingPanel.swift`
- Alert escalation → `AlertOverlayPanel.swift` + `AppDelegate.checkAlertEscalation()`
- Goal tracking → `FloatingWidgetView.swift` + `checkForCelebration()`
- State management → `AppState.swift`
- Monitoring loop → `AppDelegate.startMonitoring()` + `checkActivity()`
- Themes → `Theme.swift` + `ThemeManager`
