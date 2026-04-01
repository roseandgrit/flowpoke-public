---
title: FlowPoke Start Focus Session Modal Theme and Layout Fixes
category: ui-bugs
component:
  - MenuBarView
  - StartSessionSheet
  - AppToggleChip
  - CustomAppChip
symptoms:
  - Start Focus Session modal displayed black/dark background instead of matching theme
  - Unable to add custom apps to focus session allowed apps list
  - Text scrunching/wrapping in vertical layout
  - App toggle chips (pills) rendered dark instead of theme-matching
root_cause:
  - UI elements using theme.surface which is dark/black on gradient backgrounds
  - No custom app storage mechanism
  - Vertical layout too narrow for content
tags:
  - swiftui
  - macos
  - theming
  - gradient-background
  - @AppStorage
date_fixed: 2025-12-31
severity: medium
---

# Start Focus Session Modal Theme and Layout Fixes

## Problem Summary

The Start Focus Session sheet had multiple UI issues making it difficult to use:
1. Text fields appeared black with invisible placeholder text
2. No way to add custom apps like "Calmly Writer"
3. Vertical layout caused text wrapping/scrunching
4. App toggle chips were too dark to see

## Root Cause

All issues stemmed from using `theme.surface` on gradient backgrounds. The Amethyst theme (and others) use purple gradients, but `theme.surface` is a dark color that doesn't provide enough contrast.

## Solutions

### Fix 1: Text Field Backgrounds with Visible Placeholders

**Before:**
```swift
TextField("What are you working on?", text: $taskName)
    .textFieldStyle(.plain)
    .padding(8)
    .background(theme.surface)  // Dark, invisible placeholder
    .cornerRadius(8)
```

**After:**
```swift
ZStack(alignment: .leading) {
    if taskName.isEmpty {
        Text("What are you working on?")
            .foregroundColor(.white.opacity(0.6))
    }
    TextField("", text: $taskName)
        .textFieldStyle(.plain)
        .foregroundColor(.white)
}
.padding(8)
.background(Color.white.opacity(0.15))
.cornerRadius(8)
```

SwiftUI doesn't support placeholder color styling, so the ZStack pattern is required.

### Fix 2: Custom App Search and Add

Added `@AppStorage` for persistence:
```swift
@AppStorage("customAllowedApps") private var customAppsData: Data = Data()

private var customApps: [String] {
    (try? JSONDecoder().decode([String].self, from: customAppsData)) ?? []
}

private func saveCustomApps(_ apps: [String]) {
    customAppsData = (try? JSONEncoder().encode(apps)) ?? Data()
}
```

Added search field and "+" button to add custom apps.

### Fix 3: Horizontal Layout

**Before:** Vertical 360x580 - cramped, required scrolling

**After:** Horizontal 520x420
- Apps on left (280px)
- Duration/Start on right (160px)

```swift
HStack(alignment: .top, spacing: 16) {
    // LEFT: App selection
    VStack { /* search, apps */ }
        .frame(width: 280)

    // RIGHT: Duration & Start
    VStack { /* duration buttons, start */ }
        .frame(width: 160)
}
```

### Fix 4: App Toggle Chips

**Before:**
```swift
.background(isSelected ? theme.accent.opacity(0.3) : theme.surface)
```

**After:**
```swift
.background(isSelected ? theme.accent.opacity(0.3) : Color.white.opacity(0.15))
.overlay(
    RoundedRectangle(cornerRadius: 12)
        .stroke(isSelected ? theme.accent : Color.white.opacity(0.2), lineWidth: 1)
)
```

## Prevention Strategy

When styling UI elements on gradient/translucent backgrounds:

| Element | Use This | NOT This |
|---------|----------|----------|
| Surface backgrounds | `Color.white.opacity(0.15)` | `theme.surface` |
| Input field backgrounds | `Color.white.opacity(0.15)` | `theme.surface` |
| Placeholder text | `.white.opacity(0.6)` via ZStack | Default placeholder |
| Unselected badges | `Color.white.opacity(0.15)` | `theme.surface` |
| Subtle borders | `Color.white.opacity(0.2)` | `theme.surface` |

## Files Modified

- `Flowpoke/Views/MenuBarView.swift` - All fixes applied here

## Related

- `docs/solutions/SWIFTUI_THEMING_BEST_PRACTICES.md` - General theming guidelines
- `Flowpoke/Themes/Theme.swift` - Theme definitions
