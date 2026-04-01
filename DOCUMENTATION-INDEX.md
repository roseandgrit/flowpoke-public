# Flowpoke Redesign - Documentation Index

## Overview

Complete architectural redesign of Flowpoke macOS app. These documents capture the solution patterns, implementation details, and reference information for the floating widget, escalating alert system, goal tracking, and theme infrastructure.

---

## Documentation Structure

### 1. **FLOWPOKE-REDESIGN-SOLUTION.md** (22 KB)
**Comprehensive Technical Guide** - Read this for deep understanding

Contains:
- Architecture pattern explanations with code examples
- NSPanel floating window design with position persistence
- Alert escalation system (3 levels) with state machine logic
- Goal progress tracking and celebration mechanics
- Expandable dashboard with app usage breakdown
- Theme system (7 themes, Amethyst default)
- AppState singleton state management
- AppDelegate orchestration hub
- Complete file structure and patterns
- Configuration defaults
- Performance considerations

**Best for**: Understanding HOW everything works
**Audience**: Developers implementing features or extending system
**Length**: ~3,500 lines of documentation + code examples

---

### 2. **SOLUTION-QUICK-REF.md** (6.7 KB)
**Quick Reference Guide** - Use this for daily development

Contains:
- What's new overview (5-minute summary)
- File structure diagram
- Core settings and defaults
- Key patterns table with file references
- User flow diagrams
- Configuration examples
- Debugging tips
- Files to study based on your interest

**Best for**: Quick lookups during development
**Audience**: Developers building features
**Length**: ~250 lines, scannable format

---

### 3. **README.md** (5.3 KB)
**Project Overview** - Start here for orientation

Contains:
- Project summary and features
- Key user preferences
- Technical decisions (Swift, SQLite, EventKit)
- File structure overview
- Entitlements and build settings
- 6 available themes
- How to run the app
- Known issues

**Best for**: Project orientation
**Audience**: New contributors
**Length**: ~200 lines

---

### 4. **PRD.md** (15 KB)
**Product Requirements Document** - Reference for product decisions

Contains:
- Feature specifications
- User stories and use cases
- Technical requirements
- Design specifications
- Success metrics
- Roadmap

**Best for**: Understanding product vision
**Audience**: Product managers, designers
**Length**: ~500 lines

---

### 5. **.claude/CLAUDE.md** (existing)
**Project Context File** - Personal Assistant System status

Contains:
- Project status and phase
- Agents and commands available
- Integration configurations
- Changelog
- Next priorities

**Best for**: Understanding broader context
**Audience**: Project maintainer
**Length**: Variable

---

### 6. **docs/solutions/SWIFTUI_THEMING_BEST_PRACTICES.md** (new)
**UI Development Guide** - Prevention strategies for theme/styling bugs

Contains:
- Surface color patterns for gradient backgrounds
- TextField placeholder styling with ZStack pattern
- Layout best practices (horizontal vs vertical)
- Quick reference cheat sheet
- Prevention checklist for new UI elements

**Best for**: Avoiding UI bugs when creating new views
**Audience**: Developers building FlowPoke UI
**Length**: ~300 lines

Key rules:
1. Use `Color.white.opacity(0.15)` instead of `theme.surface` on gradients
2. Use ZStack pattern for TextField placeholders
3. Prefer horizontal layouts for breathing room

---

## Quick Navigation

### I want to understand...

**How floating windows work** → Read:
- FLOWPOKE-REDESIGN-SOLUTION.md → "Architecture Pattern: NSPanel Floating Windows"
- Check: `/Flowpoke/Infrastructure/FloatingPanel.swift` (148 lines)

**Alert escalation logic** → Read:
- FLOWPOKE-REDESIGN-SOLUTION.md → "Alert Escalation System"
- Check: `/Flowpoke/Infrastructure/AlertOverlayPanel.swift` (342 lines)
- Check: `/Flowpoke/App/AppDelegate.swift` lines 355-388

**Goal tracking & celebration** → Read:
- FLOWPOKE-REDESIGN-SOLUTION.md → "Goal Progress & Celebration System"
- Check: `/Flowpoke/Views/FloatingWidgetView.swift` lines 135-156

**State management** → Read:
- FLOWPOKE-REDESIGN-SOLUTION.md → "AppState & Settings Persistence"
- Check: `/Flowpoke/App/AppState.swift` (248 lines)

**The whole system orchestration** → Read:
- FLOWPOKE-REDESIGN-SOLUTION.md → "AppDelegate: Orchestration Hub"
- Check: `/Flowpoke/App/AppDelegate.swift` (482 lines)

**Theme system** → Read:
- FLOWPOKE-REDESIGN-SOLUTION.md → "Theme System: Amethyst Default"
- Check: `/Flowpoke/Themes/Theme.swift` (237 lines)

**UI styling on gradients** → Read:
- docs/solutions/SWIFTUI_THEMING_BEST_PRACTICES.md (complete guide)
- Key: Use `Color.white.opacity(0.15)` NOT `theme.surface`

### I want to modify...

**Alert escalation timing** → Edit:
- `/Flowpoke/App/AppState.swift` lines 41-43
- `alertSecondDelaySeconds` (default 30)
- `alertThirdDelayMinutes` (default 2)

**Widget size or layout** → Edit:
- `/Flowpoke/Views/FloatingWidgetView.swift` lines 27-36
- `/Flowpoke/Views/DashboardView.swift` lines 25-31

**Default theme** → Edit:
- `/Flowpoke/App/AppState.swift` line 9
- `/Flowpoke/Themes/Theme.swift` lines 210

**Goal minutes** → Edit:
- `/Flowpoke/Views/FloatingWidgetView.swift` line 8
- `@AppStorage("dailyGoalMinutes")`

**Break duration** → Edit:
- `/Flowpoke/App/AppState.swift` line 41
- `breakDurationMinutes`

### I want to add...

**New theme** → Edit:
- `/Flowpoke/Themes/Theme.swift`
- Add new `static let` theme definition
- Add to `allThemes` array line 166

**New alert level** → Edit:
- `/Flowpoke/Infrastructure/AlertOverlayPanel.swift` lines 5-25
- Modify `AlertLevel` enum
- Update escalation logic in AppDelegate

**New app category** → Edit:
- `/Flowpoke/Views/DashboardView.swift` lines 210-240
- Add to `barColor` property in AppUsageRow

---

## File Dependency Map

```
FlowpokeApp (entry point)
    ↓
AppDelegate (orchestration)
    ├─→ FloatingPanelController → FloatingPanel
    ├─→ AlertController → AlertOverlayPanel
    ├─→ ActivityMonitor (1-sec timer)
    ├─→ AppState (global state)
    └─→ DatabaseService (persistence)

FloatingWidgetView (main UI)
    ├─→ AppState (environment object)
    ├─→ ThemeManager
    ├─→ DashboardView (when expanded)
    └─→ CelebrationView (particles)

SettingsView
    ├─→ AppState (for sliders/toggles)
    ├─→ ThemeManager (theme picker)
    └─→ FloatingWidgetView → AppDelegate
```

---

## Code Patterns Summary

| Pattern | Files | Lines | Purpose |
|---------|-------|-------|---------|
| NSPanel Hosting | FloatingPanel.swift | 148 | Floating windows |
| Alert Escalation | AlertOverlayPanel.swift | 342 | 3-level progression |
| Goal Tracking | FloatingWidgetView.swift | 302 | Ring + celebration |
| Expandable UI | FloatingWidgetView.swift + DashboardView.swift | 568 | Compact ↔ Full |
| Singleton State | AppState.swift | 248 | Global state |
| Theme System | Theme.swift | 237 | 7 themes |
| Orchestration | AppDelegate.swift | 482 | Central hub |
| Monitoring | AppDelegate.swift | 60 lines | 1-sec loop |

---

## Key Implementation Details

### Position Persistence
- Saves as relative coordinates (0.0-1.0) in UserDefaults
- Works across multiple monitors
- Auto-relocates if off-screen
- File: `/Flowpoke/Infrastructure/FloatingPanel.swift` lines 66-76

### Alert Escalation State Machine
- Level 1: Immediate
- Level 2: After 30 seconds (configurable)
- Level 3: After 2 minutes (configurable)
- File: `/Flowpoke/App/AppDelegate.swift` lines 355-388

### Once-Per-Day Celebration
- Uses date-keyed UserDefaults flag
- Checks every 60 seconds
- Shows 20 colored particles
- Auto-dismisses after 3 seconds
- File: `/Flowpoke/Views/FloatingWidgetView.swift` lines 135-156

### Activity Monitoring
- 1-second timer fires continuously
- Logs every app change to SQLite
- Tracks distraction state
- Triggers escalation checks
- File: `/Flowpoke/App/AppDelegate.swift` lines 261-294

---

## Common Tasks

### Add a new theme
1. Open `/Flowpoke/Themes/Theme.swift`
2. Add `static let myTheme = Theme(...)` with your colors
3. Add to `allThemes` array line 166
4. Test by selecting in Settings

### Adjust alert timing
1. Open `/Flowpoke/App/AppState.swift`
2. Modify `alertSecondDelaySeconds` (default 30)
3. Modify `alertThirdDelayMinutes` (default 2)
4. Settings will auto-save to UserDefaults

### Change goal duration
1. Open `/Flowpoke/Views/FloatingWidgetView.swift` line 8
2. Modify `@AppStorage("dailyGoalMinutes")` default value
3. Widget will use new goal immediately

### Debug distraction state
Check AppDelegate logs or add print statements to:
- `checkForDistraction()` line 296
- `checkAlertEscalation()` line 355
- `checkActivity()` line 261

---

## Performance Notes

- Monitoring Loop: 1-second interval (low CPU)
- Database Writes: Async background
- Escalation Checks: Only when distracted
- Theme Switching: Instant with animation
- Memory: ~50MB estimated

---

## Testing Checklist

Essential tests before shipping:
- [ ] Widget position persists after restart
- [ ] Alert escalates correctly (30s, then 2min)
- [ ] Celebration shows only once per day
- [ ] Dashboard app breakdown is accurate
- [ ] Theme changes apply globally
- [ ] Break duration works as configured
- [ ] "Back to Work" switches apps correctly

---

## Document Maintenance

Last updated: December 30, 2025
Author: Claude Code
Status: Complete

### When to update these docs:
- New features added to codebase
- Architecture patterns changed
- New themes added
- Default values modified
- File structure reorganized

---

## Contact & Support

For questions about the Flowpoke redesign:
- Check relevant documentation above
- Review code comments in implementation files
- Check `.claude/CLAUDE.md` for project context
- Review git commit messages for rationale

---

## File Locations

**Documentation** (project root):
- Project root:
  - `FLOWPOKE-REDESIGN-SOLUTION.md` (comprehensive)
  - `SOLUTION-QUICK-REF.md` (quick reference)
  - `README.md` (overview)
  - `PRD.md` (product requirements)

**Source Code** (Flowpoke app):
- `Flowpoke/`
  - `Infrastructure/` - FloatingPanel, AlertOverlayPanel
  - `App/` - AppDelegate, AppState, FlowpokeApp
  - `Views/` - Widget, Dashboard, Settings
  - `Themes/` - Theme system
  - `Services/` - Database, Activity, Calendar, etc.

---

## Summary

This documentation set provides:
1. **Complete technical reference** (FLOWPOKE-REDESIGN-SOLUTION.md)
2. **Quick daily lookup** (SOLUTION-QUICK-REF.md)
3. **Project overview** (README.md)
4. **Product specifications** (PRD.md)
5. **Project status** (.claude/CLAUDE.md)

All architecture patterns are documented with code examples and file references for easy navigation and modification.
