# Flowpoke Redesign: Floating Widget + Dashboard

**Date:** 2025-12-30
**Status:** Planning (Simplified after review)
**Priority:** High
**Type:** Enhancement / Redesign

---

## Overview

Transform Flowpoke from a menu bar popover app into a floating widget with expandable dashboard, custom alerts, and profile tracking. Simplified scope based on review feedback.

## Core Value Proposition

1. **Floating widget** showing current focus timer
2. **Alert when distracted** (instant, 2 actions only)
3. **See time spent per app/profile today** (context-switching visibility)
4. **Simple daily goal** with progress bar

---

## Simplified Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                                                             │
│   ┌──────────┐     click      ┌─────────────────────────┐  │
│   │ Collapsed│ ──────────────▶│    Expanded Dashboard   │  │
│   │  Widget  │                │                         │  │
│   │ ⏱ 2:34  │◀──────────────│  - App usage list       │  │
│   │ Xcode   │     collapse   │  - Time bars per app    │  │
│   └──────────┘                │  - Profile breakdown    │  │
│                               │  - Daily goal progress  │  │
│                               └─────────────────────────┘  │
│                                                             │
│   ┌─────────────────────────────────────────────────────┐  │
│   │              Alert: "Twitter - 2 min"                │  │
│   │         [Back to Work]    [5 min break]             │  │
│   └─────────────────────────────────────────────────────┘  │
│                                                             │
│   Menu Bar: [icon] 2:34                                    │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## Implementation Phases

### Phase 0: Dia Profile Detection Spike ✅ COMPLETE
**Goal:** Validate that we CAN detect Dia browser profiles before committing to the feature

**Result: PROFILE DETECTION CUT** - Not reliably accessible via macOS Accessibility API

**What We Tried:**
- [x] Explored Dia's accessibility hierarchy (bundle: `company.thebrowser.dia`)
- [x] Found profile names in File > New Window menu (e.g. Work, Personal profiles)
- [x] Searched for profile indicator button in window chrome
- [x] Checked AXImage descriptions, AXButton children, all element attributes

**Key Findings:**
1. ✅ CAN list available profiles from File > New Window menu
2. ✅ Each profile has a unique emoji identifier
3. ❌ CANNOT detect which profile owns a specific window
4. ❌ Profile indicator button is not exposed via accessibility API
5. ❌ Window identifiers are UUIDs with no profile correlation

**Decision:** Cut automatic profile detection. Track all Dia time together as "Browser".
**Future Option:** Add manual window tagging feature if users want profile separation.

**Scripts Created:** `scripts/dia-*.swift` (can be rerun if Dia updates accessibility)

---

### Phase 1: Floating Widget + Dashboard ✅ COMPLETE
**Goal:** Core UI working - widget expands to show today's data

**Tasks:**
- [x] Create `FloatingPanel` NSPanel subclass
  - Always on top (`.floating` level)
  - Hides during fullscreen apps
  - Draggable, position persists via UserDefaults
  - Relocates to primary monitor if saved position is off-screen
- [x] Redesign `FloatingWidgetView.swift` for collapsed state
  - Timer display (today's total)
  - Current app name with status indicator
  - Click to expand to dashboard
- [x] Create `DashboardView.swift` for expanded state
  - Scrollable list: "Today's Apps" sorted by time
  - Simple Rectangle time bars (no Swift Charts)
  - Daily goal progress bar at top
  - Color-coded bars by app category
- [x] Simplify menu bar to icon + timer only
  - Menu bar shows ● + time (e.g., "● 2:34")
  - SimpleMenuBarView for minimal popover
- [x] One theme: "Amethyst" (purple, modern)

**Key Files:**
```
Flowpoke/
├── Views/
│   ├── FloatingWidgetView.swift  (redesign)
│   ├── DashboardView.swift       (new)
│   └── AppUsageRow.swift         (new)
├── Infrastructure/
│   └── FloatingPanel.swift       (new)
└── Themes/
    └── Theme.swift               (simplify to one theme)
```

**Widget Position Persistence:**
```swift
struct WidgetPosition: Codable {
    let screenID: String      // Display identifier
    let relativeX: CGFloat    // 0.0-1.0 relative to screen
    let relativeY: CGFloat    // 0.0-1.0 relative to screen
}

// Store in UserDefaults via @AppStorage
@AppStorage("widgetPosition") var savedPosition: Data?
```

---

### Phase 2: Alerts ✅ COMPLETE
**Goal:** Escalating distraction alerts

**Note:** Profile detection was cut in Phase 0 - Dia's profile indicator is not accessible.

**Escalation Timeline (defaults, configurable in Settings):**
1. **Instant** - First alert when switching to distraction app
2. **+30 seconds** - Second alert if still distracted (configurable: 15-60s)
3. **+2 minutes** - Third alert, more persistent (configurable: 1-10m)

**Tasks:**
- [x] Create `AlertOverlayPanel.swift`
  - NSPanel at `.statusBar` level
  - Positioned top-center of screen with active window
  - Visual escalation (subtle → more insistent) via AlertLevel enum
- [x] Alert UI: simple HStack
  - App name + time on app
  - Two buttons: "Back to Work" | "X min break"
  - "Back to Work" switches to last productive app
- [x] Add alert settings (global, not per-app)
  - Break duration: 2, 5, 10, 15, 30 min (default 5)
  - Alert 2 delay: 15, 30, 45, 60s (default 30)
  - Alert 3 delay: 1, 2, 5, 10 min (default 2)
  - All stored in UserDefaults
- [x] Implement escalation logic in AppDelegate
  - Track distraction start time + alert level
  - Trigger alerts at configured intervals
  - Reset when returning to productive app
  - Break timer pauses alerts during break

**Alert Panel:**
```swift
class AlertOverlayPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 70),
            styleMask: [.nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        level = .statusBar
        isOpaque = false
        backgroundColor = .clear
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func positionAtTopCenter(ofScreenWith window: NSWindow?) {
        let screen = window?.screen ?? NSScreen.main ?? NSScreen.screens.first!
        let x = screen.visibleFrame.midX - frame.width / 2
        let y = screen.visibleFrame.maxY - frame.height - 20
        setFrameOrigin(NSPoint(x: x, y: y))
    }
}
```

---

### Phase 3: Simple Goal System ✅ COMPLETE
**Goal:** Daily focus goal with progress tracking

**Tasks:**
- [x] Add goal settings in Settings → General
  - Slider: daily focus goal (1-8 hours, 30min steps)
  - Stored in UserDefaults via @AppStorage
- [x] Show progress ring in collapsed widget
  - Circular progress around timer
  - Green when achieved, purple when in progress
  - "goal reached!" text when complete
- [x] Progress bar in dashboard (already implemented)
- [x] Celebration when goal achieved
  - Particle confetti animation
  - Only triggers once per day (stored in UserDefaults by date)

**Goal Storage (no database tables):**
```swift
@AppStorage("dailyGoalMinutes") var dailyGoal: Int = 240  // 4 hours default

// Calculate progress from existing activity table
func todayFocusMinutes() -> Int {
    // Query activity table for today's productive app time
    // OR query completed focus sessions
}
```

---

### Phase 4: Polish & Use (ongoing)
**Goal:** Use the app, fix what's broken, add only what's proven needed

**Tasks:**
- [ ] Use Flowpoke daily for 2 weeks
- [ ] Note friction points and missing features
- [ ] Fix bugs as discovered
- [ ] Only add features that are genuinely missing

**Explicitly NOT building (for now):**
- Streak tracking
- Pie/bar/line charts
- Data export
- Keyboard shortcuts
- Per-app alert timing config
- "Add to Allowed" scope options

---

### Phase 5: Mascot v2 - The Orb System (Planned)
**Goal:** Transform Poke from a static image into an expressive, personalized companion

> **Design Origin:** The visual direction came from a brainstorm session with ChatGPT
> (`plans/character-spec-v2.txt`) exploring the concept: mystical cute creature,
> celestial vibes, aura bubble, "cosmic minimal but keep it warm/cute." After ChatGPT kept
> generating the same image, the prompts were taken to Nano Banana which produced the 3
> prototype images in `plans/`:
>
> - **poke-1.png** - Crystal Orb vs Soft Light Core comparison (two warm/cool options)
> - **poke-2.png** - Single celestial orb design (peaceful, ethereal)
> - **poke-3.png** - Multi-state character system showing 5 flow states
>
> These prototypes define **what Poke looks like**. The implementation plan below
> (originally P4 in CLAUDE.md) defines **how it works in the app** — states, accessories,
> unlocks, and theme-matched orbs. They complement each other as one cohesive effort.

**New Design Direction:**
- Base creature: Big round eyes, rosy cheeks, simple cloud-like form (mofusand energy)
- Orb/aura represents flow state (color + integrity changes)
- **Differentiator:** Customizable accessories make it "my Poke"

**State System (orb changes based on flow):**
| State | Orb | Poke Expression |
|-------|-----|-----------------|
| Resting | Warm neutral glow | Calm, content |
| Light Focus | Purple glow + sparkles | Happy, alert |
| Deep Flow | Blue glow, lots of sparkles | Eyes closed, peaceful |
| Disturbed | Orange, starting to crack | Worried |
| Broken Flow | Red, cracked | Distressed, hands up |

**Accessory Categories:**
| Category | Options |
|----------|---------|
| Glasses | Round, cat-eye, heart-shaped, star-shaped, reading glasses, none |
| Held item | Tiny pen, star wand, mini clipboard, nothing |
| Head thing | Bow, ribbon, tiny hat, flower crown, none |
| Shape | Round, fuzzy, cloud-like, more blob (future) |
| Orb style | Per theme (crystal, iridescent, frosted, neon, etc.) |

**Theme-Matched Orbs:**
| Theme | Orb Style |
|-------|-----------|
| Amethyst | Purple crystal orb |
| Rainbow | Iridescent soap bubble |
| Midnight | Dark glass with neon edge |
| Glass | Frosted/translucent |
| Sparkle | Glitter snowglobe vibe |

**Unlock System (future):**
- Start with basic accessories
- Earn new items through focus streaks
- Special seasonal items

**Interaction Ideas:**
- Tapping the glass = reminder animation or "get back to focus" nudge
- Poke looking out at you from inside orb
- Bounce + sparkle for celebrations

**Design References:**
- Celestial/stars/galaxies aesthetic
- Y2K meets 70s (iridescent + warm retro)
- Mofusand style (simple, round, expressive)
- Hearts, sparkles, doodles

---

### Phase 6: Smart Chat (Planned)
**Goal:** Transform the basic chat into a context-aware assistant that can take actions

> **Current state:** Chat UI exists with `ChatMessage` model and `OpenRouterService`,
> but it's single-turn only (no conversation history), has no memory, and the backend
> was never fully wired to app features.

**6a: Multi-Provider Backend**

Replace the single-provider setup with a pluggable architecture:

| Provider | Auth | Cost | Distribution |
|----------|------|------|-------------|
| **Claude CLI** (default) | OAuth via `claude login` (Max subscription) | $0 | Personal use only - cannot distribute |
| **Anthropic API** | API key from console.anthropic.com | Pay-per-token | Distributable |
| **OpenRouter** (existing) | API key | Pay-per-token + markup | Distributable |

Architecture: Swift `ChatProvider` protocol → swap in Settings. The Claude CLI provider
follows the same pattern as a streaming CLI wrapper:
Swift app → Node.js backend on localhost → `claude --print --output-format stream-json` subprocess.

**⚠️ Distribution note:** The Claude CLI provider uses Max subscription OAuth and is for
personal use on your own machine only. If FlowPoke is ever distributed, the default would
switch to Anthropic API or OpenRouter. No fork needed — just a settings toggle.

**6b: Conversation Memory**

- Sliding window of recent messages (send last N turns as context)
- Persistent chat history in SQLite (browse past conversations)
- System prompt with root knowledge base (name, preferences, work context)
- Session-aware: knows what focus mode you're in, what you've been working on

**6c: Tool Use (Chat Actions)**

Let Poke actually do things when you ask:

| Capability | Data Source | Example Prompts |
|------------|------------|-----------------|
| **Todoist tasks** | TodoistService (already in app) | "what did I finish this week?", "add a todo to call the dentist", "update my todo" |
| **Calendar** | CalendarService/EventKit (already in app) | "what's on my calendar Thursday?", "when's my next meeting?" |
| **Activity data** | DatabaseService (already in app) | "how long was I on Discord today?", "what distracted me most?" |
| **Focus sessions** | AppState (already in app) | "start a deep work session", "how many focus sessions today?" |

All of these data sources already exist in the app — the chat just needs tool-use
wiring to access them conversationally instead of only through the UI.

**6d: Knowledge Base**

Root context that every chat message gets:
- Who the user is (name, work, preferences)
- Current day/time/timezone
- Today's activity summary (built from existing `ProductivityContext`)
- Active focus session status
- Recent task completions

---

## Design Decisions (Confirmed)

### Widget Behavior
- **Window level:** `.floating`, hides during fullscreen apps
- **Position:** Draggable, persists between launches
- **Multi-monitor:** Relocates to primary if saved screen unavailable

### Alert System
- **Escalation:** Instant → +30s → +2m (progressively more insistent)
- **Actions:** 2 buttons only - "Back to Work" / "X min break"
- **Break duration:** Configurable (2, 5, 10, 15, 30 min) - default 5 min
- **"Back to Work":** Switches to last productive app window
- **Reset:** Returns to step 1 when back on productive app

### Dashboard
- **Content:** App usage list with time bars (no charts)
- **Goal progress:** Simple progress bar
- **Note:** Profile breakdown was cut (Dia accessibility limitation)

### Goals
- **Storage:** UserDefaults (`@AppStorage`)
- **Type:** Daily focus hours only
- **No streaks:** Just today's progress

### Theme
- **One theme:** Amethyst (purple, modern)
- **No theme picker:** Can add later if needed

---

## Technical Notes

### Dependency Injection (Kieran's feedback)
Instead of singletons everywhere, use environment objects:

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

### Database Migrations
Add proper versioning:

```swift
private let migrations: [(version: Int, sql: String)] = [
    (1, "CREATE TABLE IF NOT EXISTS activity (...)"),
    (2, "ALTER TABLE activity ADD COLUMN browser_profile TEXT"),
]

func applyMigrations() {
    let currentVersion = UserDefaults.standard.integer(forKey: "dbVersion")
    for migration in migrations where migration.version > currentVersion {
        try? db.execute(migration.sql)
        UserDefaults.standard.set(migration.version, forKey: "dbVersion")
    }
}
```

---

## Files to Modify/Create

| File | Action | Purpose |
|------|--------|---------|
| `FlowpokeApp.swift` | Modify | Add floating window scene |
| `FloatingWidgetView.swift` | Redesign | Collapsed widget state |
| `DashboardView.swift` | Create | Expanded dashboard |
| `AppUsageRow.swift` | Create | Row in app usage list |
| `FloatingPanel.swift` | Create | NSPanel subclass |
| `AlertOverlayPanel.swift` | Create | Alert NSPanel |
| `Theme.swift` | Simplify | One Amethyst theme |
| `AppDelegate.swift` | Modify | Simplify menu bar |
| `DatabaseService.swift` | Modify | Add migrations |
| `ProfileDetector.swift` | Maybe | If Phase 0 validates |

---

## Success Criteria

### Phase 1 Done When: ✅ COMPLETE
- [x] Widget floats on desktop, draggable
- [x] Click expands to show today's app usage list
- [x] Position persists between launches
- [x] Looks good with Amethyst theme

### Phase 2 Done When: ✅ COMPLETE
- [x] Alert appears instantly when opening distraction app
- [x] Escalating alerts at configurable intervals (instant → +30s → +2m)
- [x] "Back to Work" switches to last productive app
- [x] "X min break" dismisses alert, pauses for configurable duration
- [x] Settings UI for alert timing and break duration

### Phase 3 Done When: ✅ COMPLETE
- [x] Can set daily focus goal in settings (1-8h slider)
- [x] Progress ring shows in widget, progress bar in dashboard
- [x] Celebration triggers when goal achieved (once per day)

### MVP Complete When:
- [ ] Used daily for 1 week
- [ ] Core workflow feels good
- [ ] No critical bugs

---

## What We Cut (and Why)

| Feature | Why Cut | Revisit When |
|---------|---------|--------------|
| Browser profile detection | Dia's profile indicator not accessible via AXUIElement | If Dia updates accessibility OR add manual tagging|
| Streak tracking | Complexity for marginal value | After 1 month of use if wanted |
| Multiple charts | App list with time bars is enough | If data exploration feels limited |
| Theme picker | One good theme is enough | If bored of Amethyst |
| Per-app alert timing | Same timing is simpler | If specific apps need different handling |
| "Add to Allowed" scope | Always = this session only | If need permanent allowlist |
| Data export | No proven need | If actually want to analyze in Excel |
| Keyboard shortcuts | Mouse is fine for now | If feel friction |

---

## References

- [NSPanel floating windows](https://cindori.com/developer/floating-panel)
- [SwiftUI on macOS](https://developer.apple.com/documentation/swiftui)
- [AXSwift for Accessibility API](https://github.com/tmandry/AXSwift)

---

*Simplified based on review feedback from DHH-style, Kieran-style, and Simplicity reviewers.*
*Core principle: Ship the minimum, use it, iterate based on reality.*
