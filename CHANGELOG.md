# FlowPoke Changelog

Archived from CLAUDE.md on 2026-02-14. Git history has full details.

## February 14, 2026 (Session 11)
- Fixed persistent widget position drift (opacity timer was saving position without debounce or init guard)
- Removed redundant position tracking from opacity timer — `setFrameOrigin` override + `windowDidMove` notification are sufficient
- Initialized `lastSavedOrigin` after `restorePosition()` (was nil, causing first debounced save to always fire)
- Root cause: 3 systems fought to save position (debouncer, windowDidMove, opacity timer) — opacity timer bypassed all guards

## February 12, 2026 (Session 10)
- Todoist API migrated from REST v2 + Sync v9 to Sync v1 (old APIs returning 410 Gone)
- Token auth via file-based fallback (`~/.flowpoke-todoist-token`) to bypass cfprefsd caching
- Removed debug logging

## February 6, 2026 (Session 9)
- Rive integration attempted via Codex — infrastructure wired but `.riv` files can't be AI-generated
- Reverted mascot to Gemini PNGs (final)
- Discovered `cp -Rf` doesn't work for .app bundles — must use `ditto`

## February 6, 2026 (Session 8)
- Programmatic creature attempted 5+ ways, all failed at 52px — reverted to PNGs
- Fixed theme surface colors (black patches on gradient backgrounds)
- Fixed widget going off-screen (clampToScreen)
- Added duplicate instance guard and one-time accessibility prompt

## February 5, 2026 (Sessions 5-7)
- P5a: Orb mascot system — glass orb with 9 rendering layers, 5 states, sparkle particle system
- P5b: Animated programmatic creature — created then reverted (see Session 8)
- P2: Auto-refresh tasks (60-min timer, refresh on activation)
- P3: Reminders system (bell icon, notification bubbles, system notifications, snooze)
- Widget task drag-and-drop with WindowDragDisabled wrapper
- Orb blur reduction polish

## February 5, 2026 (Sessions 2-4)
- Fixed "Unknown" project names (race condition — projects must load before tasks)
- Fixed UI flickering (converted tasksByProject from computed to cached @Published)
- Inline task editing (tap to expand, due date quick buttons, optimistic updates)
- Drag-and-drop task reordering (grip handle, persists to Todoist Sync API)

## January 31, 2026
- Rainbow theme added
- Theme-aware UI colors (replaced hardcoded white with theme alternatives)
- Themed scrollbars (ThemedScrollView component)
- Widget position persistence finalized

## January 29, 2026 (Sessions 1-3)
- Todoist integration (TodoistService + TodoistTask model)
- Widget expands in place (64px to 280px with focus buttons + stats + tasks)
- Project-based task filtering with filter chips
- Full task list in both menu bar and widget
- Launch at Login (SMAppService)
- Widget position persistence (debounced save, relative coords)
- Timer/stats fixes

## December 30, 2024 (Sessions 1-4)
- Blob mascot ("Poke") added to floating widget
- Blob-only mode, purple gradient popover
- Fixed black border (TransparentHostingView)
- Fixed widget position off-screen (hardcoded dimensions)
- Fixed monitor switching (center-point validation)
- Fixed mascot sizing

## December 8, 2024
- Initial MVP: menu bar app, focus sessions, themes, activity monitoring, calendar
