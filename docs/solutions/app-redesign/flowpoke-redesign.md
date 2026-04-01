---
title: Flowpoke Redesign - Floating Widget + Dashboard
slug: flowpoke-redesign
date: 2025-12-30
status: complete
problem_type: app_redesign
components:
  - Views
  - Infrastructure
  - App
  - Themes
tags:
  - macOS
  - SwiftUI
  - UI/UX
  - floating-widget
  - activity-tracking
keywords:
  - floating panel
  - dashboard
  - activity monitoring
  - alert escalation
  - goal tracking
symptoms:
  - Menu bar popover was limited (required constant clicking)
  - No always-visible focus timer
  - Distraction alerts were too passive
  - No clear view of daily activity breakdown
  - Missing daily goal tracking
scale: "3"
effort: "8"
impact: high
learnings:
  - NSPanel floating windows require proper window level and collision detection
  - macOS Accessibility API has limitations (profile detection not accessible)
  - Progressive disclosure (collapsed/expanded widget) reduces complexity
  - Alert escalation (instant -> +30s -> +2m) provides better UX than single alert
decisions:
  - Cut profile detection when Dia's indicator proved inaccessible
  - Simplified to single theme (Amethyst) to reduce scope
  - Used UserDefaults for settings (no database migrations needed)
  - Position persistence via relative screen coordinates (handles multi-monitor)
---

# Flowpoke Redesign: Floating Widget + Dashboard

## Problem Statement

Flowpoke started as a menu bar popover app, but this had critical limitations:

1. **Hidden by default** - Required constant clicking to access
2. **No persistent timer** - Users couldn't see at a glance how long they'd been focused
3. **Poor alert UX** - Single distraction alert wasn't effective
4. **No activity context** - Had to open menu bar to see which apps consumed time
5. **Missing feedback loop** - No clear daily goal progress

**Key Symptom**: Users couldn't stay accountable because the app was hidden from view.

## Solution Overview

Transform Flowpoke from a menu bar app into a **floating widget + dashboard system** with **escalating alerts** and **simple goal tracking**.

### Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                        Desktop                              │
│                                                             │
│   ┌──────────┐                                             │
│   │ Collapsed│ ◄─────────────────────────────────────────┐ │
│   │  Widget  │                   Click to expand           │ │
│   │ ⏱ 2:34  │                                             │ │
│   │ Xcode   │─────────────────────────────────────────────┤ │
│   └──────────┘                                             │ │
│                                                             │ │
│                  ┌─────────────────────────────────┐       │ │
│                  │      Expanded Dashboard        │       │ │
│                  │ • Today's app usage breakdown  │◄──────┘ │
│                  │ • Time bars per app (sorted)   │         │
│                  │ • Daily goal progress          │         │
│                  │ • Celebration animation        │         │
│                  └─────────────────────────────────┘         │
│                                                             │
│   ┌────────────────────────────────────────────────────┐   │
│   │    Alert: "Twitter - 2 min"   (escalation #1)     │   │
│   │  [Back to Work]    [5 min break]                  │   │
│   └────────────────────────────────────────────────────┘   │
│                                                             │
│   Menu Bar: [●] 2:34 focus timer always visible           │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## Implementation Details

### Phase 1: Floating Widget + Dashboard

#### Key Components

**FloatingPanel.swift** - Custom NSPanel subclass
```swift
class FloatingPanel: NSPanel {
    // Always on top (.floating window level)
    // Hides during fullscreen apps
    // Draggable with position persistence
    // Relocates to primary monitor if saved position off-screen

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 280, height: 100),
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        level = .floating
        isOpaque = false
        backgroundColor = .clear
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }
}
```

**FloatingWidgetView.swift** - Collapsed state
- Timer display (daily total focus time)
- Current app name with category indicator
- Click to expand to dashboard

**DashboardView.swift** - Expanded state
- Scrollable list: "Today's Apps" sorted by time descending
- Simple Rectangle time bars (color-coded by app category)
- Daily goal progress bar at top
- "Goal reached!" celebration when achieved

#### Position Persistence

Stores position relative to screen (0.0-1.0) to handle multi-monitor scenarios:

```swift
struct WidgetPosition: Codable {
    let screenID: String      // Display identifier
    let relativeX: CGFloat    // 0.0-1.0 relative to screen width
    let relativeY: CGFloat    // 0.0-1.0 relative to screen height
}

@AppStorage("widgetPosition") var savedPosition: Data?

// On launch, relocate if saved screen no longer available
func validatePosition(_ pos: WidgetPosition) -> CGPoint {
    if let screen = NSScreen.screens.first(where: { $0.displayID == pos.screenID }) {
        return CGPoint(
            x: screen.visibleFrame.origin.x + (screen.visibleFrame.width * pos.relativeX),
            y: screen.visibleFrame.origin.y + (screen.visibleFrame.height * pos.relativeY)
        )
    }
    // Fall back to primary screen center
    return NSScreen.main?.visibleFrame.center ?? .zero
}
```

**Menu Bar Simplification**
- Shows: `● 2:34` (status indicator + time)
- Click opens minimal popover with Settings/Focus buttons
- Removed: All detail views from menu bar (now in floating dashboard)

### Phase 2: Escalating Alerts

#### Alert Levels

Three-tier escalation (all configurable):

| Level | Trigger | Default Timing | Visual |
|-------|---------|----------------|--------|
| 1. **Instant** | User switches to distraction app | 0 seconds | Subtle |
| 2. **Persistent** | Still on app after grace period | +30 seconds | Moderate |
| 3. **Insistent** | Still distracted after longer period | +2 minutes | Bold |

#### AlertOverlayPanel.swift

```swift
class AlertOverlayPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 70),
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        level = .statusBar  // Above floating widget
        isOpaque = false
        backgroundColor = .clear
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func positionAtTopCenter(ofScreen: NSScreen) {
        let x = ofScreen.visibleFrame.midX - frame.width / 2
        let y = ofScreen.visibleFrame.maxY - frame.height - 20
        setFrameOrigin(NSPoint(x: x, y: y))
    }
}
```

#### Alert UI

Clean, two-action design:
- **Left**: App name + time spent ("Twitter - 2 min 15s")
- **Center**: Time on current app
- **Right**: Two buttons
  - "Back to Work" - switches to last productive app window
  - "X min break" - pauses distraction detection for configured duration

#### AppDelegate Alert Logic

```swift
// Track distraction state
var distractionStartTime: Date?
var lastProductiveApp: NSRunningApplication?
var alertLevel: AlertLevel = .none
var breakEndTime: Date?

func detectDistraction(currentApp: String, lastAllowedApps: [String]) {
    let isDistracted = !lastAllowedApps.contains(currentApp)
    let now = Date()

    if isDistracted {
        if breakEndTime == nil || now > breakEndTime! {
            if distractionStartTime == nil {
                distractionStartTime = now
                showAlert(level: .instant)
            } else {
                let elapsed = now.timeIntervalSince(distractionStartTime!)

                if elapsed > alert2Delay && alertLevel < .persistent {
                    alertLevel = .persistent
                    showAlert(level: .persistent)
                } else if elapsed > alert3Delay && alertLevel < .insistent {
                    alertLevel = .insistent
                    showAlert(level: .insistent)
                }
            }
        }
    } else {
        // Back on productive app
        distractionStartTime = nil
        alertLevel = .none
        alertPanel.orderOut(nil)
    }
}
```

#### Settings UI

New section in Settings → Focus & Alerts:

```swift
struct AlertSettingsView: View {
    @AppStorage("breakDuration") var breakDuration: Int = 5  // minutes
    @AppStorage("alert2Delay") var alert2Delay: Int = 30     // seconds
    @AppStorage("alert3Delay") var alert3Delay: Int = 120    // seconds

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading) {
                Text("Break Duration")
                    .font(.headline)
                Picker("", selection: $breakDuration) {
                    Text("2 min").tag(2)
                    Text("5 min").tag(5)
                    Text("10 min").tag(10)
                    Text("15 min").tag(15)
                    Text("30 min").tag(30)
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading) {
                Text("Second Alert After")
                    .font(.headline)
                Picker("", selection: $alert2Delay) {
                    Text("15s").tag(15)
                    Text("30s").tag(30)
                    Text("45s").tag(45)
                    Text("60s").tag(60)
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading) {
                Text("Third Alert After")
                    .font(.headline)
                Picker("", selection: $alert3Delay) {
                    Text("1m").tag(60)
                    Text("2m").tag(120)
                    Text("5m").tag(300)
                    Text("10m").tag(600)
                }
                .pickerStyle(.segmented)
            }
        }
        .padding()
    }
}
```

### Phase 3: Simple Goal System

#### Daily Focus Goal

**Settings UI** - Settings → General

```swift
@AppStorage("dailyGoalMinutes") var dailyGoal: Int = 240  // 4 hours default

VStack(alignment: .leading) {
    HStack {
        Text("Daily Focus Goal")
        Spacer()
        Text("\(dailyGoal / 60)h \(dailyGoal % 60)m")
            .font(.caption)
            .foregroundColor(.secondary)
    }
    Slider(value: Binding(
        get: { CGFloat(dailyGoal) },
        set: { dailyGoal = Int($0) }
    ), in: 60...480, step: 30)
        .tint(.purple)
}
```

#### Progress Ring (Widget)

Displays in collapsed widget state:

```swift
struct ProgressRing: View {
    let progress: Double  // 0.0-1.0
    let goal: Int
    let actual: Int

    var body: some View {
        ZStack {
            // Background circle
            Circle()
                .stroke(Color.gray.opacity(0.2), lineWidth: 4)

            // Progress circle
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    progress >= 1.0 ? Color.green : Color.purple,
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))

            // Center text
            VStack(spacing: 2) {
                Text(actual >= goal ? "Goal reached!" : "\(Int(progress * 100))%")
                    .font(.caption)
                    .bold()
                Text("\(actual / 60)h \(actual % 60)m / \(goal / 60)h")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}
```

#### Progress Bar (Dashboard)

Simple horizontal bar in dashboard header:

```swift
VStack(alignment: .leading, spacing: 8) {
    HStack {
        Text("Today's Goal")
        Spacer()
        if actualMinutes >= dailyGoal {
            Text("✓ Achieved!")
                .font(.caption)
                .foregroundColor(.green)
        } else {
            Text("\(actualMinutes / 60)h / \(dailyGoal / 60)h")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }

    GeometryReader { geo in
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.gray.opacity(0.2))

            RoundedRectangle(cornerRadius: 4)
                .fill(actualMinutes >= dailyGoal ? Color.green : Color.purple)
                .frame(width: geo.size.width * min(progress, 1.0))
        }
    }
    .frame(height: 6)
}
.padding(.bottom, 12)
```

#### Celebration Animation

Triggers once per day when goal achieved:

```swift
@State var showCelebration = false

func checkGoalAchieved() {
    let today = Calendar.current.startOfDay(for: Date())
    let lastCelebration = UserDefaults.standard.object(
        forKey: "lastGoalCelebration"
    ) as? Date

    let wasCelebratedToday = Calendar.current.isDate(
        lastCelebration ?? .distantPast,
        inSameDayAs: today
    )

    if actualMinutes >= dailyGoal && !wasCelebratedToday {
        showCelebration = true
        UserDefaults.standard.set(today, forKey: "lastGoalCelebration")
    }
}

// In view
.overlay(alignment: .center) {
    if showCelebration {
        ConfettiView()
            .transition(.scale)
            .onAppear {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    showCelebration = false
                }
            }
    }
}
```

## Key Decisions

### What We Built

✅ **Floating widget** - Always visible, draggable, persistent position
✅ **Expandable dashboard** - Click to see daily app breakdown
✅ **Escalating alerts** - Instant → +30s → +2m progressively more insistent
✅ **Simple goal system** - Daily focus hours with progress tracking
✅ **One theme** - Amethyst (purple, modern)

### What We Cut (and Why)

| Feature | Why Cut | Revisit When |
|---------|---------|--------------|
| **Browser profile detection** | Dia's profile indicator not accessible via AXUIElement | If Dia updates accessibility API |
| **Streak tracking** | Marginal value vs complexity | After 1 month of use if wanted |
| **Multiple charts** | App list with time bars sufficient | If data exploration feels limited |
| **Theme picker** | One good theme reduces decisions | If bored of Amethyst |
| **Per-app alert timing** | Same timing is simpler | If specific apps need different handling |
| **Data export** | No proven need | If actually want external analysis |
| **Keyboard shortcuts** | Mouse interaction sufficient | If friction discovered |

### Technical Decisions

**Dependency Injection over Singletons**
```swift
@main
struct FlowpokeApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var activityMonitor = ActivityMonitor()

    var body: some Scene {
        WindowGroup(id: "floating-widget") {
            FloatingWidgetView()
                .environmentObject(appState)
                .environmentObject(activityMonitor)
        }
        .windowLevel(.floating)
        .windowStyle(.plain)
    }
}
```

**Position Persistence via Relative Coordinates**
- Stores position as percentage of screen (0.0-1.0)
- Relocates to primary screen if saved screen becomes unavailable
- Works seamlessly across multi-monitor setups

**UserDefaults for Settings**
- No database migrations needed
- Simple @AppStorage binding for UI
- Sufficient for non-critical user preferences

**Accessibility API Limitations**
- Profile detection proved inaccessible (Dia's profile button not exposed)
- Decision: Track all browser time together, revisit if API improves
- Scripts created for future reference when Dia updates

## Files Modified/Created

| File | Action | Purpose |
|------|--------|---------|
| `Flowpoke/App/FlowpokeApp.swift` | Modify | Add floating window scene configuration |
| `Flowpoke/Infrastructure/FloatingPanel.swift` | Create | NSPanel subclass for floating widget |
| `Flowpoke/Infrastructure/AlertOverlayPanel.swift` | Create | NSPanel for escalating alerts |
| `Flowpoke/Views/FloatingWidgetView.swift` | Redesign | Collapsed widget with timer + progress ring |
| `Flowpoke/Views/DashboardView.swift` | Create | Expanded dashboard with app usage breakdown |
| `Flowpoke/Views/AppUsageRow.swift` | Create | Reusable row component for activity list |
| `Flowpoke/Views/AlertView.swift` | Create | Alert UI with dual-action buttons |
| `Flowpoke/Views/ProgressComponents.swift` | Create | Progress ring, bar, celebration animations |
| `Flowpoke/App/AppDelegate.swift` | Modify | Alert escalation logic + widget positioning |
| `Flowpoke/Services/DatabaseService.swift` | Modify | Add schema migrations structure |
| `Flowpoke/Themes/Theme.swift` | Simplify | Single Amethyst theme (remove 5 others) |

## Phase 0 Learning: Profile Detection Spike

**Goal**: Validate whether we could detect Dia browser profiles before committing to the feature.

**Result**: **Cut** - Profile indicator not reliably accessible.

### What We Learned

1. ✅ CAN enumerate available profiles from File > New Window menu
2. ✅ Each profile has emoji identifier (💜, ✨, 🌹)
3. ❌ CANNOT detect which profile owns a current window
4. ❌ Profile button not exposed via macOS Accessibility API
5. ❌ Window IDs are UUIDs with no profile correlation

### Why This Matters

This cut scope from "track time per profile" to "track all browser time together". Keeps the feature simple and avoids reverse-engineering Dia's internals.

### Scripts Created

- `scripts/dia-profile-detector.swift` - Profiles enumeration
- `scripts/dia-window-analyzer.swift` - Window accessibility analysis
- Can be re-run if Dia updates its accessibility support

## Success Criteria

### Phase 1: ✅ Complete
- [x] Widget floats on desktop, draggable
- [x] Click expands to show today's app usage list
- [x] Position persists between launches
- [x] Multi-monitor support (relocate if screen unavailable)
- [x] Looks good with Amethyst theme

### Phase 2: ✅ Complete
- [x] Alert appears instantly when opening distraction app
- [x] Escalating alerts at configurable intervals (instant → +30s → +2m)
- [x] "Back to Work" switches to last productive app window
- [x] "X min break" dismisses alert, pauses monitoring for duration
- [x] Configurable break duration (2, 5, 10, 15, 30 min)
- [x] Configurable alert delays (seconds and minutes)

### Phase 3: ✅ Complete
- [x] Can set daily focus goal in settings (1-8h slider, 30min steps)
- [x] Progress ring shows in widget (0-100% or "Goal reached!")
- [x] Progress bar shows in dashboard
- [x] Celebration triggers when goal achieved (once per day)
- [x] Goal state persists across app restarts

### MVP: In Progress
- [ ] Used daily for 1+ week
- [ ] Core workflow feels natural
- [ ] No critical bugs discovered
- [ ] Ready for iteration based on real usage

## Technical Learnings

### NSPanel Floating Windows
- Window level `.floating` keeps it above most apps
- Add `.fullScreenAuxiliary` to `collectionBehavior` to hide during fullscreen
- Use `nonactivatingPanel` so widget doesn't steal keyboard focus
- Set `backgroundColor = .clear` for transparent background

### Position Persistence
- Store as relative coordinates (0.0-1.0) not absolute pixels
- Store screen identifier separately
- Validate on startup; relocate if screen unavailable
- Handle case where all screens disconnected

### Alert Escalation
- Three-tier system works better than single alert
- First alert (instant) catches user immediately
- Second alert (+30s) for users who didn't react
- Third alert (+2m) gets their attention before returning
- Make timing fully configurable - users have different preferences

### Activity Tracking Accuracy
- 1-second polling gives good accuracy without excess CPU
- Store app switch events, not continuous state
- Calculate daily totals from event log on demand
- Don't trust "last 24 hours" - recalculate from midnight

### Theme Simplification
- One great theme beats six mediocre ones
- Amethyst (purple gradient) serves all use cases
- Can add picker later if bored
- Reduces decision fatigue for new users

## Rollout & Next Steps

### Current Status
- All phases complete (1, 2, 3)
- Core loop working: focus → distraction → alert → back to work
- Widget always visible for accountability

### Next Iteration Based on Use
After 1-2 weeks of daily use:

1. **Pain points** - Fix anything that feels friction-y
2. **Missing features** - Add only what's genuinely needed
3. **Polish** - Smooth animations, sound, haptics
4. **Analytics** - Dashboard improvements based on patterns noticed

### Future Possibilities (When Proven Needed)
- Streak tracking (only if user wants)
- Additional themes (only if bored)
- Detailed charts (only if deep analysis desired)
- Data export (only if actual use case)
- Keyboard shortcuts (only if felt friction)
- Mobile companion via Happy

## Appendix

### Related Context

- **Original PRD**: `./PRD.md`
- **Design Plan**: `./plans/flowpoke-redesign.md`
- **Project CLAUDE.md**: `./.claude/CLAUDE.md`

### References

- [NSPanel floating windows - Cindori](https://cindori.com/developer/floating-panel)
- [SwiftUI on macOS - Apple Developer](https://developer.apple.com/documentation/swiftui)
- [macOS Accessibility API - Apple Developer](https://developer.apple.com/documentation/applicationservices/axuielement_h)

---

**Version**: 1.0
**Date**: December 30, 2025
**Owner**: FlowPoke Team
**Status**: Complete, MVP phase ongoing
