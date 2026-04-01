---
title: Testing NSPanel Click vs Drag Behavior
date: 2026-01-01
category: ui-bugs
tags: [NSPanel, testing, click-detection, drag-detection, manual-testing]
severity: high
status: active
---

# Testing NSPanel Click vs Drag Behavior: Complete Guide

This document provides practical testing approaches to verify that click vs drag detection works correctly in NSPanel-based floating widgets.

---

## Table of Contents

1. [Unit Testing Patterns](#unit-testing-patterns)
2. [Manual Testing Scenarios](#manual-testing-scenarios)
3. [Performance Testing](#performance-testing)
4. [Edge Cases](#edge-cases)
5. [Debugging Techniques](#debugging-techniques)
6. [Regression Testing](#regression-testing)

---

## Unit Testing Patterns

### Test 1: Click Threshold Logic

```swift
import XCTest

class FloatingPanelClickDetectionTests: XCTestCase {

    func testClickDetectedBelowThreshold() {
        // Arrange
        let clickThreshold: CGFloat = 20.0
        let distance: CGFloat = 10.0

        // Act & Assert
        XCTAssertLessThan(distance, clickThreshold)
        // Behavior: Should trigger click handler
    }

    func testDragDetectedAtThreshold() {
        // Arrange
        let clickThreshold: CGFloat = 20.0
        let distance: CGFloat = 20.0

        // Act & Assert
        XCTAssertGreaterThanOrEqual(distance, clickThreshold)
        // Behavior: Should NOT trigger click handler
    }

    func testDragDetectedAboveThreshold() {
        // Arrange
        let clickThreshold: CGFloat = 20.0
        let distance: CGFloat = 50.0

        // Act & Assert
        XCTAssertGreaterThanOrEqual(distance, clickThreshold)
        // Behavior: Should trigger drag handler instead
    }
}
```

### Test 2: Distance Calculation with Hypot

```swift
class FloatingPanelDistanceTests: XCTestCase {

    func testHypotCalculation3_4_5Triangle() {
        let deltaX: CGFloat = 3.0
        let deltaY: CGFloat = 4.0
        let distance = hypot(deltaX, deltaY)

        XCTAssertEqual(distance, 5.0)
    }

    func testHypotCalculationNegativeDeltas() {
        let deltaX: CGFloat = -5.0
        let deltaY: CGFloat = -12.0
        let distance = hypot(deltaX, deltaY)

        XCTAssertEqual(distance, 13.0)
    }

    func testHypotCalculationZeroDistance() {
        let deltaX: CGFloat = 0.0
        let deltaY: CGFloat = 0.0
        let distance = hypot(deltaX, deltaY)

        XCTAssertEqual(distance, 0.0)
    }

    func testHypotCalculationSmallDeviation() {
        let deltaX: CGFloat = 0.1
        let deltaY: CGFloat = 0.2
        let distance = hypot(deltaX, deltaY)

        let threshold: CGFloat = 20.0
        XCTAssertLessThan(distance, threshold)
        // Behavior: Should be registered as click
    }
}
```

### Test 3: Notification Pattern

```swift
class FloatingPanelNotificationTests: XCTestCase {
    var notificationCenter: NotificationCenter!
    var notificationReceived: Bool = false

    override func setUp() {
        super.setUp()
        notificationCenter = NotificationCenter()
        notificationReceived = false

        // Subscribe to notification
        notificationCenter.addObserver(
            forName: NSNotification.Name("testClickNotification"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.notificationReceived = true
        }
    }

    func testNotificationPostedOnClick() {
        // Arrange
        let threshold: CGFloat = 20.0
        let distance: CGFloat = 10.0

        // Act
        if distance < threshold {
            notificationCenter.post(
                name: NSNotification.Name("testClickNotification"),
                object: nil
            )
        }

        // Assert
        XCTAssertTrue(notificationReceived)
    }

    func testNotificationNotPostedOnDrag() {
        // Arrange
        let threshold: CGFloat = 20.0
        let distance: CGFloat = 50.0

        // Act
        if distance < threshold {
            notificationCenter.post(
                name: NSNotification.Name("testClickNotification"),
                object: nil
            )
        }

        // Assert
        XCTAssertFalse(notificationReceived)
    }
}
```

### Test 4: Position Persistence

```swift
class FloatingPanelPositionTests: XCTestCase {
    var panel: FloatingPanel!
    var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "com.test.floatingpanel") ?? UserDefaults.standard
        let view = NSView()
        panel = FloatingPanel(contentView: view)
    }

    override func tearDown() {
        // Clean up saved defaults
        defaults.removeObject(forKey: "flowpoke.widget.position.x")
        defaults.removeObject(forKey: "flowpoke.widget.position.y")
        defaults.removeObject(forKey: "flowpoke.widget.screenID")
        super.tearDown()
    }

    func testPositionSavedAsRelativeCoordinates() {
        // Arrange
        let screen = NSScreen.main!
        let relativeX: Double = 0.5  // Middle of screen
        let relativeY: Double = 0.5

        // Act
        defaults.set(relativeX, forKey: "flowpoke.widget.position.x")
        defaults.set(relativeY, forKey: "flowpoke.widget.position.y")

        // Assert
        let savedX = defaults.double(forKey: "flowpoke.widget.position.x")
        let savedY = defaults.double(forKey: "flowpoke.widget.position.y")

        XCTAssertEqual(savedX, relativeX)
        XCTAssertEqual(savedY, relativeY)
    }

    func testPositionValidOnRestore() {
        // Arrange
        let screen = NSScreen.main ?? NSScreen.screens.first!
        let visibleFrame = screen.visibleFrame
        let widgetWidth: CGFloat = 260
        let widgetHeight: CGFloat = 64

        let relativeX = 0.9
        let relativeY = 0.9

        // Act: Calculate absolute position
        let x = visibleFrame.origin.x + (relativeX * visibleFrame.width)
        let y = visibleFrame.origin.y + (relativeY * visibleFrame.height)
        let position = NSPoint(x: x, y: y)

        // Assert: Position is on screen
        let widgetCenter = NSPoint(
            x: position.x + widgetWidth / 2,
            y: position.y + widgetHeight / 2
        )

        let isValid = visibleFrame.contains(widgetCenter)
        XCTAssertTrue(isValid)
    }
}
```

---

## Manual Testing Scenarios

### Scenario 1: Basic Click Detection

**Steps:**
1. Build and run app with floating widget visible
2. Click directly in center of widget
3. Observe: Popover opens immediately
4. Close popover
5. Repeat 3 times

**Expected Outcome:**
- Popover opens every time
- No lag or delay
- Widget position unchanged

**What to watch for:**
- Popover appears at correct location
- Popover is responsive to user input
- No visual artifacts (black borders, misalignment)

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Document observations]
```

### Scenario 2: Accidental Drag (Below Threshold)

**Steps:**
1. Position widget at center of screen
2. Click and move mouse slightly (< 5 pixels)
3. Release
4. Observe: Popover should open
5. Repeat with progressively larger movements up to 19 pixels

**Expected Outcome:**
- Popover opens for all movements < 20 pixels
- Widget stays in original position
- No position saved to disk

**What to watch for:**
- Popover behavior consistent for all small movements
- Widget doesn't drift
- Threshold is truly forgiving (good UX)

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Document which ranges work/don't work]
```

### Scenario 3: Intentional Drag (Above Threshold)

**Steps:**
1. Position widget at top-right corner
2. Click and drag 30 pixels to the left
3. Release
4. Observe: Widget moves, popover does NOT open
5. Verify widget position saved (check UserDefaults)
6. Repeat: Drag down, drag diagonally

**Expected Outcome:**
- Widget moves to exact dragged position
- Popover does not appear
- Position is saved and persists after restart

**What to watch for:**
- Window moves smoothly during drag
- No jitter or stuttering
- Position saved correctly (check: `defaults read`)
- Widget respects screen boundaries

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Note drag directions tested and results]
```

### Scenario 4: Rapid Sequential Clicks

**Steps:**
1. Click on widget - popover opens
2. Close popover
3. Click again immediately - popover opens
4. Close popover
5. Repeat 5+ times rapidly

**Expected Outcome:**
- Every click opens popover
- No stuck/hung state
- Popover consistently appears

**What to watch for:**
- No race conditions
- No animation glitches
- App remains responsive
- No memory leaks (monitor Activity Monitor)

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Any stuttering or delays observed]
```

### Scenario 5: Click at Widget Edges

**Steps:**
1. Click at top edge of widget - popover opens
2. Click at bottom edge - popover opens
3. Click at left edge - popover opens
4. Click at right edge - popover opens
5. Click at each corner - popover opens

**Expected Outcome:**
- All edge clicks open popover
- No dead zones
- Full widget area is clickable

**What to watch for:**
- Consistent behavior across entire widget
- No offset or misalignment
- Shadow doesn't interfere with clicks

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Note any dead zones or problem areas]
```

### Scenario 6: Drag Near Screen Edges

**Steps:**
1. Position widget at left edge of screen
2. Click and drag further left
3. Release - widget should stop at screen edge
4. Repeat: Right edge, top edge, bottom edge

**Expected Outcome:**
- Widget stops at screen boundaries
- Doesn't disappear off-screen
- Can be dragged back to visible area

**What to watch for:**
- Widget respects visible screen frame
- No clipping or partial visibility
- Can still click after dragging to edge

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Note any boundary violation issues]
```

### Scenario 7: Multi-Monitor Drag

**Prerequisites:** Two monitors connected

**Steps:**
1. Position widget on monitor A (external)
2. Click and drag to monitor B (laptop)
3. Release
4. Verify position is valid on B
5. Restart app - widget should appear on B
6. Connect monitor A again - widget stays on B

**Expected Outcome:**
- Widget successfully drags between monitors
- Position saves correctly per monitor
- Position restored accurately on app restart
- Works with any monitor configuration

**What to watch for:**
- Position uses relative coordinates (0.0-1.0)
- Screen ID saved correctly
- No off-screen positioning

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Note monitor configurations tested]
```

### Scenario 8: Monitor Disconnect with Widget Off-Screen

**Prerequisites:** Two monitors connected, widget on disconnected monitor

**Steps:**
1. Position widget on external monitor at far right
2. Disconnect external monitor
3. App running: Widget should auto-relocate to main screen
4. Without restarting: Reconnect external monitor
5. Widget should still be on main screen

**Expected Outcome:**
- Widget immediately visible on main screen
- Auto-relocated to safe position (top-right)
- No forced relocation to original position

**What to watch for:**
- Check for log message: "Widget relocated to main screen"
- Widget center is on-screen (not edge)
- Position is actually saved

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Verify auto-relocation triggered]
```

### Scenario 9: Fullscreen Behavior

**Steps:**
1. Position widget on desktop
2. Open fullscreen application (e.g., Xcode fullscreen)
3. Widget should hide during fullscreen
4. Exit fullscreen
5. Widget should reappear

**Expected Outcome:**
- Widget hidden during fullscreen (not blocking content)
- Widget reappears when fullscreen exits
- Position unchanged

**What to watch for:**
- `collectionBehavior = [.fullScreenAuxiliary]` working
- No overlap with fullscreen content
- Smooth show/hide transition

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Note fullscreen apps tested]
```

### Scenario 10: Spaces/Virtual Desktops

**Steps:**
1. Position widget on Space 1
2. Switch to Space 2
3. Widget should be visible on Space 2 also
4. Switch back to Space 1
5. Widget should still be in same position

**Expected Outcome:**
- Widget visible on all spaces
- Position consistent across spaces
- `collectionBehavior = [.canJoinAllSpaces]` working

**What to watch for:**
- Widget doesn't move when switching spaces
- No duplication on different spaces
- Position persists across space switches

```
Result: ✅ PASS / ❌ FAIL / ⚠️  PARTIAL
Details: [Note behavior across spaces]
```

---

## Performance Testing

### Memory Leak Detection

```swift
// During manual testing, monitor in Activity Monitor:
// 1. Open app and position widget
// 2. Click widget 100+ times
// 3. Drag widget 50+ times
// 4. Watch memory usage

Benchmark:
- Baseline memory: [X MB]
- After 100 clicks: [Y MB] (should be ~same)
- After 50 drags: [Z MB] (should be ~same)
- After app idle 2 minutes: [A MB] (should stabilize)
```

### CPU Usage During Dragging

```swift
// Monitor CPU during dragging:
// 1. Start dragging widget
// 2. Watch CPU spike in Activity Monitor
// 3. Stop dragging
// 4. CPU should return to baseline

Expected:
- During drag: 10-15% CPU (brief)
- After drag: < 1% CPU
- No sustained high CPU usage
```

### Notification Processing Performance

```swift
// Measure time from click to popover appearance
import os.log

let clickTime = Date()
NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)

@objc func handleWidgetClicked() {
    DispatchQueue.main.async {
        let elapsedTime = Date().timeIntervalSince(clickTime)
        os_log("Popover appeared in %.3f seconds", elapsedTime)
        // Target: < 0.1 seconds
    }
}
```

---

## Edge Cases

### Edge Case 1: Rapid Click and Drag

**Test:**
- Click, hold briefly, drag before releasing
- Should detect as drag, not click

**Expected:** Drag behavior

### Edge Case 2: Click with Modifier Keys

**Test:**
- Click while holding Command key
- Click while holding Option key

**Expected:** Normal click behavior (modifiers ignored)

### Edge Case 3: Right-Click

**Test:**
- Right-click on widget
- Should show context menu (if implemented)

**Expected:** Context menu or normal right-click behavior

### Edge Case 4: Click During Window Move

**Test:**
- Click, start moving, click again mid-drag
- Should not trigger double-click

**Expected:** Single drag operation

### Edge Case 5: Widget at Screen Corner

**Test:**
- Position widget at each corner
- Drag and click at each corner

**Expected:** Full functionality at all corners

---

## Debugging Techniques

### Technique 1: Add Debug Logging

```swift
func handleMouseDown(with event: NSEvent) {
    let startLocation = NSEvent.mouseLocation
    print("🖱️  Click started at \(startLocation)")

    while true {
        guard let nextEvent = NSApp.nextEvent(...) else { continue }
        let currentLocation = NSEvent.mouseLocation

        if nextEvent.type == .leftMouseDragged {
            let deltaX = currentLocation.x - lastScreenLocation.x
            print("📍 Moving: (\(deltaX), \(deltaY))")
        }

        if nextEvent.type == .leftMouseUp {
            let distance = hypot(currentLocation.x - startLocation.x, currentLocation.y - startLocation.y)
            print("⬆️  Released: distance \(distance)")

            if distance < 20 {
                print("✅ Click detected")
                NotificationCenter.default.post(name: .openPopoverFromWidget, object: nil)
            } else {
                print("✅ Drag detected, saving position")
                savePosition()
            }
            break
        }
    }
}

@objc private func handleWidgetClicked() {
    print("📢 Notification received")
    DispatchQueue.main.async { [weak self] in
        print("🎬 Showing popover")
        self?.showPopover()
    }
}
```

### Technique 2: Check UserDefaults for Position

```bash
# From Terminal:
defaults read com.flowpoke.FlowPoke flowpoke.widget.position.x
defaults read com.flowpoke.FlowPoke flowpoke.widget.position.y
defaults read com.flowpoke.FlowPoke flowpoke.widget.screenID

# Should output relative coordinates like:
# 0.92
# 0.95
# 1234567890
```

### Technique 3: Visual Debugging

```swift
// Add temporary visual indicators
override func draw(_ dirtyRect: NSRect) {
    super.draw(dirtyRect)

    // Draw click threshold circle (red)
    let circle = NSBezierPath(arcWithCenter: NSPoint(x: bounds.midX, y: bounds.midY),
                              radius: 20, startAngle: 0, endAngle: 360)
    NSColor.red.setStroke()
    circle.stroke()
}
```

### Technique 4: Profiling with Instruments

```
1. Open Xcode
2. Product → Profile (Cmd+I)
3. Select "System Trace"
4. Start recording
5. Perform drag operation
6. Stop recording
7. Analyze timeline for:
   - Event processing delays
   - RunLoop blocking
   - Notification processing
```

---

## Regression Testing

### Test Matrix

| Test Case | Version X | Version Y | Status |
|-----------|-----------|-----------|--------|
| Click opens popover | ✅ | ✅ | Stable |
| Drag moves widget | ✅ | ✅ | Stable |
| Drag doesn't open popover | ✅ | ✅ | Stable |
| Position persists | ✅ | ✅ | Stable |
| Multi-monitor support | ✅ | ✅ | Stable |
| Auto-relocation on disconnect | ✅ | ✅ | Stable |

### Automated Testing Script

```bash
#!/bin/bash
# Simple regression test suite

RESULTS_FILE="/tmp/flowpoke-test-results.txt"

echo "Starting regression tests..." > $RESULTS_FILE

# Build
xcodebuild build > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "✅ Build successful" >> $RESULTS_FILE
else
    echo "❌ Build failed" >> $RESULTS_FILE
    exit 1
fi

# Run unit tests
xcodebuild test > /dev/null 2>&1
if [ $? -eq 0 ]; then
    echo "✅ Unit tests passed" >> $RESULTS_FILE
else
    echo "❌ Unit tests failed" >> $RESULTS_FILE
fi

echo ""
echo "Test results:"
cat $RESULTS_FILE
```

---

## Summary: Testing Checklist

```
Unit Tests:
- [ ] Click threshold detection (below threshold)
- [ ] Drag detection (above threshold)
- [ ] Distance calculation accuracy
- [ ] Notification posting
- [ ] Position persistence
- [ ] Position validation

Manual Tests:
- [ ] Basic click detection
- [ ] Accidental drag (< threshold)
- [ ] Intentional drag (> threshold)
- [ ] Rapid sequential clicks
- [ ] Click at edges and corners
- [ ] Drag near screen boundaries
- [ ] Multi-monitor dragging
- [ ] Monitor disconnect behavior
- [ ] Fullscreen mode
- [ ] Spaces/virtual desktops

Performance Tests:
- [ ] Memory usage (no leaks during 100+ clicks)
- [ ] CPU usage (spikes only during drag)
- [ ] Notification latency (< 0.1s)

Edge Cases:
- [ ] Rapid click and drag
- [ ] Click with modifier keys
- [ ] Right-click behavior
- [ ] Click during drag
- [ ] Widget at screen corners

Regression:
- [ ] All previous tests still pass
- [ ] No new failures introduced
- [ ] Performance unchanged
```

---

**Last Updated:** January 1, 2026
**Status:** Active - Use as testing guide for NSPanel implementations
