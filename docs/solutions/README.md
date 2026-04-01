# FlowPoke Solutions Documentation

Comprehensive documentation of bugs fixed and features implemented in the FlowPoke macOS focus application.

## Quick Index

### Recent Session: December 31, 2025
See [SESSION_SUMMARY_DEC31_2025.md](./SESSION_SUMMARY_DEC31_2025.md) for overview of all 5 problems solved in this session.

---

## Documentation by Category

### UI Bugs (3 problems)

| Document | Severity | Status |
|----------|----------|--------|
| [Widget Opacity Slider Not Working](./ui-bugs/widget-opacity-slider-debug-build-fix.md) | High | Resolved |
| [Grey "No active session" Text Hard to Read](./ui-bugs/grey-no-session-text-readability.md) | Moderate | Resolved |
| [Multiple FlowPoke.app Builds in Spotlight](./build-errors/multiple-app-builds-cleanup.md) | Moderate | Resolved |

### Build Errors (1 problem)

| Document | Severity | Status |
|----------|----------|--------|
| [Multiple Builds Cleanup](./build-errors/multiple-app-builds-cleanup.md) | Moderate | Resolved |

### Session Features (2 new features)

| Document | Status |
|----------|--------|
| [Allow App Button Feature](./session-features/allow-app-button-feature.md) | Implemented |
| [Force Full Screen Mode Feature](./session-features/force-full-screen-mode.md) | Implemented |

---

## Key Takeaways

### Top Issues Fixed
1. **Build environment confusion** - Old cached builds interfering with development
2. **Color contrast** - Grey text on gradient backgrounds illegible
3. **Multiple builds** - Spotlight showing duplicate app entries

### Features Added
1. **Allow App button** - Quick way to allowlist apps for current session
2. **Force Full Screen mode** - Maintains focus by preventing accidental exits

### Prevention Guidelines
- Always run from Xcode during development
- Test on actual backgrounds before committing color changes
- Clean DerivedData and /Applications regularly
- Session-scope settings for flexibility

---

## YAML Schema

All documentation uses consistent frontmatter:

```yaml
---
title: Problem/Feature Name
category: ui-bugs | build-errors | session-features
problem_type: bug-type or new-feature
severity: critical | high | moderate | minor
date: YYYY-MM-DD
components: [list of affected components]
tags: [searchable keywords]
symptoms: [observable issues]
resolution_status: resolved
---
```

---

## How to Use This Documentation

### For Reference
- Search by category folder (ui-bugs/, build-errors/, session-features/)
- Use tags in YAML frontmatter to find related issues
- Follow cross-references to connected problems

### For Prevention
- Each document includes "Prevention" section with guidelines
- Review before implementing similar features
- Use "Detection" strategies to catch issues early

### For Onboarding
- Start with SESSION_SUMMARY_DEC31_2025.md for overview
- Read each document in your area of responsibility
- Review "Related Issues" for connected context

---

## File Organization

```
docs/solutions/
├── README.md (this file)
├── SESSION_SUMMARY_DEC31_2025.md
├── SWIFTUI_THEMING_BEST_PRACTICES.md
├── ui-bugs/
│   ├── widget-opacity-slider-debug-build-fix.md
│   ├── grey-no-session-text-readability.md
│   ├── floating-widget-fixes-dec-2024.md
│   ├── menu-bar-timer-sync-and-display.md
│   └── start-focus-session-theming.md
├── build-errors/
│   └── multiple-app-builds-cleanup.md
└── session-features/
    ├── allow-app-button-feature.md
    ├── force-full-screen-mode.md
    └── dynamic-session-controls.md
```

---

## Statistics

| Metric | Count |
|--------|-------|
| Total Documentation Files | 12 |
| Bugs Documented | 3 |
| Features Documented | 2 |
| Cross-References | 8+ |
| Code Examples | 15+ |
| Prevention Guidelines | 20+ |

---

## Navigation

- **Latest Session**: [December 31, 2025](./SESSION_SUMMARY_DEC31_2025.md)
- **All UI Bugs**: [ui-bugs/](./ui-bugs/)
- **All Build Issues**: [build-errors/](./build-errors/)
- **All Session Features**: [session-features/](./session-features/)
- **Best Practices**: [SWIFTUI_THEMING_BEST_PRACTICES.md](./SWIFTUI_THEMING_BEST_PRACTICES.md)

---

## Contributing

When adding new documentation:

1. Use YAML frontmatter with all required fields
2. Add to appropriate category folder
3. Include code examples and prevention guidelines
4. Add cross-references to related documents
5. Update this README with new entries

---

Last Updated: December 31, 2025
