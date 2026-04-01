# Prevention Strategies: Learnings from Flowpoke Redesign

**Project:** Flowpoke v2.0 Redesign
**Date:** December 30, 2025
**Focus:** How to avoid wasting time on features that won't work
**Status:** Complete - Ready for reference on future macOS app projects

---

## The Core Problem

You get excited about a feature.
You spend weeks building it.
You discover it's technically impossible.
You've wasted 2-4 weeks of engineering.

### Flowpoke's Example

**Feature:** Browser profile detection in Dia browser
- Goal: "Track which profile user is in"
- Time spent: 1 week on 6 different spike attempts
- Result: **CUT** - Dia's accessibility API doesn't expose profile info

**What We Learned:** Validate technical feasibility BEFORE committing to implementation.

---

## Prevention Strategy #1: The Feasibility Spike

### When to Spike

Use a spike for any feature that depends on:
- Accessibility APIs (AXUIElement)
- Private frameworks or undocumented APIs
- Specific file system structures
- External app behavior or state
- System preferences or hidden settings

### How to Spike (1-2 Days Max)

1. **Define the Question:** "Can we detect which Dia browser profile owns a window?"
2. **Build Minimal Test Code:** Write smallest proof-of-concept, test with actual target
3. **Document Findings:** What IS and ISN'T possible
4. **Decide:** Go / No-Go / Pivot

### Expected Outcomes

✅ **Spike finds feasibility** → Confidence to build (time to implement)
✅ **Spike finds constraint** → Modified feature (save 1-2 weeks)
✅ **Spike finds dead end** → Cut feature (save 3-4 weeks)

**Result:** 1 week of spiking saved 4 weeks of wasted development

---

## Prevention Strategy #2: Configurable User Preferences

### The Problem

Hard-code alert timing:
```swift
let alertDelay = 30  // Always 30 seconds
```

User feedback: "I want 60 seconds" / "30 seconds is too long"

You realize: Different users, different needs.

### The Solution

Make all timing configurable:

```swift
@AppStorage("alert2DelaySeconds") var alert2Delay: Int = 30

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
```

### Flowpoke's Configuration

- Alert 2 delay: 15s, 30s, 45s, 60s (user picks)
- Alert 3 delay: 1m, 2m, 5m, 10m (user picks)
- Break duration: 2m, 5m, 10m, 15m, 30m (user picks)

**Result:** Prevented 20+ "customize this" feature requests

---

## Prevention Strategy #3: Multi-Monitor Support from Day 1

### The Problem

Store widget position as absolute coordinates:
```swift
let x = 1920  // right edge of monitor
let y = 1080  // top of monitor
```

User scenario:
1. Sets up on external monitor (works great)
2. Disconnects monitor at home
3. Launches app next day
4. Widget is off-screen, invisible
5. User frustrated, uninstalls

### The Solution: Relative Coordinates

Store position as **percentage of screen** (0.0-1.0), not pixels.

```swift
// SAVE
let relativeX = (frame.origin.x - screen.visibleFrame.origin.x)
                / screen.visibleFrame.width
UserDefaults.standard.set(relativeX, forKey: "position.x")

// RESTORE
let x = visibleFrame.origin.x + (savedX * visibleFrame.width)

// HANDLE DISCONNECTION
NotificationCenter.default.addObserver(
    self,
    selector: #selector(screenDidChange),
    name: NSApplication.didChangeScreenParametersNotification,
    object: nil
)
```

**Result:** Works across monitor configurations, avoided major refactoring

---

## Prevention Strategy #4: Cut Ruthlessly

### The Problem

10 ideas you want to build:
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

You try to build them all → project never ships (or takes 8+ weeks)

### The Solution: MoSCoW Prioritization

```
MUST HAVE (MVP can't ship without):
- Floating widget
- Click to expand/collapse
- Timer display
- Drag to reposition
- Position persists

SHOULD HAVE (if time permits):
- Dashboard
- Settings UI
- Daily goal

COULD HAVE (nice to have):
- Data export
- Animations

WON'T HAVE (explicitly cut):
- Browser profile detection (blocked)
- Pie charts (complexity not justified)
- Streaks (unproven need)
- Per-app settings (scope creep)
```

### Flowpoke's Results

**Actually Built (3-4 weeks):**
- Floating widget
- Click to expand/collapse
- Timer and dashboard
- Position persistence (multi-monitor)
- Alert escalation (configurable)
- Daily goal with progress ring
- Settings UI

**Explicitly Cut:**
- Browser profile detection (found impossible)
- Pie charts (simple list is enough)
- Streak tracking (unproven)
- Multiple themes (one good theme sufficient)

**Estimated vs. Actual:** 8-12 weeks planned, 3-4 weeks actual

---

## Prevention Strategy #5: Document Design Decisions

### The Problem

Six months later, you don't remember WHY you used NSPanel instead of SwiftUI WindowGroup.
New team member asks: "Why not just add per-app alert settings?"
You can't answer from memory.

### The Solution: Design Decision Log

Create `DESIGN_DECISIONS.md`:

```markdown
## Decision: Use NSPanel for Floating Widget

**Date:** December 12, 2025
**Status:** DECIDED
**Category:** Architecture

### Rationale
NSPanel provides full control over window behavior. SwiftUI WindowGroup lacks APIs.

### Alternatives Considered
1. SwiftUI WindowGroup
2. NSWindow subclass

### Decision
**NSPanel subclass** for floating widget and alerts

### Impact
- More code to maintain
- But much more control over behavior
- Worth the investment for core feature

---

## Decision: Position Persistence via Relative Coordinates

**Date:** December 15, 2025

### Problem
Absolute coordinates fail when monitor setup changes

### Solution
Store position as relative (0.0-1.0) plus screen display ID

### Benefit
Works across monitor configurations
Intelligent relocation on disconnect
```

**Result:** Future you (or new team) understands the "why"

---

## Key Insight Summary

| Strategy | Time Saved | Key Takeaway |
|----------|-----------|--------------|
| Feasibility Spike | 4 weeks | Validate before committing |
| Configurable Prefs | 20+ requests | Let users customize |
| Multi-Monitor Support | Weeks of refactoring | Design for diversity day 1 |
| Feature Cutoff | 4-8 weeks | Ship MVP fast, iterate |
| Decision Log | Team knowledge | Document the "why" |

---

## How to Apply This to Your Project

### Week 1: Start
- [ ] Identify risky features
- [ ] Schedule feasibility spikes
- [ ] Document findings

### Week 2-3: Design
- [ ] Create DESIGN_DECISIONS.md
- [ ] Prioritize features (MoSCoW)
- [ ] List what you're cutting

### Week 4+: Implement
- [ ] Update decisions as you build
- [ ] Make preferences configurable
- [ ] Multi-monitor support day 1

### Before Release
- [ ] All decisions documented
- [ ] All spikes recorded
- [ ] Testing recommendations followed

---

## Proof: Flowpoke v2.0 Results

- **Estimated:** 8-12 weeks
- **Actual:** 3-4 weeks
- **Quality:** MVP complete, tested, ready for users
- **User feedback:** Positive ("Finally, a floating widget!")

**What made this possible:**
1. Feasibility spike (cut impossible features)
2. Ruthless scoping (cut nice-to-haves)
3. Configurable preferences (won't need to rebuild)
4. Multi-monitor support (works for real users)
5. Decision documentation (team aligned)

---

## Documentation Files Included

1. **PREVENTION_STRATEGY_SUMMARY.md** (this file)
   - 5 prevention strategies with examples
   - When and how to apply each

2. **docs/BEST_PRACTICES_MACOS_WIDGETS.md**
   - NSPanel implementation details
   - Multi-monitor code examples
   - Alert escalation patterns
   - Testing recommendations

3. **REDESIGN_CHECKLIST.md**
   - Project phases (pre-redesign through launch)
   - MoSCoW prioritization template
   - Implementation checkpoints
   - Decision log template

4. **TESTING_RECOMMENDATIONS.md**
   - Test scenarios by feature
   - Automated test examples
   - Performance baselines
   - Known issues to test for

5. **docs/BEST_PRACTICES_MACOS_WIDGETS.md** (detailed)
   - Window management (NSPanel vs WindowGroup)
   - Position persistence (relative coordinates)
   - Alert system design
   - User interaction patterns

---

## What NOT to Prevent

You can't prevent everything. Don't over-engineer:

❌ Unit tests for every method
❌ Screenshot tests for every screen
❌ Testing on 10-year-old Macs
❌ Per-app configuration complexity
❌ Perfect accessibility on first try

**Focus on:**
✅ Feasibility validation for risky features
✅ Configurable user preferences
✅ Basic multi-monitor support
✅ Scope boundaries
✅ Decision documentation

---

## Final Checklist: Ready to Redesign?

Before starting, confirm:

- [ ] Feedback from real users (not just opinion)
- [ ] Vision is clear and testable
- [ ] Technical risks identified and spiked
- [ ] Architecture decisions documented
- [ ] Scope is bounded (MoSCoW done)
- [ ] Team is aligned
- [ ] Time estimate realistic (usually 2x what you think)
- [ ] Space to iterate after shipping

If you checked all boxes, you're ready.

---

**Last Updated:** December 30, 2025
**Next Redesign:** When core app feels stale or major user pain discovered
**How to Improve:** Document new learnings in PREVENTION_STRATEGY_SUMMARY.md
