# Testing Recommendations: macOS Floating Widget Apps

**Based on:** Flowpoke development and testing (December 2025)
**Applies to:** NSPanel-based floating widgets, alerts, and desktop companions
**Goal:** Prevent common issues before release

---

## Testing Philosophy

### High Priority (users will notice)
- Position persistence across relaunches
- Window positioning on multiple monitors
- Alert display and escalation timing
- User actions (buttons, clicks, drags)
- macOS version compatibility

### Medium Priority (edge cases, UX)
- Performance on large datasets
- Memory usage over time
- Accessibility keyboard navigation
- Dark mode / light mode
- Window behavior in fullscreen

### Low Priority (nice to have)
- Animations smoothness
- Theming system completeness
- Data export formatting

---

## Manual Testing By Feature

### 1. Widget Position Persistence
- [ ] Build and run in Xcode
- [ ] Drag widget to new position
- [ ] Quit app (Cmd+Q)
- [ ] Relaunch app
- [ ] Widget should appear in same position

### 2. Multi-Monitor Support
- [ ] Place widget on external monitor
- [ ] Disconnect external monitor
- [ ] Relaunch app
- [ ] Widget should appear on primary (not off-screen)

### 3. Alert System
- [ ] Open distraction app
- [ ] Alert appears within 1 second
- [ ] Wait 15s (or configured delay)
- [ ] Alert escalates (color change, scale up)
- [ ] Click "Back to Work" - switches to last productive app
- [ ] Click "Take break" - dismisses alert for configured duration

### 4. Widget Display
- [ ] Timer shows correct time for today
- [ ] Current app name displays correctly
- [ ] Progress ring updates with current activity
- [ ] Click to expand/collapse works

### 5. Settings Persistence
- [ ] Change alert timing in settings
- [ ] Quit and relaunch app
- [ ] Settings should persist

### 6. Fullscreen and Edge Cases
- [ ] Open fullscreen app (game, presentation)
- [ ] Widget should hide automatically
- [ ] Exit fullscreen
- [ ] Widget reappears
- [ ] No crashes in Console

---

## Automated Testing

### Unit Test: Position Persistence
```swift
func testSavePositionAsRelativeCoordinates() {
    let panel = FloatingPanel(contentView: NSView())
    let screen = NSScreen.main!

    let x = screen.visibleFrame.origin.x + (0.25 * screen.visibleFrame.width)
    let y = screen.visibleFrame.origin.y + (0.75 * screen.visibleFrame.height)
    panel.setFrameOrigin(NSPoint(x: x, y: y))
    panel.savePosition()

    let savedX = UserDefaults.standard.double(forKey: "position.x")
    let savedY = UserDefaults.standard.double(forKey: "position.y")

    XCTAssertEqual(savedX, 0.25, accuracy: 0.01)
    XCTAssertEqual(savedY, 0.75, accuracy: 0.01)
}
```

### Unit Test: Alert Escalation
```swift
func testAlertEscalation() {
    let controller = AlertController()
    controller.didSwitchToDistractionApp("Twitter")

    XCTAssertEqual(controller.currentLevel, .first)

    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
        XCTAssertEqual(controller.currentLevel, .second)
    }
}
```

---

## Performance Baselines

### Memory
- Idle: 45-55 MB
- During session: 50-60 MB
- After 8 hours: < 80 MB
- Max: 100 MB

### CPU
- Idle: < 2%
- During session: < 5%
- Dashboard open: < 10%

### UI Responsiveness
- Drag: 60 fps
- Expand/collapse: 300ms animation
- Alert display: < 500ms
- Dashboard scroll: 60 fps

---

## Common Issues to Test For

| Issue | Cause | Test |
|-------|-------|------|
| Widget off-screen after disconnect | Absolute coordinates | Disconnect external monitor |
| Alert behind fullscreen window | Wrong window level | Open fullscreen browser |
| Multiple alerts at once | Not checking visibility | Rapid app switches |
| Back to Work wrong app | Not tracking last productive app | Switch apps, click button |
| Celebration multiple times/day | Date comparison wrong | Reach goal, check date storage |
| Excessive CPU usage | Polling instead of events | Monitor Activity Monitor |

---

## Pre-Launch Checklist

- [ ] All manual tests passing
- [ ] Unit tests > 80% coverage
- [ ] No crashes in crash logs
- [ ] Performance within baseline
- [ ] Accessibility passes
- [ ] Dark mode verified
- [ ] Multi-monitor tested
- [ ] Code reviewed
- [ ] Release notes written

---

*For full testing guide with detailed scenarios, see PREVENTION_STRATEGY_INDEX.md*
