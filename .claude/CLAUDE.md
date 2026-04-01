# FlowPoke

> A gentle poke to keep you in flow.

macOS menu bar + floating widget app for focus/productivity tracking with AI chat.

**Owner**: FlowPoke | **Started**: Dec 2024 | **Status**: MVP complete

## What's Built

- Menu bar popover + floating widget (NSPanel, expands in place on click)
- Glass orb mascot ("Poke") — faceless body PNG + animated PokeFaceView overlay (blinking, micro-expressions, catchlights) + per-state body animations (float, bounce, shake, droop) + visible glow/color shifts/sparkles/cracks + angry size scaling (1.25x baseline → 1.95x at brokenFlow)
- Todoist integration (Sync v1 API) — full task list, project grouping, filter chips, inline edit (title/due/project), drag reorder, reminders, inline add with project picker
- Focus sessions with custom app allowlists + distraction detection
- Activity monitoring (Accessibility APIs) + Calendar (EventKit)
- AI chat via Claude CLI (`--print`, Max subscription OAuth) with calendar + tasks + app usage context
- Expandable chat UI (collapses tasks, scrollable conversation, auto-scroll)
- Stats window (SwiftUI `Window` scene — app usage bars, focus goal progress)
- 8 themes (Amethyst default), theme-aware UI, themed scrollbars, SwiftUI popover theme picker
- Launch at Login (SMAppService), widget position persistence

## Key Preferences

- Purple theme required, cute mascot
- Visual-only notifications (no audio)
- Monologue (dictation app) = NEVER penalize as distraction

## Technical Stack

| Component | Choice |
|-----------|--------|
| Language | Swift + SwiftUI |
| Database | SQLite (WAL mode, serial queue, SQLITE_TRANSIENT, auto-repair) |
| AI Backend | Claude CLI (`--print`, Max subscription OAuth) |
| Tasks | Todoist Sync v1 API |
| Floating Window | NSPanel (non-activating) |
| Login | SMAppService (macOS 13+) |

## Build & Deploy

```bash
cd Flowpoke
xcodebuild -project FlowPoke.xcodeproj -scheme FlowPoke -configuration Release clean build SYMROOT=/tmp/FlowPokeBuild

# MUST delete old app first, then ditto (ditto merges, leaves stale artifacts)
pkill -9 -f FlowPoke
rm -rf /Applications/FlowPoke.app
ditto /tmp/FlowPokeBuild/Release/FlowPoke.app /Applications/FlowPoke.app

# Verify binary changed
md5 /tmp/FlowPokeBuild/Release/FlowPoke.app/Contents/MacOS/FlowPoke
md5 /Applications/FlowPoke.app/Contents/MacOS/FlowPoke

open /Applications/FlowPoke.app
```

### Todoist Token

```bash
TODOIST_TOKEN=$(grep '^TODOIST_API_TOKEN=' ~/.env | cut -d= -f2)
echo -n "$TODOIST_TOKEN" > ~/.flowpoke-todoist-token
```

- App reads `~/.flowpoke-todoist-token` first, falls back to UserDefaults
- **Never use `source ~/.env`** — causes auth header corruption

### Permissions

- **Accessibility**: System Settings > Privacy & Security > Accessibility > FlowPoke
- **Calendar**: Granted on first launch prompt

## UI Rules

1. **Surface colors on gradients**: Use `Color.white.opacity(0.15)` — never `theme.surface` (reads as black patches on gradient backgrounds)
2. **TextField placeholders**: ZStack pattern (SwiftUI doesn't support placeholder styling)
3. **NSHostingView**: Keep frame size CONSTANT, only change content visibility (constraint crashes otherwise)

```swift
// On gradient backgrounds:
.background(Color.white.opacity(0.15))  // YES
.background(theme.surface)              // NO

// TextField placeholder:
ZStack(alignment: .leading) {
    if text.isEmpty {
        Text("Placeholder...").foregroundColor(.white.opacity(0.6))
    }
    TextField("", text: $text).textFieldStyle(.plain).foregroundColor(.white)
}
```

## Activity Tracking

- **Widget timer** (`loadTodayTime`) = ALL tracked activity
- **Menu "Focus" stat** (`todayFocusTime`) = Only time during focus sessions
- **Menu "Distractions"** = Distracted time during focus sessions
- If all 0 → check Accessibility permissions

## Mascot: "Poke"

Cloud creature inside glass orb. **Three-layer system:**
1. **Body**: Single faceless Gemini PNG (`poke-faceless.png`) — cream cloud with paw bumps, no face features
2. **Face**: `PokeFaceView` overlay — procedural kawaii face with idle behavior system (peek, wink, slow blink, regular blink), micro-expression mouth drift, mouth reactions (tiny "oh" on peek, smile while looking), pink blush cheeks, catchlight dots on open eyes. Independent left/right eye openness for asymmetric expressions. Expression params driven by `PokeExpression` per `OrbState`. Agitated mode in disturbed/brokenFlow (rapid 0.8-2s blinks).
3. **Body animation**: `CreatureAnimation` via `TimelineView` — continuous per-state motion (resting=gentle float, lightFocus=bouncy, deepFlow=zen hover, disturbed=tremble, brokenFlow=droop+shiver)

Orb provides glow, sparkles, cracks, and glass effects around creature.

**Orb visual effects (tuned Feb 17, 2026):**
- Color shifts per state: cream (resting) → purple (lightFocus) → blue (deepFlow) → orange (disturbed) → red (brokenFlow)
- Glow intensity/radius scale with state (0.3→0.85 intensity, 6→20px radius)
- Sparkles render IN FRONT of creature (moved from behind, layer order matters)
- Glass cracks: white fracture lines with glow blur behind, 2-3px width, visible at widget size
- **Angry scaling**: orb physically grows when distracted. 1.25x baseline → 1.65x disturbed → 1.95x brokenFlow. Spring animation on growth, easeInOut on shrink. Grows past widget bounds by design.
- **No `.drawingGroup()`** on OrbMascotView — it rasterizes to frame bounds and clips glow/scale
- **No `.clipShape()`** on widget container — replaced with background-only clipping so orb can overflow

**Widget container heights:**
- Blob mode: 180px (fits 84px * 1.95 = 164px max angry scale + glow), orb centered via `.frame(maxWidth/maxHeight: .infinity)`
- Normal collapsed: 74px (fits 56px * 1.25 = 70px + padding)
- `restorePosition()` in FloatingPanel reads `blobOnlyMode` from UserDefaults to set correct initial panel frame height
- `FloatingWidgetView.onAppear` fires `widgetExpandedChanged` notification to sync panel frame on launch

**Idle behaviors (resting state only, `allowIdleBehaviors: true`):**
- **Peek** (20%): both eyes slowly open to 0.62 (tiny dots), hold 1.2s with drift, close back. Mouth does tiny "oh" then smile.
- **Wink** (20%): one random eye widens to 0.50 (wider crescent, stays below dot threshold), other stays sleepy.
- **Slow blink** (20%): crescents widen to 0.50, hold, deliberate close-and-reopen. Gentle smile during open.
- **Blink** (40%): standard quick both-eyes-close (same as before).
- Cooldown between events: 4-10s resting, 0.8-2s agitated.
- `agitated: true` when disturbed/brokenFlow — 85% rapid blinks, 15% nervous peek. Blink interval 0.8-2.0s.
- All transitions use smoothstep easing. Targets intentionally low to avoid jarring crescent→dot mode switch.

**Old per-state PNGs** (`poke-resting.png` etc.) still in Resources but no longer used — faceless + animated face replaced them.

**Don't retry** (all failed at 52px):
- Programmatic body (PokeBodyView) — 5+ iterations, all "dumpling"-shaped
- Rive — subscription cancelled, `.riv` files can't be AI-generated

**Future animation**: Lottie (JSON, AI-generatable, `lottie-ios`)

Dead files kept: `PokeBodyView.swift` (dead code), `SimpleMenuBarView.swift` (unused). Rive code removed from `OrbMascotView`.

## Known Issues

- Orb glow tuned (Feb 17) — was invisible, now visible. May need further tweaking per-theme
- Layout recursion warning on startup (benign)
- "Unable to obtain task name port" warning (benign)
- Chat responses take 3-5s (CLI spawn overhead per message). P6 will add session resume for faster follow-ups.
- Historical `loginwindow` data in DB from before system process filter was added (Feb 27). Will age out or can be cleared via Settings > Data > Clear All Data.

## Fixed Issues

- **App icon missing** — FIXED (Mar 1, 2026). Assets.xcassets was never added to the Xcode project, so `ASSETCATALOG_COMPILER_APPICON_NAME` did nothing. `GENERATE_INFOPLIST_FILE = YES` also silently ignored `INFOPLIST_KEY_CFBundleIconFile`. Fix: created `.icns` via `iconutil`, switched project to `GENERATE_INFOPLIST_FILE = NO` with manual `Info.plist` (uses Xcode variables for `$(EXECUTABLE_NAME)`, `$(PRODUCT_BUNDLE_IDENTIFIER)`, etc.). Icon source: `flowpoke-icon-final.png` (Gemini-generated kawaii cloud in glass orb, purple theme). `.icns` at `Resources/AppIcon.icns`. **Deploy requires deleting old .app first** — `ditto` merges and leaves stale artifacts.
- **Settings/Stats close quits app** — FIXED (Mar 1, 2026). `.accessory` apps terminate when last window closes by default. Added `applicationShouldTerminateAfterLastWindowClosed` returning `false` in AppDelegate.
- **Widget showing daily total when idle** — FIXED (Mar 1, 2026). Collapsed widget was showing cumulative daily app usage time even with no focus session. Now shows `0` when idle, matching menu bar behavior. Countdown only during active focus sessions.
- **Old app bundle artifacts cleaned** — FIXED (Mar 1, 2026). Found 3 dead copies: nested `.app` inside main bundle (from `cp -Rf` merge), `.old.app` backup, `~/Applications` copy. All removed. DerivedData cleaned.
- **Task project picker missing** — FIXED (Feb 25, 2026). Project picker was gated behind `tasksByProject.count > 1` and only showed projects with existing tasks. Now always visible, uses full `TodoistService.shared.projects` list. Also added project picker to task edit row with `item_move` Sync v1 command for moving tasks between projects. Filtered duplicate Inbox from dropdown (API returns it but we handle Inbox separately as nil projectId).
- **Menu bar timer showing daily total** — FIXED (Feb 18, 2026). Was showing `h:mm` daily app usage total (looked like a countdown). Now shows `0` when idle, countdown only during active focus sessions.
- **Chat responses invisible** — FIXED (Feb 18, 2026). Chat only showed last assistant message in 2 lines (`.lineLimit(2)`). Replaced with expandable chat mode: tasks collapse, scrollable conversation view appears with user/assistant bubbles, "< Tasks" back button to return. Sending from collapsed input bar auto-expands.
- **Stats window never opened** — FIXED (Feb 27, 2026). Manual `NSWindow` creation didn't surface for `.accessory` apps. Replaced with SwiftUI `Window` scene (`id: "stats"`) + `@Environment(\.openWindow)` — same mechanism as Settings. Works reliably now.
- **Stats button did nothing** — FIXED (Feb 18, 2026). Action was `/* TODO */`. Originally wired to manual `NSWindow` (didn't work, see above).
- **Theme emojis washed out** — FIXED (Feb 18, 2026). Native `Menu` renders as `NSMenu` which tints emoji. Replaced with SwiftUI `.popover` that stays in SwiftUI rendering pipeline — full-color emoji preserved.
- **OpenRouter dead code removed** — CLEANED (Feb 27, 2026). Removed OpenRouter API key setting from Integrations, `openRouterAPIKey` from AppState, OpenRouterService class + error enum. `ProductivityContext` kept (used by ClaudeCLIService).
- **Chat backend: OpenRouter → Claude CLI** — FIXED (Feb 18, 2026). Replaced `OpenRouterService` with `ClaudeCLIService`. Spawns `claude --print` (Max subscription OAuth, no API key). Strips `ANTHROPIC_API_KEY` and `CLAUDECODE` from subprocess env (prevents nested-session detection when launched from Claude Code).
- **Chat context missing calendar/tasks** — FIXED (Feb 18, 2026). `ProductivityContext.build()` now includes `appState.todayEvents` (calendar with times, attendees, active/upcoming) and `appState.tasksByProject` (Todoist tasks with due dates, priority).
- **SQLite index corruption** — FIXED (Feb 17, 2026). Root cause: `sqlite3_bind_text` with `nil` destructor on Swift temporaries (use-after-free) + `delete` journal mode vulnerable to `pkill -9`. Fix: WAL mode, `SQLITE_TRANSIENT` on all binds, serial `DispatchQueue` for all DB access, `sqlite3_bind_null` for optionals, `INSERT` instead of `INSERT OR REPLACE` for activity (UUIDs never collide), `PRAGMA integrity_check` + `REINDEX` on startup if corruption detected.
- **Settings audit + cleanup** — FIXED (Feb 27, 2026). Full audit of all settings tabs. Always Allowed Apps editor built (was "Coming soon..." stub). Export Data wired to NSSavePanel CSV export. Clear All Data wired to `DatabaseService.clearAllData()`. Show in Dock toggle wired to `NSApp.setActivationPolicy()` (was cosmetic only). System processes filtered from activity tracking (`loginwindow`, `ScreenSaverEngine`, etc.).
- **Blob mode clipping** — FIXED (Feb 17, 2026). Panel frame was hardcoded to 64px in `restorePosition()` but blob mode content is 116-180px. Fix: reads `blobOnlyMode` from UserDefaults, uses 180px for blob. Orb centered in container. `onAppear` notification syncs panel frame.

## Position Persistence (Don't Re-Break)

Widget position saved via `setFrameOrigin` override + `windowDidMove` notification, debounced 0.5s on `.common` RunLoop mode. Guards: `isInitializing` (first 0.5s), `isResizingForExpansion` (expand/collapse). `lastSavedOrigin` initialized in `restorePosition()` to prevent spurious first-save. `synchronize()` called after every save (insurance against `pkill -9` during deploys).

**Rules:**
- **Do NOT add position saving to the opacity timer** — caused cumulative drift (no debounce, no init guard)
- **`screenDidChange` must use `screen.frame`**, NOT `screen.visibleFrame` — `visibleFrame` excludes Dock area, widget near Dock gets falsely flagged as "off screen" and relocated to bottom-left on any display change
- **`canBecomeKey` must be `false` when collapsed** — otherwise the widget steals keyboard focus from other apps on open/drag. Only `true` when expanded (text fields need it).

## Preferences Cleanup

App auto-cleans stale UserDefaults domains on launch (old domain names from previous bundle identifiers). Check `PRODUCT_BUNDLE_IDENTIFIER` in the Xcode project for the current domain.

## Debug Logging

File-based debug log at `~/.flowpoke-debug.log` — records all `setFrame`/`setFrameOrigin` calls + position saves + restores. macOS 15+ suppresses `NSLog`/`print` from GUI apps in the unified log, so file-based logging is the only reliable option.

## Next Steps

**P5c: Shape Variety + Accessories** — creature shapes (cloud/star/rainbow/planet/blob), accessories (glasses, held items, head things), theme-matched orb styles, unlock system via focus streaks. Design refs in `plans/`.

**P6: Smart Chat (Phase 2)** — Current: Claude CLI `--print` with static context dump (calendar + tasks + app usage). Next:
- **Session resume** (`--resume` flag) — avoid CLI spawn overhead per message, maintain conversation history
- **Streaming responses** (`--output-format stream-json`) — show text as it generates instead of waiting for full response
- **Tool use** — let the LLM actively query calendar, tasks, focus sessions, activity DB (instead of static context dump)
- **Conversation memory** — persist chat history in SQLite, load recent messages as context
- **Smart routing** — auto-detect if question needs tools vs static context
- See the SmarterClaude project for full streaming + session resume + tool-use pattern (Node.js backend, SSE to Swift)

**Lower priority**: Stats detail window enhancements (date range picker, session history view)

## Session History

Full changelog archived in `CHANGELOG.md`. Git history has all details.
