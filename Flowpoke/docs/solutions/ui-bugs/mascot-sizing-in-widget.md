---
title: Mascot Too Small in Floating Widget
date: 2024-12-30
category: ui-bugs
tags: [mascot, MascotView, FloatingWidgetView, sizing, SwiftUI]
severity: cosmetic
status: resolved
---

# Mascot Too Small in Floating Widget

## Symptoms

- The mascot ("Poke") appears too small inside the purple bubble
- Excessive padding/whitespace visible around the mascot
- User feedback: "too much space around it"
- Affects both blob-only mode and full widget mode

## How to Recognize This Issue

1. Visual inspection: mascot doesn't fill the designated space
2. Compare mascot size to container size - significant gap visible
3. Mascot looks "lonely" or "far away" in its bubble

## Root Cause Analysis

The `MascotView` size was set too small relative to its container:

| Mode | Container | Original Mascot Size | Visible Padding |
|------|-----------|---------------------|-----------------|
| Blob-only | 64x64 circle | 56px | ~8px around edges |
| Full widget | 64px height bar | 44px | ~10px top/bottom |

The mascot image itself has some internal padding (for animation space), so when rendered at these sizes, the actual visible blob was even smaller.

## The Fix

Increased `MascotView` size in both modes to fill the space more fully:

### Blob-Only Mode

```swift
private var blobOnlyContent: some View {
    // Mascot fills the bubble completely
    MascotView(size: 84)  // Was: 56
        .drawingGroup()
        .overlay(celebrationOverlay)
}
```

### Full Widget Mode

```swift
private var collapsedContent: some View {
    HStack(spacing: 10) {
        // Blob mascot!
        MascotView(size: 84)  // Was: 44

        // ... rest of content
    }
    // ...
}
```

### Size Comparison

| Mode | Before | After | Change |
|------|--------|-------|--------|
| Blob-only | 56px | 84px | +50% |
| Full widget | 44px | 84px | +91% |

## Files Modified

- `/Flowpoke/Views/FloatingWidgetView.swift`
  - `blobOnlyContent` - Line 90
  - `collapsedContent` - Line 100

## Why 84px?

- The widget height is 64px, but `MascotView` clips to its bounds
- Using a size larger than container (84px) ensures the mascot fills edge-to-edge
- SwiftUI's `.clipShape(Circle())` on the blob-only background cleanly crops overflow
- For full widget, the mascot naturally centers and the HStack handles alignment

## Visual Result

Before:
```
┌─────────────┐
│   ╭───╮     │
│   │ 🟣 │     │  <- Small mascot with visible padding
│   ╰───╯     │
└─────────────┘
```

After:
```
┌─────────────┐
│  ╭─────╮    │
│  │ 🟣  │    │  <- Mascot fills the space
│  ╰─────╯    │
└─────────────┘
```

## Prevention Strategies

### For Future UI Sizing

1. **Test with actual assets**: Don't assume image size equals visual size (internal padding varies)
2. **Allow overflow + clip**: Using a larger size with clipping gives fuller appearance
3. **Match user expectations**: "Cute mascot" means prominent, not tucked away
4. **Preview at actual size**: SwiftUI previews can be deceptive - test in actual widget

### Design Guidelines for Flowpoke

- Mascot should be **prominent**, not subtle
- When in doubt, size up - users prefer "too cute" over "too small"
- Blob-only mode is specifically for showing off the mascot - maximize it

## Related Issues

- Mascot fuzziness during animations (mitigated with `.drawingGroup()`)
- Blob-only mode toggle via context menu (working)
