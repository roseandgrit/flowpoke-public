# macOS Floating Widget Development: Best Practices

**Based on:** Flowpoke Redesign Learnings (December 2025)
**Scope:** Building floating widgets, alerts, and desktop companions on macOS
**Status:** Complete - Ready for reference on future projects

---

## Table of Contents

1. [Feasibility Validation](#feasibility-validation)
2. [Window Management](#window-management)
3. [Multi-Monitor Support](#multi-monitor-support)
4. [Alert Systems](#alert-systems)
5. [User Interactions](#user-interactions)
6. [State Persistence](#state-persistence)
7. [Testing Strategy](#testing-strategy)

---

## Feasibility Validation

### The Critical First Step: Spike Before Commitment

**Key Lesson:** Never commit to a feature that depends on macOS APIs without validating technical feasibility first.

#### What Happened in Flowpoke

**Feature Requested:** Detect browser profiles in Dia (a multi-profile browser)
- Users have multiple profiles (personal, work, etc.)
- Want to track which profile they're using for context-switching metrics

**Initial Approach:** Profile detection via macOS Accessibility API (AXUIElement)

**Reality Check Conducted:**
- Spent 1 week building 6 different detection scripts (`dia-profile-*.swift`)
- Explored Dia's accessibility hierarchy thoroughly
- Found: Profile names ARE readable from File > New Window menu
- Found: Profile emoji indicators ARE visible
- **Critical Finding:** No way to detect which profile owns a given window

**Result:** Feature cut before major development
- Avoided 2-4 weeks of wasted engineering
- Decided: Track all Dia time as "Browser" instead

### Best Practice: The Feasibility Spike Framework

```
BEFORE committing to any feature that requires:
  - Accessibility APIs (AXUIElement)
  - Private APIs
  - File system inspection
  - Process introspection
  - System preferences access

DO THIS:
  1. Write a minimal spike (1-2 days max)
  2. Test with actual target app/system
  3. Document exactly what IS and ISN'T possible
  4. Make go/no-go decision
  5. If go: add spike code as reference
  6. If no-go: document in design decision log + find workaround

DELIVERABLE: A document like this:

  Feature: Detect Dia Browser Profile
  Target: Dia browser window (bundle: company.thebrowser.dia)

  What Works:
  - ✅ List available profiles via File > New Window menu
  - ✅ Profile names readable (emoji + label)
  - ✅ Window title accessible
  - ✅ Accessibility tree navigation

  What Doesn't Work:
  - ❌ Profile indicator button not exposed in accessibility API
  - ❌ No attribute on window linking to profile
  - ❌ Process introspection doesn't reveal profile state

  Decision: Cut feature, track as "Browser"
  Alternative: Manual window tagging (future)

  Reference Code: scripts/dia-profile-*.swift
```

### APIs to Validate First (High Risk)

| API | Risk | Validation Method |
|-----|------|-------------------|
| Accessibility (AXUIElement) | HIGH | Write test script to inspect target app |
| Private frameworks | CRITICAL | Don't use - find alternative |
| Process introspection | MEDIUM | Test with target process |
| File system inspection | LOW | Just check if paths exist |
| System settings access | MEDIUM | Test in sandbox vs non-sandbox |
| Entitlements | MEDIUM | Build without, note failures |

### Spike Checklist

- [ ] 1-2 day time box (HARD STOP)
- [ ] Test with actual target (not simulation)
- [ ] Document findings in go/no-go format
- [ ] Code reference preserved (even if cut)
- [ ] Decision log updated
- [ ] Team alignment on workaround

---

## Window Management

### NSPanel vs SwiftUI WindowGroup

**Key Lesson:** NSPanel provides far better control for floating windows than SwiftUI WindowGroup.

#### Problem with WindowGroup

```swift
// DON'T DO THIS for floating widgets:
@main
struct FlowpokeApp: App {
    var body: some Scene {
        WindowGroup(id: "floating-widget") {
            FloatingWidgetView()
        }
        .windowLevel(.floating)  // ❌ Doesn't work as expected
        .windowStyle(.plain)
    }
}
```

**Why It Fails:**
- WindowGroup respects normal window lifecycle
- Window level can be overridden by system
- Can't prevent key/main window behavior
- Collection behaviors hard to apply
- Position persistence is fragile

#### Solution: NSPanel Subclass

```swift
// ✅ DO THIS:
class FloatingPanel: NSPanel {
    init(contentView: NSView) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 240, height: 80),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )

        // Critical settings for floating behavior
        level = .floating                    // Always above normal windows
        isOpaque = false                     // For transparency
        backgroundColor = .clear
        hasShadow = true                     // Visual depth
        isMovableByWindowBackground = true   // Click-to-drag anywhere
        isExcludedFromWindowsMenu = true     // Don't clutter Window menu

        // Collection behaviors
        collectionBehavior = [
            .canJoinAllSpaces,      // Show on all spaces
            .fullScreenAuxiliary,   // Hide during fullscreen
            .stationary             // Don't move with spaces
        ]

        // Window interaction
        contentView = contentView
        restorePosition()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }  // Critical: never main
}
```

### Window Level Hierarchy

```
┌─────────────────────────────────┐
│ .screenSaver                    │ Screensaver level
│ .dock                           │ Dock level (very high)
│ .mainMenu                       │ Menu bar level
│ .statusBar                      │ Status bar + alerts
│ ├─ AlertOverlayPanel (.statusBar) ← Alerts go here
├─────────────────────────────────┤
│ .floating                       │ Float above normal windows
│ ├─ FloatingPanel (.floating)   ← Widget goes here
├─────────────────────────────────┤
│ .normal                         │ Regular windows
└─────────────────────────────────┘
```

**For your floating widget:** Use `.floating`
**For your alerts:** Use `.statusBar` (appears above floating widgets)

### Key NSPanel Settings

```swift
// Appearance
isOpaque = false                    // Allow transparency
backgroundColor = .clear            // Transparent background
hasShadow = true                    // Drop shadow for depth

// Interaction
isMovableByWindowBackground = true  // Drag the whole view
canBecomeKey = true                 // Respond to keyboard
canBecomeMain = false               // Never become main window

// Collection behaviors (essential)
collectionBehavior = [
    .canJoinAllSpaces,      // Show on all spaces/desktops
    .fullScreenAuxiliary,   // Hide when app goes fullscreen
    .stationary             // Stay put during space switches
]

// Cleanup
isExcludedFromWindowsMenu = true    // Don't show in Window menu
```

### Panel Content with SwiftUI

```swift
let hostingView = NSHostingView(rootView: AnyView(content))
hostingView.wantsLayer = true
hostingView.layer?.cornerRadius = 12
hostingView.layer?.masksToBounds = true

panel.contentView = hostingView
```

---

## Multi-Monitor Support

### The Problem: Absolute Coordinates Don't Work

**Scenario:** User has 2 monitors, sets widget position on right monitor. Next launch, external monitor is disconnected. Result: Widget appears off-screen.

**Root Cause:** Storing absolute coordinates like `x: 1920, y: 1080` assumes fixed monitor setup.

### Solution: Relative Coordinates

Store position as **percentage of screen** (0.0-1.0), not absolute pixels.

```swift
// SAVE: Convert to relative coordinates
func savePosition() {
    guard let screen = self.screen ?? NSScreen.main else { return }

    // Convert from absolute to relative
    let relativeX = (frame.origin.x - screen.visibleFrame.origin.x)
                    / screen.visibleFrame.width
    let relativeY = (frame.origin.y - screen.visibleFrame.origin.y)
                    / screen.visibleFrame.height

    UserDefaults.standard.set(relativeX, forKey: "position.x")
    UserDefaults.standard.set(relativeY, forKey: "position.y")
    UserDefaults.standard.set(screen.displayID, forKey: "screenID")
}

// RESTORE: Convert from relative to absolute
func restorePosition() {
    let savedX = UserDefaults.standard.double(forKey: "position.x")
    let savedY = UserDefaults.standard.double(forKey: "position.y")
    let savedScreenID = UserDefaults.standard.integer(forKey: "screenID")

    // Find the screen (original, or fallback to main)
    var targetScreen = NSScreen.main ?? NSScreen.screens.first!
    if savedScreenID != 0,
       let screen = NSScreen.screens.first(where: { $0.displayID == savedScreenID }) {
        targetScreen = screen
    }

    let visibleFrame = targetScreen.visibleFrame

    // Convert relative to absolute
    if savedX != 0 || savedY != 0 {
        let x = visibleFrame.origin.x + (savedX * visibleFrame.width)
        let y = visibleFrame.origin.y + (savedY * visibleFrame.height)

        // Validate it's actually on-screen
        let proposedFrame = NSRect(x: x, y: y, width: frame.width, height: frame.height)
        if targetScreen.visibleFrame.intersects(proposedFrame) {
            setFrameOrigin(NSPoint(x: x, y: y))
            return
        }
    }

    // Fallback: top-right with padding
    let x = visibleFrame.maxX - frame.width - 20
    let y = visibleFrame.maxY - frame.height - 20
    setFrameOrigin(NSPoint(x: x, y: y))
}
```

### Screen Identification

Store the **display ID** (unique per monitor), not resolution:

```swift
private extension NSScreen {
    var displayID: Int {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return deviceDescription[key] as? Int ?? 0
    }
}

// Store screen ID when saving position
UserDefaults.standard.set(screen.displayID, forKey: "screenID")

// When restoring, look up screen by ID
if let screen = NSScreen.screens.first(where: { $0.displayID == savedScreenID }) {
    // Position this panel there
}
```

### Handling Monitor Disconnection

Listen for screen changes and validate position:

```swift
NotificationCenter.default.addObserver(
    self,
    selector: #selector(screenDidChange),
    name: NSApplication.didChangeScreenParametersNotification,
    object: nil
)

@objc private func screenDidChange() {
    guard let screen = screen ?? NSScreen.main else { return }
    let visibleFrame = screen.visibleFrame

    // If widget is now off-screen, relocate
    if !visibleFrame.intersects(frame) {
        let x = visibleFrame.maxX - frame.width - 20
        let y = visibleFrame.maxY - frame.height - 20
        setFrameOrigin(NSPoint(x: x, y: y))
        savePosition()
    }
}
```

### Position Persistence Checklist

- [ ] Store relative coordinates (0.0-1.0), not absolute pixels
- [ ] Save display ID with position
- [ ] Validate restored position is on-screen
- [ ] Fall back to primary monitor if screen not found
- [ ] Listen to `didChangeScreenParametersNotification`
- [ ] Relocate widget if saved position becomes invalid
- [ ] Test: Disconnect external monitor, check widget placement

---

## Alert Systems

### Escalation Timing: Make It Configurable

**Key Lesson:** Users have different tolerances for alerts. What works for one person is too aggressive or too lenient for another.

#### The Escalation Model

```
User opens distraction app
    ↓
Immediate Alert (no delay)    ← "Hey, you switched to Twitter"
    ↓
[+30 seconds] ← Alert 2       ← "Still on Twitter? Come on."
    ↓
[+2 minutes] ← Alert 3        ← "Really? Back to work!"
    ↓
[+∞] Keep showing until user acts
```

#### Make Each Timing Configurable

```swift
@AppStorage("alert2DelaySeconds") var alert2Delay: Int = 30
@AppStorage("alert3DelayMinutes") var alert3Delay: Int = 2
@AppStorage("breakDurationMinutes") var breakDuration: Int = 5

// Settings UI
struct AlertSettingsView: View {
    @AppStorage("alert2DelaySeconds") var alert2Delay: Int = 30

    var body: some View {
        VStack(spacing: 16) {
            Text("Second Alert After:")
                .font(.headline)

            Picker("", selection: $alert2Delay) {
                ForEach([15, 30, 45, 60], id: \.self) { value in
                    Text("\(value)s").tag(value)
                }
            }
            .pickerStyle(.segmented)
        }
        .padding()
    }
}
```

#### Escalation Visualization in UI

```swift
enum AlertLevel: Int {
    case first = 1   // Instant
    case second = 2  // After configured delay
    case third = 3   // After longer delay

    // Visual escalation
    var opacity: Double {
        switch self {
        case .first: return 0.95   // Subtle
        case .second: return 0.98  // More visible
        case .third: return 1.0    // Insistent
        }
    }

    var scale: CGFloat {
        switch self {
        case .first: return 1.0    // Normal size
        case .second: return 1.02  // Slightly larger
        case .third: return 1.05   // Definitely larger
        }
    }

    var warningColor: Color {
        switch self {
        case .first: return .orange.opacity(0.8)  // Orange
        case .second: return .orange               // Brighter
        case .third: return .red                   // Red
        }
    }
}
```

### Alert Lifecycle

```swift
class AlertController {
    private var distractionStartTime: Date?
    private var currentLevel: AlertLevel = .first
    private var alertTimers: [Timer] = []

    func didSwitchToDistractionApp(_ appName: String) {
        distractionStartTime = Date()
        showAlert(appName: appName, level: .first)
        scheduleAlert2()
    }

    private func scheduleAlert2() {
        let delay = TimeInterval(alert2DelaySeconds)

        let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self,
                  let startTime = self.distractionStartTime,
                  Date().timeIntervalSince(startTime) >= delay else { return }

            self.updateAlert(appName: self.currentAppName, level: .second)
            self.scheduleAlert3()
        }
        alertTimers.append(timer)
    }

    private func scheduleAlert3() {
        let delay = TimeInterval(alert3DelayMinutes * 60)

        let timer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            guard let self = self else { return }
            self.updateAlert(appName: self.currentAppName, level: .third)
        }
        alertTimers.append(timer)
    }

    func didReturnToProductiveApp() {
        // Reset all timers
        alertTimers.forEach { $0.invalidate() }
        alertTimers.removeAll()

        distractionStartTime = nil
        currentLevel = .first
        dismissAlert()
    }
}
```

### User Actions on Alerts

**Keep it simple: 2 buttons only**

```
┌──────────────────────────────────────────────┐
│  ⚠️ Twitter - 2m on this app                 │
│  [Back to Work]    [5m break]               │
└──────────────────────────────────────────────┘
```

- **"Back to Work"** - Dismisses alert, switches to last productive app
- **"X min break"** - Dismisses alert, pauses distraction detection for X minutes

#### Don't implement:
- "Snooze for 1 minute"
- "Add to allowed apps"
- "Ignore for this session"
- Multiple configuration options

(Can add these later if users actually need them.)

### Alert Positioning

Position alerts at **top center** of the **active screen**:

```swift
func positionAtTopCenter(ofScreenWith window: NSWindow?) {
    let screen = window?.screen ?? NSScreen.main ?? NSScreen.screens.first!
    let visibleFrame = screen.visibleFrame

    let x = visibleFrame.midX - frame.width / 2
    let y = visibleFrame.maxY - frame.height - 20  // 20pt padding from top

    setFrameOrigin(NSPoint(x: x, y: y))
}
```

### Alert Escalation Checklist

- [ ] Define alert levels (first, second, third)
- [ ] Make timing configurable (minutes/seconds)
- [ ] Add settings UI for each timing
- [ ] Visual escalation (opacity, scale, color)
- [ ] Store timers to cancel on return to work
- [ ] Test: Alert shows immediately
- [ ] Test: Alert 2 shows after configured delay
- [ ] Test: Alert 3 shows after longer delay
- [ ] Test: "Back to Work" cancels future alerts
- [ ] Test: "Take break" pauses for configured duration

---

## User Interactions

### Click-to-Expand Pattern

For a widget that shows minimal info when collapsed, expands on click:

```swift
struct FloatingWidgetView: View {
    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            if isExpanded {
                DashboardView()  // Expanded
                    .transition(.opacity.combined(with: .scale(scale: 0.95)))
            } else {
                collapsedContent  // Collapsed
                    .transition(.opacity.combined(with: .scale(scale: 1.05)))
            }
        }
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
        }
    }
}
```

### Animation Best Practices

```swift
// Spring animation for natural feel
withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
    isExpanded.toggle()
}

// Fade + Scale for state changes
.transition(.opacity.combined(with: .scale(scale: 0.95)))

// Avoid complex animations in floating widgets
// (can be distracting while you're trying to work)
```

### Preventing Window Activation

When a floating widget is clicked, **don't** let it steal focus:

```swift
class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }      // Can accept input
    override var canBecomeMain: Bool { false }    // But never becomes main window

    styleMask = [.nonactivatingPanel, ...]  // Non-activating is critical
}
```

---

## State Persistence

### What to Persist

✅ **DO PERSIST:**
- Widget position (as relative coordinates)
- User settings (alert timing, goal duration, break length)
- Last used session state
- Celebration shown today (to prevent multiple)

❌ **DON'T PERSIST:**
- Activity logs (store in database)
- Transient UI state
- Real-time status (like "currently on Twitter")

### UserDefaults vs Database

```swift
// UserDefaults - for settings
@AppStorage("dailyGoalMinutes") var dailyGoal: Int = 240
@AppStorage("alert2DelaySeconds") var alert2Delay: Int = 30

// Database - for activity data
struct Activity: Codable {
    let appName: String
    let startTime: Date
    let endTime: Date
    let windowTitle: String
}

// Store activities in SQLite, not UserDefaults
```

### Preventing Double Celebrations

```swift
struct FloatingWidgetView: View {
    @AppStorage("celebrationDate") var lastCelebrationDate: String = ""

    private func checkForCelebration() {
        let today = DateFormatter.dateFormat(Date())

        if goalAchieved && lastCelebrationDate != today {
            showCelebration = true
            lastCelebrationDate = today
        }
    }
}
```

---

## Testing Strategy

### Manual Testing Checklist

**Widget Behavior:**
- [ ] Widget appears in top-right by default
- [ ] Click expands to dashboard
- [ ] Click again collapses
- [ ] Drag widget, confirm position saves
- [ ] Restart app, widget reappears at saved position
- [ ] Looks good on both built-in and external monitor

**Multi-Monitor Testing:**
- [ ] Place widget on external monitor
- [ ] Disconnect external monitor
- [ ] Launch app - widget should appear on primary monitor
- [ ] Place on primary, disconnect (if laptop)
- [ ] Connect external - widget stays on primary

**Alerts:**
- [ ] Open distraction app - alert appears immediately
- [ ] Close alert - wait for second alert
- [ ] Wait longer - third alert appears with visual escalation
- [ ] Click "Back to Work" - switches to last productive app
- [ ] Click "5m break" - alert dismisses, distraction app is allowed for 5 min
- [ ] After 5m, alerts resume

**Settings:**
- [ ] Change alert 2 delay to 15s, verify timing changes
- [ ] Change alert 3 delay to 1m, verify timing changes
- [ ] Change break duration to 10m, verify alert shows "10m break"
- [ ] Change daily goal to 2h, verify progress bar updates

**Edge Cases:**
- [ ] Open 2 distraction apps in sequence - alert should reset
- [ ] User code while alert is showing - confirm it doesn't interrupt
- [ ] Fullscreen app (game, presentation) - widget should hide
- [ ] Return from fullscreen - widget should reappear
- [ ] Put mac to sleep - widget should hide
- [ ] Wake mac - widget reappears at saved position

---

## Quick Reference

### NSPanel Creation

```swift
class FloatingPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 240, height: 80),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: false
        )

        level = .floating
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isExcludedFromWindowsMenu = true
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
```

### Position Persistence

```swift
// Save relative coordinates
let relativeX = (frame.origin.x - screen.visibleFrame.origin.x) / screen.visibleFrame.width
UserDefaults.standard.set(relativeX, forKey: "position.x")

// Restore from relative
let x = visibleFrame.origin.x + (savedX * visibleFrame.width)
```

### Alert Escalation

```swift
enum AlertLevel: Int { case first, second, third }

var opacity: Double {
    switch self { case .first: 0.95; case .second: 0.98; case .third: 1.0 }
}
```

---

**Last Updated:** December 30, 2025
**Next Review:** When building another floating widget app
