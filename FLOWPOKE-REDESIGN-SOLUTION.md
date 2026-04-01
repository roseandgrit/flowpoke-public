# Flowpoke Redesign: Complete Solution

## Overview

This document captures the complete architectural redesign of Flowpoke - a macOS menu bar app for focus/productivity tracking with floating widgets, escalating alerts, and real-time activity monitoring.

**Key Achievement**: Converted from traditional SwiftUI WindowGroup-based UI to a professional system using native NSPanel floating windows with persistence, multi-level alert escalation, and goal-tracking celebration mechanics.

---

## Architecture Pattern: NSPanel Floating Windows

### Problem Solved
SwiftUI's WindowGroup is not ideal for:
- Persistent floating panels that stay above other windows
- Position persistence across sessions
- Independent window lifecycle management
- Multi-panel coordination (widget + alerts)

### Solution: Native NSPanel Architecture

#### 1. FloatingPanel.swift - Base Floating Window Class

A custom NSPanel subclass that handles position persistence and screen management:

**Location**: `./Flowpoke/Infrastructure/FloatingPanel.swift`

**Key Features**:
- Floats at `.floating` window level
- Saves position as relative coordinates (0.0-1.0) for multi-monitor support
- Automatically relocates if off-screen after monitor changes
- Movable by background
- Can become key window but not main window

**Position Persistence Logic**:
```swift
func savePosition() {
    guard let screen = self.screen ?? NSScreen.main else { return }

    // Save as relative position (0.0-1.0) for resolution independence
    let relativeX = (frame.origin.x - screen.visibleFrame.origin.x) / screen.visibleFrame.width
    let relativeY = (frame.origin.y - screen.visibleFrame.origin.y) / screen.visibleFrame.height

    UserDefaults.standard.set(relativeX, forKey: Self.positionKey + ".x")
    UserDefaults.standard.set(relativeY, forKey: Self.positionKey + ".y")
    UserDefaults.standard.set(screen.displayID, forKey: Self.screenIDKey)
}
```

#### 2. FloatingPanelController - Unified Panel Management

**Location**: `./Flowpoke/Infrastructure/FloatingPanel.swift`

Wraps FloatingPanel with SwiftUI content hosting:

**Key Methods**:
- `show<Content: View>(content: Content)` - Display panel with SwiftUI content
- `updateContent<Content: View>(_ content: Content)` - Update content without recreating panel
- `toggle()` - Show/hide panel
- `var window: NSWindow?` - Access panel for positioning relative alerts

---

## Alert Escalation System

### Problem Solved
Simple binary alerts don't work well - users ignore first distraction warnings, but persistent nagging is annoying. Solution: progressive escalation.

### Architecture: Multi-Level Alert Escalation

#### 1. AlertLevel Enum

**Location**: `./Flowpoke/Infrastructure/AlertOverlayPanel.swift`

Three levels of escalation with visual feedback:

```swift
enum AlertLevel: Int {
    case first = 1   // Instant, subtle (orange 0.8 opacity)
    case second = 2  // +30s, more noticeable (orange 1.0 opacity, scale 1.02)
    case third = 3   // +2m, persistent (red, scale 1.05)

    var opacity: Double {
        switch self {
        case .first: return 0.95
        case .second: return 0.98
        case .third: return 1.0
        }
    }

    var scale: CGFloat {
        switch self {
        case .first: return 1.0
        case .second: return 1.02
        case .third: return 1.05
        }
    }
}
```

#### 2. AlertOverlayPanel - Distraction Alert Panel

**Location**: `./Flowpoke/Infrastructure/AlertOverlayPanel.swift`

Floating alert that appears at top of screen:

**Key Features**:
- Floats at `.statusBar` level (above other windows)
- Positioned at top-center of screen
- Animated fade-in (0.2s duration)
- Auto-dismiss with configurable timeout
- Supports escalation content updates

#### 3. AlertController - Escalation Logic

**Location**: `./Flowpoke/Infrastructure/AlertOverlayPanel.swift`

Singleton managing escalation timing and display:

**Key Methods**:
- `showAlert(...)` - Display alert with specified level
- `updateAlert(...)` - Update existing alert (for escalation)
- `dismiss()` - Hide alert and reset level
- `var isVisible: Bool` - Check if alert currently showing

#### 4. Escalation Trigger Logic

**Location**: `./Flowpoke/App/AppDelegate.swift`

Lines 355-388 implement the escalation state machine:

```swift
switch alertLevel {
case .first:
    let secondDelay = Double(appState.alertSecondDelaySeconds)  // Default 30s
    if timeSinceLastAlert >= secondDelay {
        alertLevel = .second
        lastAlertTime = Date()
        showEscalatingAlert(app: app, duration: duration)
    }

case .second:
    let thirdDelay = Double(appState.alertThirdDelayMinutes * 60)  // Default 2 min
    if timeSinceLastAlert >= thirdDelay {
        alertLevel = .third
        lastAlertTime = Date()
        showEscalatingAlert(app: app, duration: duration)
    }

case .third:
    if timeSinceLastAlert >= 10 {  // Update every 10 seconds
        lastAlertTime = Date()
        showEscalatingAlert(app: app, duration: duration)
    }
}
```

### User Experience Flow

1. **User goes to non-allowed app** (e.g., Twitter)
   - First alert appears immediately with orange warning
   - Soft animation, slightly transparent

2. **After 30 seconds (configurable)**
   - Alert updates to Level 2
   - More opaque, slightly larger scale
   - Same app + duration display

3. **After 2 additional minutes (configurable)**
   - Alert escalates to Level 3
   - Red warning, maximum opacity, largest scale
   - More aggressive/persistent

4. **User responds** by:
   - "Back to Work" → Switches to last productive app, resets level
   - "Take Break" → Sets break end time, allows app use, resets after break

---

## Goal Progress & Celebration System

### Problem
Users need motivation and feedback for achieving daily goals. One-time celebration gets lost in UI.

### Solution: Once-Per-Day Celebration with Particle Effects

#### FloatingWidgetView.swift - Goal Progress Display

**Location**: `./Flowpoke/Views/FloatingWidgetView.swift`

**Key Features**:
- Collapsed state: Progress ring (44x44) + current app indicator
- Expanded state: Full DashboardView with app breakdown
- Smooth spring animation transition
- Tap to toggle between states
- Auto-refresh every 60 seconds

**Progress Ring Implementation**:
```swift
private var goalProgress: Double {
    let goalSeconds = dailyGoalMinutes * 60
    guard goalSeconds > 0 else { return 0 }
    return min(1.0, Double(totalSeconds) / Double(goalSeconds))
}

Circle()
    .trim(from: 0, to: goalProgress)
    .stroke(
        goalAchieved ? Color.green : theme.accent,
        style: StrokeStyle(lineWidth: 3, lineCap: .round)
    )
    .rotationEffect(.degrees(-90))
    .animation(.easeInOut(duration: 0.3), value: goalProgress)
```

#### CelebrationView - Particle Animation

**Location**: `./Flowpoke/Views/FloatingWidgetView.swift`

Lines 236-294 implement particle celebration:

**Key Features**:
- 20 colored particles (purple, pink, yellow, green, blue, orange)
- Particles spawn from bottom, float upward
- Random horizontal drift during animation
- 1.5-2.5 second float duration
- 0.5 second fade-out delay

**Once-Per-Day Tracking**:
```swift
private func checkForCelebration() {
    let todayKey = "celebratedGoal_\(dateKey)"
    let alreadyCelebrated = UserDefaults.standard.bool(forKey: todayKey)

    if goalAchieved && !alreadyCelebrated && !hasShownCelebrationToday {
        hasShownCelebrationToday = true
        UserDefaults.standard.set(true, forKey: todayKey)

        withAnimation {
            showCelebration = true
        }

        // Auto-hide after 3 seconds
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            withAnimation {
                showCelebration = false
            }
        }
    }
}
```

---

## Dashboard & Stats System

### Problem
Users need to understand their productivity patterns and current progress without cluttering the compact widget.

### Solution: Expandable Dashboard with Metrics

#### DashboardView - Full Statistics Panel

**Location**: `./Flowpoke/Views/DashboardView.swift`

**Frame**: 280w x 320h

**Sections**:

1. **Goal Progress Section**
   - "Today's Focus" header with time display
   - Animated progress bar (0-100%)
   - Goal text with percentage
   - Color changes to green when goal achieved

2. **Today's Apps Section**
   - Scrollable list of top 10 apps
   - Time bar per app with category-based coloring:
     - Productive (Xcode, Cursor, Warp, Claude): Green
     - Communication (Slack, Discord, Messages, Zoom): Blue
     - Browser/Research (Dia, Safari, Chrome, Firefox): Purple/Accent
     - Social/Distraction (Twitter, Instagram, YouTube): Orange
     - Other: Gray

#### AppUsageRow - Individual App Stats

**Location**: `./Flowpoke/Views/DashboardView.swift`

Lines 177-258 implement per-app display:

**Features**:
- App name + time display
- Proportional time bar (relative to highest usage)
- Category-based coloring
- Monospaced digits for time

#### Expand/Collapse Mechanic

**Location**: `./Flowpoke/Views/FloatingWidgetView.swift`

Lines 27-36:
```swift
VStack(spacing: 0) {
    if isExpanded {
        DashboardView()
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
    } else {
        collapsedContent
            .transition(.opacity.combined(with: .scale(scale: 1.05)))
    }
}
.onTapGesture {
    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
        isExpanded.toggle()
    }
}
```

---

## Theme System: Amethyst Default

### Problem
App needed visual polish and multiple theme options for user preference.

### Solution: Flexible Theme System with 7 Built-in Themes

#### Theme.swift - Definition & Manager

**Location**: `./Flowpoke/Themes/Theme.swift`

**Theme Structure**:
```swift
struct Theme: Identifiable, Equatable {
    let id: String
    let name: String
    let emoji: String

    // Colors
    let primary: Color
    let secondary: Color
    let accent: Color
    let background: Color
    let surface: Color
    let text: Color
    let textSecondary: Color

    // Style
    let cornerRadius: CGFloat
    let shadowRadius: CGFloat
    let blurRadius: CGFloat
    let hasParticles: Bool
    let gradientColors: [Color]?
}
```

#### Built-in Themes

**Amethyst (NEW DEFAULT)** - Lines 147-163
```swift
static let amethyst = Theme(
    id: "amethyst",
    name: "Amethyst",
    emoji: "💎",
    primary: Color(hex: "8B5CF6"),      // Purple
    secondary: Color(hex: "7C3AED"),    // Dark purple
    accent: Color(hex: "A78BFA"),       // Light purple
    background: Color(hex: "18181B"),   // Near black
    surface: Color(hex: "27272A").opacity(0.95),
    text: Color.white,
    textSecondary: Color(hex: "A1A1AA"),
    cornerRadius: 12,
    shadowRadius: 12,
    blurRadius: 0,
    hasParticles: false,
    gradientColors: [Color(hex: "8B5CF6"), Color(hex: "6366F1")]
)
```

**Other Available Themes**:
- **Violet Hour** - Purple gradient, soft glows
- **Sparkle** - Playful, stars, light purples/pinks
- **Glass** - Frosted glassmorphism, professional
- **Midnight** - Deep purple/black, neon accents
- **Soft** - Pastels, lavender, cozy
- **Mono** - Black/white, ultra minimal

#### ThemeManager - Singleton Theme State

**Location**: `./Flowpoke/Themes/Theme.swift`

Lines 207-236:

**Features**:
- Singleton pattern for global theme
- @Published for reactive updates
- Auto-saves preference to UserDefaults
- Loads on init with fallback to Amethyst

### Amethyst Theme Choice Rationale

The new default theme is **Amethyst** (purple/indigo) because:
- Professional yet modern aesthetic
- Good contrast for readability (white text on dark background)
- Supports both dark + light UI elements
- Gradient (purple to indigo) creates visual interest without distraction
- Aligns with Flowpoke's brand (purple = flow state)
- Medium shadow (12pt) provides subtle depth

---

## AppState & Settings Persistence

### Problem
Need centralized state management for all app settings, alert levels, goals, and session data.

### Solution: Singleton ObservableObject

#### AppState.swift - Global State Container

**Location**: `./Flowpoke/App/AppState.swift`

**State Categories**:

1. **Theme** (Line 9)
   - `currentTheme: Theme = .amethyst`

2. **Focus Session** (Lines 12-14)
   - `currentSession: FocusSession?`
   - `focusState: FocusState` (idle, focusing, onBreak, inMeeting)
   - `sessionTimeRemaining: TimeInterval`

3. **Activity Tracking** (Lines 17-22)
   - `currentApp: String`
   - `currentWindowTitle: String`
   - `isDistracted: Bool`
   - `distractionDuration: TimeInterval`
   - `distractionStartTime: Date?`

4. **Alert Escalation Settings** (Lines 41-43)
   - `breakDurationMinutes: Int = 5`
   - `alertSecondDelaySeconds: Int = 30`
   - `alertThirdDelayMinutes: Int = 2`

5. **Alert State** (Lines 46-47)
   - `currentAlertLevel: Int` (0 = none, 1-3 = level)
   - `lastProductiveApp: String`

6. **Settings** (Lines 34-38)
   - `showFloatingWidget: Bool`
   - `alertStyle: AlertStyle`
   - `graceperiodSeconds: Int`
   - `openRouterAPIKey: String`

**Persistence** (Lines 179-230):
- `loadSettings()` - Load all settings from UserDefaults on init
- `saveSettings()` - Persist current state
- Extension method `UserDefaults.contains(key:)` for checking if key exists

---

## AppDelegate: Orchestration Hub

### Problem
Multiple systems (monitoring, alerts, calendar, panel management) need coordination.

### Solution: AppDelegate as Central Orchestrator

**Location**: `./Flowpoke/App/AppDelegate.swift`

#### Initialization Flow

**applicationDidFinishLaunching** (Lines 19-47):
```
1. Hide dock icon (accessory app)
2. Setup menu bar popover
3. Setup floating widget panel
4. Initialize database service
5. Load OpenRouter API key from env
6. Initialize calendar service
7. Request accessibility + notification permissions
8. Start monitoring timer
```

#### Floating Widget Management (Lines 50-79)

**setupFloatingWidget()**:
- Creates FloatingPanelController
- Shows if enabled in settings
- Passes FloatingWidgetView with AppState environment

**setFloatingWidgetVisible()**:
- Show/hide widget from settings
- Recreates panel with latest content

#### Activity Monitoring Loop (Lines 239-294)

**startMonitoring()** - Lines 239-252:
- Creates 1-second timer
- Calls `checkActivity()` every second

**checkActivity()** - Lines 261-294:
1. Get current app from ActivityMonitor
2. Update AppState.currentApp
3. Log activity to database (1 sec duration)
4. If in active session, check for distraction
5. Update menu bar display

#### Distraction Detection (Lines 296-353)

**checkForDistraction()** - Lines 296-353:
1. Check if currently on break
2. Get allowed apps from current session
3. Check if current app is allowed
4. If not allowed:
   - If first distraction: show level 1 alert immediately
   - Update distraction duration
   - Check if should escalate
5. If allowed:
   - If was distracted: reset state and dismiss alert

#### Alert Escalation (Lines 355-388)

**checkAlertEscalation()** - State machine with three cases:

**Level 1 → Level 2**:
- Trigger after `alertSecondDelaySeconds` (default 30s)

**Level 2 → Level 3**:
- Trigger after `alertThirdDelayMinutes * 60` (default 120s)

**Level 3 (Persistent)**:
- Update display every 10 seconds

#### Break Handling (Lines 424-437)

**handleTakeBreak()**:
- Set `breakEndTime` to now + breakDurationMinutes
- Reset alert escalation level
- While break is active, distraction checks are skipped

#### App Switching (Lines 439-450)

**switchToApp()**:
- Uses NSWorkspace to find running app by name
- Activates with `activateIgnoringOtherApps`

---

## Files Architecture Summary

| File | Purpose | Key Pattern |
|------|---------|-------------|
| **FloatingPanel.swift** | Base NSPanel with position persistence | Native platform, UserDefaults relative coordinates |
| **AlertOverlayPanel.swift** | Alert display panel with escalation levels | Multi-level enum, content updates for escalation |
| **AppDelegate.swift** | Central orchestration hub | Timer loop, state coordination, escalation logic |
| **AppState.swift** | Global state singleton | ObservableObject + UserDefaults persistence |
| **DashboardView.swift** | Full statistics display | Expandable from collapsed widget, app breakdown |
| **FloatingWidgetView.swift** | Compact widget + goal progress + celebration | Toggleable, particle effects, once-per-day tracking |
| **Theme.swift** | Theme system with 7 themes | Struct-based, ThemeManager singleton, hex color extension |
| **SimpleMenuBarView.swift** | Menu bar popover | Quick access to sessions, settings |
| **FlowpokeApp.swift** | App entry point | Minimal, AppDelegate-driven |
| **SettingsView.swift** | User preferences | Alert escalation sliders, goal slider, toggles |

---

## Key Design Patterns

### 1. **NSPanel + SwiftUI Hosting**
- Use native NSPanel for floating windows (not WindowGroup)
- Host SwiftUI content via NSHostingView
- Separate panel lifecycle from content updates
- Position persistence across sessions

### 2. **Position Persistence with Relative Coordinates**
- Save as 0.0-1.0 relative to screen visible frame
- Works across multiple monitors and resolutions
- Validates on-screen before showing
- Relocates to primary screen if monitor disconnected

### 3. **Progressive Alert Escalation**
- AlertLevel enum with configurable delays
- Visual intensity increases (opacity, scale, color)
- State machine with three levels
- Respects user "take break" context
- Resets on return to allowed apps

### 4. **Once-Per-Day Celebration**
- Date-keyed UserDefaults flag
- Checked on every refresh (60-second intervals)
- Non-blocking animation overlay
- Auto-dismisses after 3 seconds

### 5. **Expandable Widget**
- Collapsed state: progress ring + status indicator (220w x 64h)
- Expanded state: full dashboard with app breakdown (280w x 320h)
- Smooth spring animation transition
- Tap to toggle

### 6. **Singleton Pattern**
- AppState, ThemeManager, AlertController, DatabaseService
- Shared across app with environment object injection
- Centralized state + persistence
- Single source of truth

### 7. **Theme System**
- Struct-based Theme definition with full customization
- 7 built-in themes (Amethyst is new default)
- ThemeManager for global theme state
- UserDefaults persistence of selection
- Hex color extension for easy definition

### 8. **Activity Monitoring Loop**
- 1-second timer in AppDelegate
- Stateful distraction tracking
- Time-based escalation checks
- Database persistence

---

## Configuration Defaults

```swift
// Goal tracking
dailyGoalMinutes: Int = 240            // 4 hours default

// Break handling
breakDurationMinutes: Int = 5          // 2, 5, 10, 15, 30 options

// Alert escalation
alertSecondDelaySeconds: Int = 30      // When to show level 2
alertThirdDelayMinutes: Int = 2        // When to show level 3 (120 seconds)

// UI behavior
showFloatingWidget: Bool = true        // Toggle in settings

// Theme style (Amethyst)
cornerRadius: CGFloat = 12             // Rounded corners
shadowRadius: CGFloat = 12             // Drop shadow depth
```

---

## Implementation Checklist

- [x] NSPanel floating window with position persistence
- [x] Alert escalation system (3 levels)
- [x] Goal progress tracking with ring visualization
- [x] Once-per-day celebration with particles
- [x] Expandable/collapsible widget
- [x] Dashboard with app usage breakdown
- [x] Theme system with 7 themes (Amethyst default)
- [x] AppState singleton with UserDefaults persistence
- [x] Activity monitoring loop (1 sec)
- [x] Distraction detection and break handling
- [x] Menu bar popover
- [x] Calendar integration (EventKit)
- [ ] Stats detail window with trends
- [ ] OpenRouter chat integration
- [ ] Data export functionality

---

## Future Enhancements

1. **Stats Detail Window** - Full session history and trends
2. **OpenRouter Chat Integration** - "How much time on X?" queries
3. **Data Export** - JSON/CSV export for analysis
4. **Custom Presets** - User-defined app sets for different work modes
5. **Keyboard Shortcuts** - Quick pause/resume focus sessions
6. **Calendar Blocking** - Auto-focus during "Deep Work" calendar events
7. **Pomodoro Mode** - Built-in timer intervals with breaks
8. **Weekly Summaries** - Aggregate stats and insights
9. **App Categories** - Custom app categorization
10. **Break Reminders** - Smart break suggestions based on activity patterns

---

## Conclusion

This redesign transforms Flowpoke from a basic activity tracker into a sophisticated focus management system with:

- **Professional floating UI** using native NSPanel architecture
- **Progressive escalation** for better distraction handling
- **Motivational goal tracking** with celebration mechanics
- **Flexible theming system** for personalization
- **Clean state management** and persistence
- **Real-time monitoring** with database logging
- **Multi-level alerts** with user context awareness

The NSPanel-based approach provides stability and control not available through SwiftUI's WindowGroup, while maintaining modern UI through SwiftUI's composability.
