# Prevention Strategies: Learnings from Flowpoke Redesign

**Project:** Flowpoke v2.0 Redesign
**Date:** December 30, 2025
**Focus:** How to avoid wasting time on features that won't work
**Audience:** Developers building similar macOS apps

---

## The Core Problem

You get excited about a feature.
You spend weeks building it.
You discover it's technically impossible.
You've wasted 2-4 weeks of engineering.

**Flowpoke's Example:**
- Browser profile detection in Dia browser
- Sounded great: "Track which profile user is in"
- Spent: 1 week on 6 different spike attempts
- Result: **CUT** - Dia's accessibility API doesn't expose profile info

**What We Learned:**
Validate technical feasibility **BEFORE** committing to implementation.

---

## Prevention Strategy #1: The Feasibility Spike

### When to Spike (Before Building)

Use a spike for any feature that depends on:
- Macros Accessibility APIs (AXUIElement)
- Private frameworks or undocumented APIs
- Specific file system structures
- External app behavior or state
- System preferences or hidden settings

### How to Spike (1-2 Days Max)

1. **Define the Question**
   ```
   "Can we detect which Dia browser profile owns a window?"
   ```

2. **Build Minimal Test Code**
   - Write the smallest proof-of-concept possible
   - Test with actual target app (not mock)
   - Don't build a feature - just validate existence

3. **Document Findings**
   ```
   ✅ CAN: List available profiles from File > New Window
   ✅ CAN: Read profile names and emojis
   ❌ CANNOT: Detect which profile owns a window
   ❌ CANNOT: Read profile indicator from window attributes

   DECISION: Cut feature, use workaround
   ```

4. **Decide: Go / No-Go / Pivot**
   - **GO:** Feature is feasible, schedule implementation
   - **NO-GO:** Feature blocked, implement workaround
   - **PIVOT:** Modify feature to work within constraints

### Expected Outcomes

✅ **Spike Successful, Build the Feature**
- Confidence level: High
- Time saved: 2-4 weeks of potential wasted development
- Example: "We can definitely detect focus via Accessibility APIs"

✅ **Spike Finds Constraint, Modified Feature**
- Confidence level: Medium
- Time saved: 1-2 weeks of wasted development
- Example: "We can't detect profile, but users can manually tag windows"

✅ **Spike Finds Dead End, Cut Feature**
- Confidence level: High
- Time saved: 3-4 weeks of wasted development
- Example: "Profile detection impossible, remove from roadmap"

### Spike Checklist

- [ ] 1-2 day time box (HARD STOP)
- [ ] Test with actual target app
- [ ] Go/no-go documented
- [ ] Decision made before implementation
- [ ] Team aligned on workaround
- [ ] Design doc updated

---

## Prevention Strategy #2: Configurable User Preferences

### The Problem

You hard-code alert timing:
```swift
let alertDelay = 30  // Always 30 seconds
```

User says: "I want 60 seconds, I need more time before being nagged"
Another user says: "30 seconds is too long, nag me at 15"
You realize: Different users, different needs.

**Flowpoke's Solution:**
Make all timing configurable:
- Alert 2 delay: 15s, 30s, 45s, 60s (user picks)
- Alert 3 delay: 1m, 2m, 5m, 10m (user picks)
- Break duration: 2m, 5m, 10m, 15m, 30m (user picks)

### Implementation Pattern

```swift
// Store in UserDefaults
@AppStorage("alert2DelaySeconds") var alert2Delay: Int = 30

// Settings UI
struct AlertSettings: View {
    @AppStorage("alert2DelaySeconds") var alert2Delay: Int = 30

    var body: some View {
        Picker("Alert 2 Delay", selection: $alert2Delay) {
            Text("15 seconds").tag(15)
            Text("30 seconds").tag(30)
            Text("45 seconds").tag(45)
            Text("60 seconds").tag(60)
        }
    }
}

// Use in code
func scheduleAlert2() {
    let delay = TimeInterval(alert2DelaySeconds)
    Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { _ in
        self.showAlert(level: .second)
    }
}
```

### What to Make Configurable

✅ **DO Make Configurable:**
- Timing thresholds (alert delays, break duration)
- Visual preferences (opacity, scale, colors)
- Feature toggles (celebrate on goal? show stats?)
- Goal amounts (daily hours, default break length)

❌ **DON'T Make Configurable (Too Much):**
- Layout/positioning (built-in positions)
- Algorithm behavior (should be simple)
- Per-app settings (complexity explodes)
- Theme colors (pick one good theme)

### Benefit to Your App

- Users feel heard (can customize)
- Reduces feature requests
- Works for diverse user bases
- Doesn't add much complexity

---

## Prevention Strategy #3: Multi-Monitor Support from Day 1

### The Problem

You save widget position as absolute coordinates:
```swift
let x = 1920  // right edge of my 4K monitor
let y = 1080  // top of my monitor
```

User:
1. Sets up on external monitor (works great)
2. Disconnects monitor at home
3. Launches app next day
4. Widget is off-screen, invisible
5. User frustrated, uninstalls

### The Solution: Relative Coordinates

Store position as **percentage of screen** (0.0-1.0), not pixels.

```swift
// SAVE
func savePosition() {
    guard let screen = self.screen ?? NSScreen.main else { return }

    // Convert absolute → relative
    let relativeX = (frame.origin.x - screen.visibleFrame.origin.x)
                    / screen.visibleFrame.width
    let relativeY = (frame.origin.y - screen.visibleFrame.origin.y)
                    / screen.visibleFrame.height

    UserDefaults.standard.set(relativeX, forKey: "position.x")
    UserDefaults.standard.set(relativeY, forKey: "position.y")
    UserDefaults.standard.set(screen.displayID, forKey: "screenID")
}

// RESTORE
func restorePosition() {
    let savedX = UserDefaults.standard.double(forKey: "position.x")
    let savedY = UserDefaults.standard.double(forKey: "position.y")
    let savedScreenID = UserDefaults.standard.integer(forKey: "screenID")

    // Find screen (original, or main as fallback)
    var targetScreen = NSScreen.main ?? NSScreen.screens.first!
    if let screen = NSScreen.screens.first(where: { $0.displayID == savedScreenID }) {
        targetScreen = screen
    }

    let visibleFrame = targetScreen.visibleFrame

    // Convert relative → absolute
    let x = visibleFrame.origin.x + (savedX * visibleFrame.width)
    let y = visibleFrame.origin.y + (savedY * visibleFrame.height)

    // Validate it's on-screen
    let proposedFrame = NSRect(x: x, y: y, width: frame.width, height: frame.height)
    if targetScreen.visibleFrame.intersects(proposedFrame) {
        setFrameOrigin(NSPoint(x: x, y: y))
    } else {
        // Fallback to default position
        let defaultX = visibleFrame.maxX - frame.width - 20
        let defaultY = visibleFrame.maxY - frame.height - 20
        setFrameOrigin(NSPoint(x: defaultX, y: defaultY))
    }
}

// HANDLE SCREEN CHANGES
func screenDidChange() {
    guard let screen = screen ?? NSScreen.main else { return }

    if !screen.visibleFrame.intersects(frame) {
        // Widget off-screen, relocate to this screen
        let x = screen.visibleFrame.maxX - frame.width - 20
        let y = screen.visibleFrame.maxY - frame.height - 20
        setFrameOrigin(NSPoint(x: x, y: y))
        savePosition()
    }
}
```

### Implementation Checklist

- [ ] Store relative coordinates (0.0-1.0)
- [ ] Save screen display ID
- [ ] Validate restored position is on-screen
- [ ] Fall back to primary monitor if screen unavailable
- [ ] Listen to `didChangeScreenParametersNotification`
- [ ] Test: Disconnect external monitor while running
- [ ] Test: Disconnect, restart app, reconnect

---

## Prevention Strategy #4: Feature Cutoff and Iteration

### The Problem

You think of 10 features you want to build:
- Floating widget
- Dashboard with charts
- Browser profile tracking
- Streak tracking
- Data export
- Multiple themes
- Per-app settings
- Keyboard shortcuts
- Custom alerts
- Mobile app

You try to build them all → project never ships.

### The Solution: MoSCoW Prioritization

```
MUST HAVE (MVP can't ship without):
- Floating widget visible on desktop
- Click to expand/collapse
- Timer display (today's total)
- Drag to reposition
- Position persists between launches

SHOULD HAVE (if time permits):
- Dashboard showing app breakdown
- Settings UI for alert timing
- Daily goal with progress ring

COULD HAVE (nice to have):
- Data export
- Animations
- Multiple themes

WON'T HAVE (explicitly cut):
- Browser profile detection (blocked)
- Pie charts (complexity not justified)
- Streaks (unproven need)
- Per-app settings (scope creep)
```

### Implementation Strategy

1. **Ship MUST HAVE items only** (2-4 weeks)
2. **Use app for real, for 1-2 weeks**
3. **Collect feedback on friction points**
4. **Decide which SHOULD HAVE to add**
5. **Repeat monthly**

### Flowpoke's Actual Features (v2.0)

✅ **Actually Built:**
- Floating widget
- Click to expand/collapse
- Timer display
- Position persistence (multi-monitor support)
- Dashboard with app list
- Alert escalation (configurable)
- Daily goal with progress ring
- Settings for alert timing and goal
- Celebration (once per day)

❌ **Cut Before Building:**
- Browser profile detection (found to be impossible)
- Pie charts (simple list with bars is enough)
- Streak tracking (unproven need)
- Multiple themes (Amethyst is good)
- Per-app alert settings (same for all apps)
- Data export (no proven use case)

**Result:** Ship in 3-4 weeks instead of 8-12 weeks.

---

## Prevention Strategy #5: Clear Design Decisions

### The Problem

Six months later, you don't remember WHY you used NSPanel instead of SwiftUI WindowGroup.
Or WHY you chose relative coordinates.
Or WHY you cut browser profile detection.

New team member asks: "Why not just add per-app alert settings?"
You can't answer from memory.

### The Solution: Design Decision Log

Keep a file in your project:

**File:** `DESIGN_DECISIONS.md`

```markdown
# Flowpoke Design Decisions

## Decision: Use NSPanel for Floating Widget

**Date:** December 12, 2025
**Status:** DECIDED
**Category:** Architecture

### Rationale
NSPanel provides full control over window behavior: level, collection behaviors,
activation policies, and position persistence. SwiftUI WindowGroup lacks these APIs.

### Alternatives Considered
1. SwiftUI WindowGroup + window modifiers
   - Pros: Native SwiftUI, less code
   - Cons: Limited control, can't guarantee window level

2. NSWindow subclass
   - Pros: Even more control
   - Cons: More complex than NSPanel

### Decision
**NSPanel subclass** for floating widget and alerts.

### Implementation
- FloatingPanel class in Infrastructure/
- AlertOverlayPanel class in Infrastructure/
- Both manage their own positioning and persistence

### Trade-offs
- More code to write and maintain
- But much more control over behavior
- Worth the investment for core feature

---

## Decision: Position Persistence via Relative Coordinates

**Date:** December 15, 2025
**Status:** DECIDED
**Category:** User Experience / Technical

### Problem
Absolute coordinates fail when monitor setup changes:
- User positions widget on external monitor
- Disconnects external monitor
- Launches app, widget is off-screen

### Solution
Store position as relative to screen (0.0-1.0) plus screen display ID.

When restoring:
1. Try to find saved screen by ID
2. If found, apply relative coordinates
3. If not found, fall back to primary monitor
4. Always validate widget is on-screen

### Implementation
- savePosition() converts absolute → relative
- restorePosition() converts relative → absolute
- screenDidChange() handles monitor disconnect/connect
- Fallback to top-right with padding if all else fails

### Benefit
Works across monitor configurations:
- External monitor (restored to same position)
- Monitor disconnect (relocates intelligently)
- Laptop only → external monitor (remembers relative position)

---

## Decision: Cut Browser Profile Detection

**Date:** December 20, 2025
**Status:** DECIDED (cut feature)
**Category:** Scope / Technical Risk

### Initial Request
Track which Dia browser profile user is in.
Flowpoke would show: "Twitter (Profile: Work)" vs "Twitter (Profile: Personal)"

### Feasibility Spike
Spent 1 week investigating via Accessibility API:
- ✅ CAN: List available profiles from File > New Window menu
- ✅ CAN: See profile names and emoji identifiers
- ❌ CANNOT: Detect which profile owns a specific window
- ❌ CANNOT: Find profile indicator in window accessibility tree

### Decision
**CUT** this feature.

### Workaround Implemented
Track all Dia time as "Browser" (no profile separation).

### Future Alternative
- Add manual window tagging feature (user can assign window to profile)
- Consider for v2 if users really want it

### Impact
- Saves ~2 weeks of engineering effort
- Reduces accuracy of time tracking for Dia
- Still shows total browser time (good enough for MVP)

---
```

### What Goes in Design Decisions

- Major architectural choices (NSPanel vs WindowGroup)
- Scope boundaries (what NOT to build)
- Features cut and why
- Technical tradeoffs made
- Performance/usability decisions
- When decisions are revisited/changed

### Benefit

- Future you (6 months later) understands the decisions
- New team members can onboard faster
- When someone says "Why not add X?", you have an answer
- Documents thinking process, not just code

---

## The Prevention Framework at a Glance

| Strategy | When to Use | Benefit | Example |
|----------|------------|---------|---------|
| Feasibility Spike | Before committing to risky feature | Save 2-4 weeks | Profile detection spike |
| Configurable Prefs | When users have different needs | Reduce feature requests | Alert timing settings |
| Multi-Monitor Support | For any floating window | Works for more users | Relative position coordinates |
| Feature Cutoff | At start of project | Ship faster | Cut pie charts, profile detection |
| Decision Log | Throughout project | Understand decisions later | DESIGN_DECISIONS.md file |

---

## How to Apply This to Your Project

### Week 1: Project Start

- [ ] Identify risky features (accessibility APIs, private frameworks, etc.)
- [ ] Schedule 1-day spikes for each risk
- [ ] Document feasibility findings
- [ ] Update roadmap based on spike results

### Week 2-3: Design Phase

- [ ] Create DESIGN_DECISIONS.md file
- [ ] Prioritize features using MoSCoW
- [ ] Explicitly list what you're cutting
- [ ] Document architecture decisions

### Week 4+: Implementation

- [ ] Add to DESIGN_DECISIONS.md as you make choices
- [ ] Review "known gotchas" section before each feature
- [ ] Build configurable settings, not hard-coded values
- [ ] Implement multi-monitor support on day 1
- [ ] Test on actual hardware/monitor setups

### Before Release

- [ ] DESIGN_DECISIONS.md is complete
- [ ] All spikes documented
- [ ] Testing recommendations followed
- [ ] No surprises when shipping

---

## Key Insights from Flowpoke

1. **One week of spiking saved 4 weeks of wasted development** (profile detection)

2. **Making alert timing configurable prevented 20+ feature requests** (users all have different tolerances)

3. **Relative position coordinates on day 1 avoided major refactoring** (multi-monitor support)

4. **Cutting features early shipped MVP in 3 weeks** (vs. estimated 8 weeks)

5. **Decision log answered "why?" questions months later** (NSPanel choice was documented)

---

## What NOT to Prevent

**You can't prevent everything.** Don't over-engineer:

❌ Unit tests for every method
❌ Screenshot tests for every screen
❌ Testing on 10-year-old Macs
❌ Performance for 100,000 activities
❌ Accessibility for unsupported screen readers

**Focus on:**
✅ Feasibility validation for risky features
✅ Configurable user preferences
✅ Basic multi-monitor support
✅ Scope boundaries
✅ Decision documentation

---

## Summary

The goal is not to prevent ALL problems, but to prevent **wasting weeks** on features that:
1. Are technically impossible (profile detection)
2. Are one-size-fits-all when users need variety (alert timing)
3. Fail in common scenarios (multi-monitor setups)
4. Are nice-to-have but unnecessary for MVP (charts, export, streaks)

By validating risky features early, making preferences configurable, supporting multi-monitor from day 1, cutting scope ruthlessly, and documenting decisions, you ship faster and with better quality.

**Flowpoke v2.0 Proof:**
- Estimated: 8-12 weeks
- Actual: 3-4 weeks
- Quality: MVP complete, tested, ready for users
- User feedback: Positive ("Finally, a floating widget!")

---

**Last Updated:** December 30, 2025
**Next Steps:** Apply this framework to your next macOS app redesign
**Feedback:** Document new learnings as you build
