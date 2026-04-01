# App Redesign Checklist: From Flowpoke Learnings

**Based on:** Flowpoke's December 2025 redesign (menu bar app → floating widget)
**Applies to:** Similar macOS desktop companion apps
**How to use:** Copy and adapt for your project

---

## Pre-Redesign Phase (Week -1)

### Gather Feedback
- [ ] Users frustrated with current UX or missing features?
- [ ] Specific complaints vs. feature requests recorded?
- [ ] Data on feature usage (what do users actually use?)
- [ ] Competitive analysis done (what do similar apps do better?)

### Define New Vision
- [ ] Core value proposition clear (in 1 sentence)?
- [ ] User workflow mapped (step-by-step of ideal use)?
- [ ] Design sketches or wireframes created?
- [ ] Success metrics defined (how will you know it's better?)?

### Identify Technical Risks
- [ ] List all new features/technologies to be used
- [ ] For each, mark risk level: LOW / MEDIUM / HIGH / CRITICAL
- [ ] For CRITICAL features, schedule spike (max 1-2 days)
- [ ] Document feasibility findings before planning

**Example Risk Assessment:**

| Feature | Tech | Risk | Spike Needed? | Status |
|---------|------|------|---------------|--------|
| Floating widget | NSPanel | LOW | No | ✅ Known |
| Alerts | NSPanel overlays | LOW | No | ✅ Known |
| Profile detection | Accessibility API | CRITICAL | YES | ❌ Spike only |
| Calendar sync | EventKit | MEDIUM | Yes | ✅ Works |

---

## Spike Phase (1-2 days per critical feature)

### For Each HIGH/CRITICAL Risk Feature

#### Step 1: Define the Test

```markdown
Feature: [Name]
Goal: Determine if [specific capability] is technically possible

What we need to know:
- Can we access [data/API/resource]?
- Can we detect [state/change]?
- Can we modify [behavior]?

Success criteria:
- Have working code that does [minimum viable thing]
- Know exactly what IS and ISN'T possible

Failure criteria:
- API doesn't expose what we need
- Required info is private/inaccessible
- Performance is unacceptable
```

#### Step 2: Build Minimal Test Code

- Write smallest possible proof-of-concept
- Test with actual target (not mock/simulation)
- Don't build a feature - just validate existence

**Example: Profile Detection Spike**

```swift
// Goal: Can we detect which Dia profile owns this window?

import AppKit

let dia = NSRunningApplication.runningApplications(withBundleIdentifier: "company.thebrowser.dia")
guard let app = dia.first else { print("Dia not running"); return }

// Try to get accessibility element
if !AXIsProcessTrusted() {
    print("Accessibility not enabled")
    return
}

let pid = app.processIdentifier
guard let element = AXUIElementCreateApplication(pid) as AXUIElement? else {
    print("Couldn't get Dia app element")
    return
}

// Try to inspect window attributes
let windows: CFArray?
AXUIElementCopyAttributeValue(element, kAXWindowsAttribute as CFString, &windows)

if let windows = windows as NSArray? {
    for window in windows {
        if let window = window as? AXUIElement {
            // Check window attributes for profile info
            var attrs: CFArray?
            AXUIElementCopyAttributeNames(window, &attrs)
            if let attrs = attrs as NSArray? {
                print("Window attributes: \(attrs)")
            }
        }
    }
}

// Result: Profile not accessible via AXUIElement
// Decision: Cut feature, use workaround
```

#### Step 3: Document Findings

```markdown
## Feature: Profile Detection (Spike Report)

### What Works
- ✅ Can list available profiles from File > New Window menu
- ✅ Profile names and emojis visible in UI
- ✅ Window title accessible via accessibility API

### What Doesn't Work
- ❌ No attribute on window identifies profile
- ❌ Profile indicator button not exposed
- ❌ Process environment doesn't reveal profile

### Conclusion
**BLOCKED** - Cannot detect window-to-profile mapping

### Workaround
- Option A: Track all Dia time as "Browser" (chosen)
- Option B: Manual window tagging feature (future)
- Option C: Ask Dia for direct API access (unlikely)

### Reference Code
- `/scripts/dia-profile-*.swift` - All exploration scripts preserved
```

#### Step 4: Go/No-Go Decision

- **GO:** Feature is feasible, schedule proper implementation
- **NO-GO:** Feature is blocked, implement workaround
- **PIVOT:** Modify feature to work within constraints

**Write decision in design doc**, link to spike findings.

### Spike Checklist

- [ ] Time box set to 1-2 days MAXIMUM
- [ ] Test with actual target app/system
- [ ] Go/no-go decision documented
- [ ] If GO: confidence level (high/medium/low)?
- [ ] If NO-GO: workaround identified?
- [ ] Spike code preserved for reference
- [ ] Team aligned on decision
- [ ] Design doc updated before implementation starts

---

## Design Phase (1-2 weeks)

### Architecture Decisions

For each major system, explicitly decide and document:

```markdown
## Decision: NSPanel vs SwiftUI WindowGroup for Floating Widget

### Evaluated Options
1. SwiftUI WindowGroup with .windowLevel(.floating)
2. NSPanel subclass
3. NSWindow subclass

### Comparison

| Aspect | WindowGroup | NSPanel | NSWindow |
|--------|-------------|---------|----------|
| Window level control | Limited | Full | Full |
| Collection behaviors | Hard | Easy | Easy |
| Position persistence | Fragile | Robust | Robust |
| Key/main window handling | Auto (bad) | Manual (good) | Manual (good) |
| SwiftUI integration | Native | Via hosting | Via hosting |
| Complexity | Low | Medium | Medium |

### Decision: NSPanel subclass
Rationale: Full control over behavior, proven in Cohesion/Quill

### Code Reference
- FloatingPanel.swift - Implementation
- AlertOverlayPanel.swift - Alert variant
```

### Feature Prioritization

Use MoSCoW method:

```
MUST HAVE (MVP cannot ship without):
- [ ] Floating widget visible on desktop
- [ ] Click to expand/collapse
- [ ] Basic timer display
- [ ] Drag to reposition

SHOULD HAVE (if time permits):
- [ ] Dashboard with app breakdown
- [ ] Settings UI
- [ ] Multiple themes

COULD HAVE (nice to have):
- [ ] Data export
- [ ] Keyboard shortcuts
- [ ] Animations

WON'T HAVE (explicitly cut):
- [ ] Browser profile detection (blocked)
- [ ] Pie charts (complexity not justified)
- [ ] Mobile app (future)
```

### Scope Control

**Set hard limits:**

```markdown
## Scope Constraints

Maximum:
- 4 screens of UI (collapsed widget, dashboard, 2 setting panels)
- 2 notification types (alert, celebration)
- 3 database tables (activity, session, settings)
- 1 theme (Amethyst)

What we're NOT doing:
- Per-app configuration
- Streaks/gamification
- Cloud sync
- Keyboard shortcuts
- Data export

If feature not on core list, it's a "Future" item.
```

### Design Decisions Checklist

- [ ] Architecture documented (what uses NSPanel vs SwiftUI)
- [ ] Data model sketched (tables, relationships)
- [ ] UI mocked (all screens sketched)
- [ ] Feature list prioritized (MoSCoW)
- [ ] Explicitly list what NOT building
- [ ] Scope constraints defined
- [ ] Dependencies identified
- [ ] Estimated LOC (lines of code)

---

## Implementation Phase (4-8 weeks)

### Pre-Implementation Setup

- [ ] Create feature branches for isolated work
- [ ] Set up CI/CD if possible
- [ ] Define code review criteria
- [ ] Schedule daily sync (15 min)

### Per-Feature Implementation

For each feature, use this pattern:

1. **Scaffolding** (30 min)
   - Create file structure
   - Add function stubs
   - Write comments describing intent

2. **Core Logic** (2-4 hours)
   - Implement main functionality
   - Don't worry about UI yet
   - Add debug logging

3. **UI Integration** (2-4 hours)
   - Wire up to UI
   - Handle data binding
   - Add animations

4. **Testing** (1-2 hours)
   - Unit tests for logic
   - Manual testing of UI
   - Edge cases

5. **Polish** (30 min - 1 hour)
   - Code cleanup
   - Remove debug logging
   - Document gotchas

### Implementation Checkpoint Every 2 Weeks

- [ ] Run through MVP checklist - can you ship now?
- [ ] Known bugs documented
- [ ] Testing coverage assessed
- [ ] Code review completed
- [ ] Performance issues identified
- [ ] Decide: Ship or iterate?

### Common Gotchas (from Flowpoke)

✅ **Accessibility APIs are slow** - batch queries, add caching
❌ **Position persistence without multi-monitor support** - users complain
❌ **Alert timing not configurable** - different users, different needs
❌ **No celebration frequency control** - gets annoying after 2x
❌ **Hardcoded theme** - even one "wrong" color gets feedback

### Implementation Checklist

- [ ] Every file has docstring explaining purpose
- [ ] All public functions documented
- [ ] Error cases handled (not just happy path)
- [ ] Logging in place for debugging
- [ ] No hardcoded strings (use localization or config)
- [ ] No hardcoded colors (use theme system)
- [ ] Performance profiled (especially loops)
- [ ] Memory leaks checked
- [ ] Tested on both retina + non-retina displays

---

## Testing Phase (2-3 weeks)

### Manual Testing By Feature

Create a test plan for each feature:

```markdown
## Feature: Alert Escalation

### Test Cases

1. **First Alert Immediate**
   - Open distraction app
   - Expected: Alert appears within 1 second
   - Criteria: ✓ Alert visible, ✓ Has app name, ✓ Shows time
   - Status: PASS / FAIL

2. **Escalation to Level 2**
   - Note the time alert appeared
   - Don't touch anything
   - Expected: Alert visually updates after 30s (configurable)
   - Criteria: ✓ Alert scaled up, ✓ Color changed, ✓ Still showing
   - Status: PASS / FAIL

3. **Back to Work Action**
   - Click "Back to Work" button
   - Expected: Alert dismisses, switches to last productive app
   - Criteria: ✓ Alert gone, ✓ Productive app now active
   - Status: PASS / FAIL

4. **Break Duration Works**
   - Click "5m break" button
   - Open distraction app immediately
   - Expected: No alert for 5 minutes, then resumes
   - Criteria: ✓ No alert until 5m passed, ✓ Returns after
   - Status: PASS / FAIL
```

### Performance Testing

```markdown
## Performance Targets

- Widget update: < 16ms (60fps)
- App switch detection: < 200ms
- Alert appears: < 500ms
- Database query: < 100ms
- Memory (idle): < 50MB
- Memory (running): < 100MB
- CPU (idle): < 2%
- CPU (active): < 15%

If any metric exceeded, investigate and document in KNOWN_ISSUES.md
```

### Edge Cases to Test

- [ ] App crashes while monitoring - recovery graceful?
- [ ] 1000+ activities in database - queries still fast?
- [ ] Monitor disconnected mid-session - widget relocates?
- [ ] macOS update while running - still works?
- [ ] User has 3+ monitors - all handled?
- [ ] Focus session while fullscreen game - widget hidden?
- [ ] Wake from sleep - any timing issues?
- [ ] Accessibility disabled in System Preferences - what happens?
- [ ] Very high window count - still responsive?

### Platform Testing

- [ ] macOS 13 (Ventura) - basic functionality
- [ ] macOS 14 (Sonoma) - full feature set
- [ ] Intel Mac - test performance
- [ ] Apple Silicon Mac - test performance
- [ ] External monitor connected
- [ ] Laptop only (no external monitor)
- [ ] Multiple monitors (3+)

### User Testing (if possible)

- [ ] 2-3 power users test for 1 week
- [ ] Collect feedback (friction points, missing features)
- [ ] Iterate based on findings
- [ ] Formal handoff document

### Testing Checklist

- [ ] All features have test cases
- [ ] Performance targets measured
- [ ] Edge cases tested
- [ ] Multiple configurations tested
- [ ] Known issues documented
- [ ] User testing feedback collected
- [ ] Fixes prioritized by impact
- [ ] Regression testing done

---

## Launch Preparation (1 week)

### Pre-Launch Checklist

- [ ] Code reviewed and approved
- [ ] All tests passing
- [ ] Known issues documented
- [ ] Performance acceptable
- [ ] Crash logs analyzed
- [ ] User manual written
- [ ] Support plan in place

### Release Notes Template

```markdown
# Flowpoke v2.0 - Redesigned

## New Features
- Floating widget (always visible, click to expand)
- Dashboard showing today's app usage by time
- Escalating distraction alerts (configurable)
- Daily focus goal with progress ring
- Celebration when goal achieved

## Bug Fixes
- [List major fixes]

## Known Issues
- [List known issues and workarounds]

## Technical Details
- Minimum: macOS 13 (Ventura)
- Recommended: macOS 14 (Sonoma)
- External monitor support: Yes
- Multiple profiles: Not supported (Dia limitation)

## What We Cut (and Why)
- Browser profile detection (not accessible via Accessibility API)
- Streak tracking (can add if requested)
- Data export (no proven need)
- Multiple themes (Amethyst works well for now)
```

### Post-Launch Monitoring

- [ ] Crash reports reviewed daily first week
- [ ] User feedback collected
- [ ] Performance metrics tracked
- [ ] Known issues being worked
- [ ] Hotfix plan if critical issue found

---

## Post-Launch Phase (Ongoing)

### Iteration Framework

Use this for deciding what to build next:

1. **Collect Usage Data (2 weeks)**
   - What features do users actually use?
   - What causes crashes?
   - Where do users get stuck?

2. **Analyze Feedback (1 week)**
   - Themes in feedback?
   - Wishlist vs bug reports?
   - Effort to implement each?

3. **Prioritize (1 week)**
   - Impact on user satisfaction?
   - Effort to implement?
   - Fits current vision?

4. **Implement (2-4 weeks)**
   - Only highest priority items
   - Don't add just because one person asked

### When NOT to Add Features

❌ **Just requested once** - Wait for pattern
❌ **Nice to have** - Build if you're bored
❌ **Breaks core value prop** - Always say no
❌ **Requires major refactor** - Defer to v2
❌ **Low impact for effort** - Put on maybe-list

### When TO Add Features

✅ **Multiple users asking** - Build it
✅ **Solves real friction** - Prioritize it
✅ **Quick win (< 1 day)** - Ship it
✅ **Proven necessary** - Build it
✅ **Core to vision** - Always build first

---

## Decision Log Template

Keep this in your project to document major decisions:

```markdown
# Flowpoke Design Decisions

## Decision: Cut Browser Profile Detection

**Date:** December 20, 2025
**Status:** DECIDED
**Severity:** Medium (affects Dia tracking)

### Rationale
Dia's profile indicator not accessible via macOS Accessibility API.
After 1-week spike with 6 different approaches, confirmed impossible.

### Alternative Implemented
Track all Dia time as "Browser" (no profile separation).
Add manual window tagging feature in future v2 if needed.

### Impact
- Removes ~2 weeks of engineering effort
- Users won't see per-profile time breakdown
- Can still see total browser time

### Trade-Off
Simplicity vs. Detail. We chose simplicity first.

---

## Decision: NSPanel for Floating Widget

**Date:** December 12, 2025
**Status:** DECIDED
**Severity:** High (core architecture)

### Rationale
NSPanel provides full control over window behavior, positioning, and collection behaviors.
SwiftUI WindowGroup lacks needed APIs.

### Alternatives Considered
1. NSWindow (more complex)
2. SwiftUI WindowGroup (limited control)
3. Create separate app + IPC (overkill)

### Decision: NSPanel subclass
- FloatingPanel for widget
- AlertOverlayPanel for alerts
- Both inherit from NSPanel with custom behavior

### Impact
- More code but more control
- Proves pattern for future apps
```

---

## Flowpoke-Specific Learnings Applied

### 1. Validate First, Build Later

```
INSTEAD OF: "Browser profile detection would be cool!"
            → Spend 2 weeks building

DO THIS:    "Browser profile detection would be cool."
            → 1-day spike to check feasibility
            → "Not possible" or "Let's build it"
```

### 2. Make Timing Configurable

```
INSTEAD OF: Alerts at fixed intervals (30s, 2m)

DO THIS:    Alerts configurable per user
            - Alert 2 delay: 15s, 30s, 45s, 60s (user picks)
            - Alert 3 delay: 1m, 2m, 5m, 10m (user picks)
            - Break duration: 2m, 5m, 10m, 15m, 30m (user picks)
```

### 3. Multi-Monitor Support from Day 1

```
INSTEAD OF: Save widget position as absolute coordinates (x: 1920, y: 1080)

DO THIS:    Save as relative coordinates (relativeX: 0.9, relativeY: 0.95)
            Also save screen ID for reference
            When restoring: find screen by ID, apply relative coords
            If screen unavailable: fall back to primary monitor
```

### 4. Limit Celebrations

```
INSTEAD OF: Show celebration every time goal is achieved

DO THIS:    Show celebration only once per day
            Track via @AppStorage("celebrationDate")
            Check: Date(celebrationDate) == todayDate?
```

### 5. Cut Hard, Iterate Later

```
INSTEAD OF: Build browser profiles + streaks + data export + themes v1

DO THIS:    Build core (widget + alerts + goal)
            Use it for 2 weeks
            Then decide what's actually missing
            Add only proven-necessary features in v2
```

---

## Final Checklist: Ready to Redesign?

Before starting, confirm:

- [ ] Feedback from real users (not just your opinion)
- [ ] Vision is clear and testable (not vague)
- [ ] Technical risks identified and spiked
- [ ] Architecture decisions documented
- [ ] Scope is bounded (not "build everything")
- [ ] Team aligned (if working with others)
- [ ] Time estimate realistic (usually 2x what you think)
- [ ] You have space to iterate (can't just launch and abandon)

If you checked all boxes, you're ready to redesign.

If not, clarify ambiguities first - they become expensive problems during implementation.

---

**Last Updated:** December 30, 2025
**Next Redesign:** When core app feels stale or major user pain discovered
**Feedback:** Store learnings here for next project
