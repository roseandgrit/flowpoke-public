---
title: SwiftUI Theming Best Practices for Dark/Gradient Backgrounds
category: ui-patterns
tags:
  - SwiftUI
  - theming
  - dark-mode
  - gradients
  - macOS
date: 2024-12-31
status: active
component: All Views
---

# SwiftUI Theming Best Practices for Dark/Gradient Backgrounds

This guide documents proven patterns for styling UI elements when using dark themes or gradient backgrounds in FlowPoke.

---

## Table of Contents

1. [The Core Problem](#the-core-problem)
2. [Surface Color Pattern](#surface-color-pattern)
3. [TextField Placeholder Styling](#textfield-placeholder-styling)
4. [Layout Patterns](#layout-patterns)
5. [Quick Reference Cheat Sheet](#quick-reference-cheat-sheet)
6. [Prevention Checklist](#prevention-checklist)

---

## The Core Problem

FlowPoke uses gradient backgrounds (purple themes) for most views. The `Theme` struct provides colors like:

```swift
let surface: Color      // e.g., Color(hex: "27272A").opacity(0.95)
let background: Color   // e.g., Color(hex: "18181B")
```

**The Issue:** `theme.surface` is designed for opaque backgrounds but appears too dark/invisible on gradient backgrounds.

**Example of the bug:**
```swift
// BAD: Stat boxes with theme.surface are invisible on purple gradient
.background(theme.surface)  // Nearly invisible
```

**Visual result:** Elements blend into the gradient and become unreadable.

---

## Surface Color Pattern

### Rule: Use `Color.white.opacity(0.15)` instead of `theme.surface` on gradients

When placing UI elements on top of gradient or translucent backgrounds:

```swift
// GOOD: Semi-transparent white works on any dark background
.background(Color.white.opacity(0.15))

// GOOD: For slightly more prominent elements
.background(Color.white.opacity(0.2))

// BAD: Too dark on gradients
.background(theme.surface)
```

### When to Use Each

| Context | Use This |
|---------|----------|
| On solid `theme.background` | `theme.surface` |
| On gradient backgrounds | `Color.white.opacity(0.15)` |
| On translucent/glass backgrounds | `Color.white.opacity(0.1)` to `0.2` |
| For hover states | Add `0.05` to current opacity |
| For pressed states | Add `0.1` to current opacity |

### Real Example: StatBox

```swift
struct StatBox: View {
    let title: String
    let value: String
    let icon: String
    let theme: Theme

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
                Text(title)
                    .font(.caption2)
                    .foregroundColor(theme.textSecondary)
            }

            Text(value)
                .font(.headline)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        // KEY: Use white opacity, NOT theme.surface
        .background(Color.white.opacity(0.2))
        .cornerRadius(8)
    }
}
```

### Real Example: App Selection Chips

```swift
struct AppToggleChip: View {
    let app: String
    let isSelected: Bool
    let theme: Theme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .bold))
                }
                Text(app)
                    .font(.caption2)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            // Selected: accent with transparency, Unselected: white opacity
            .background(isSelected ? theme.accent.opacity(0.3) : Color.white.opacity(0.15))
            .foregroundColor(isSelected ? theme.accent : theme.text)
            .cornerRadius(12)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isSelected ? theme.accent : Color.white.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
```

---

## TextField Placeholder Styling

### The Problem

SwiftUI's `TextField` doesn't support styling the placeholder text color directly. On dark backgrounds, the default gray placeholder is invisible.

### Solution: ZStack Overlay Pattern

```swift
// GOOD: ZStack with conditional placeholder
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

// BAD: Default placeholder is invisible on dark backgrounds
TextField("What are you working on?", text: $taskName)
    .textFieldStyle(.plain)
```

### Complete Pattern

```swift
// Standard text input on gradient background
ZStack(alignment: .leading) {
    // Placeholder (shows when empty)
    if inputText.isEmpty {
        Text("Placeholder text...")
            .foregroundColor(.white.opacity(0.5))  // Adjust 0.5-0.7 for visibility
            .font(.body)  // Match TextField font
    }

    // Actual TextField
    TextField("", text: $inputText)
        .textFieldStyle(.plain)
        .foregroundColor(.white)
        .font(.body)
}
.padding(8)
.background(Color.white.opacity(0.15))
.cornerRadius(8)
```

### Search Field Pattern

```swift
HStack {
    Image(systemName: "magnifyingglass")
        .foregroundColor(.white.opacity(0.7))
        .font(.caption)

    ZStack(alignment: .leading) {
        if searchText.isEmpty {
            Text("Search...")
                .font(.caption)
                .foregroundColor(.white.opacity(0.5))
        }
        TextField("", text: $searchText)
            .textFieldStyle(.plain)
            .font(.caption)
            .foregroundColor(.white)
    }
}
.padding(6)
.background(Color.white.opacity(0.15))
.cornerRadius(6)
```

---

## Layout Patterns

### Prefer Horizontal Layouts for Breathing Room

When content needs visual separation, use horizontal layouts:

```swift
// GOOD: Horizontal layout gives each section space
HStack(alignment: .top, spacing: 16) {
    // Left section: Apps
    VStack(alignment: .leading, spacing: 8) {
        Text("Allowed apps")
        ScrollView { /* app list */ }
    }
    .frame(width: 280)

    // Right section: Settings
    VStack(alignment: .leading, spacing: 16) {
        Text("Duration")
        // duration buttons
        Spacer()
        Button("Start") { }
    }
    .frame(width: 160)
}

// LESS IDEAL: Vertical stacking can feel cramped
VStack(spacing: 8) {
    Text("Allowed apps")
    ScrollView { /* app list */ }
    Text("Duration")
    // duration buttons
    Button("Start") { }
}
```

### Fixed Frame Widths for Predictable Layout

```swift
// GOOD: Fixed width for predictable layout
.frame(width: 280)

// AVOID: Unbounded expansion
.frame(maxWidth: .infinity)  // Can cause layout issues in NSPanel
```

### Progress Bar Pattern

```swift
GeometryReader { geo in
    ZStack(alignment: .leading) {
        // Track (background)
        RoundedRectangle(cornerRadius: 2)
            .fill(Color.white.opacity(0.15))  // NOT theme.surface
            .frame(height: 4)

        // Fill (progress)
        RoundedRectangle(cornerRadius: 2)
            .fill(goalAchieved ? Color.green : theme.accent)
            .frame(width: geo.size.width * progress, height: 4)
            .animation(.easeInOut(duration: 0.3), value: progress)
    }
}
.frame(height: 4)
```

---

## Quick Reference Cheat Sheet

### Colors on Gradient Backgrounds

| Element | Use |
|---------|-----|
| Surface/card background | `Color.white.opacity(0.15)` |
| Stat boxes | `Color.white.opacity(0.2)` |
| Input fields | `Color.white.opacity(0.15)` |
| Badges/chips (unselected) | `Color.white.opacity(0.15)` |
| Badges/chips (selected) | `theme.accent.opacity(0.3)` |
| Borders/strokes | `Color.white.opacity(0.2)` |
| Placeholder text | `.white.opacity(0.5)` to `.white.opacity(0.6)` |
| Secondary text | `theme.textSecondary` (already tuned) |
| Primary text | `theme.text` or `.white` |

### Component Patterns

```swift
// Card/Box
.background(Color.white.opacity(0.15))
.cornerRadius(8)

// Button (unselected)
.background(Color.white.opacity(0.15))
.foregroundColor(theme.text)
.cornerRadius(8)

// Button (selected)
.background(theme.accent)
.foregroundColor(.white)
.cornerRadius(8)

// Input field
.padding(8)
.background(Color.white.opacity(0.15))
.cornerRadius(8)

// Chip (unselected)
.padding(.horizontal, 8)
.padding(.vertical, 4)
.background(Color.white.opacity(0.15))
.cornerRadius(12)

// Chip (selected)
.background(theme.accent.opacity(0.3))
.overlay(
    RoundedRectangle(cornerRadius: 12)
        .stroke(theme.accent, lineWidth: 1)
)
```

---

## Prevention Checklist

Use this checklist when creating new UI elements in FlowPoke:

### Before Starting
- [ ] Identify background type (solid, gradient, or translucent)
- [ ] Check if parent view uses `popoverBackground` or `sheetBackground`
- [ ] Determine if element appears on top of theme gradient

### Surface Backgrounds
- [ ] If on gradient: Use `Color.white.opacity(0.15)` NOT `theme.surface`
- [ ] If on solid background: `theme.surface` is OK
- [ ] For hover/pressed states: Increase opacity by 0.05-0.1

### Text Fields
- [ ] Never rely on TextField's default placeholder on dark backgrounds
- [ ] Use ZStack pattern with explicit placeholder Text view
- [ ] Set placeholder color to `.white.opacity(0.5)` or higher

### Buttons and Chips
- [ ] Unselected state: `Color.white.opacity(0.15)`
- [ ] Selected state: `theme.accent` or `theme.accent.opacity(0.3)` with border
- [ ] Text contrast: white on accent, theme.text on white opacity

### Progress Indicators
- [ ] Track: `Color.white.opacity(0.15)` NOT `theme.surface`
- [ ] Fill: `theme.accent` or semantic colors (green for complete, etc.)

### Borders and Strokes
- [ ] Use `Color.white.opacity(0.2)` or `Color.white.opacity(0.3)`
- [ ] For emphasis: `theme.accent.opacity(0.5)` or `theme.primary.opacity(0.3)`

### Testing
- [ ] Test with all 7 themes (Amethyst, Violet Hour, Sparkle, Glass, Midnight, Soft, Mono)
- [ ] Verify elements are visible on both gradient and solid backgrounds
- [ ] Check text contrast meets readability standards

---

## Files Using These Patterns

Reference implementations in the codebase:

| File | Pattern Demonstrated |
|------|----------------------|
| `Views/MenuBarView.swift` | StatBox, chat input, allowed apps badges |
| `Views/FloatingWidgetView.swift` | Progress bar on gradient |
| `Views/StartSessionSheet` (in MenuBarView.swift) | ZStack placeholder, app chips, duration buttons |

---

## Related Documentation

- [Floating Widget Fixes](./ui-bugs/floating-widget-fixes-dec-2024.md) - Original bug fixes for dark backgrounds
- [Best Practices macOS Widgets](../BEST_PRACTICES_MACOS_WIDGETS.md) - Broader macOS widget patterns
- [Theme.swift](/Flowpoke/Themes/Theme.swift) - Theme color definitions

---

**Last Updated:** December 31, 2024
**Author:** Claude (compounding session)
