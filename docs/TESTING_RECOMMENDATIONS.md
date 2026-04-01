# Testing Recommendations: macOS Floating Widget Apps

**Based on:** Flowpoke development and testing (December 2025)
**Applies to:** NSPanel-based floating widgets, alerts, and desktop companions
**Goal:** Prevent common issues before release

---

## Testing Philosophy

### What to Test Thoroughly

**HIGH PRIORITY (users will notice):**
- Position persistence across relaunches
- Window positioning on multiple monitors
- Alert display and escalation timing
- User actions (buttons, clicks, drags)
- macOS version compatibility

**MEDIUM PRIORITY (edge cases, user experience):**
- Performance on large datasets
- Memory usage over time
- Accessibility keyboard navigation
- Dark mode / light mode
- Window behavior in fullscreen

**LOW PRIORITY (nice to have):**
- Animations smoothness
- Theming system completeness
- Data export formatting

### What NOT to Test (Overkill)

❌ **Unit test every method** - Focus on business logic
❌ **Screenshot tests for every screen** - Too brittle
❌ **Test macOS 10.13 and older** - Not worth it
❌ **Performance on 10-year-old hardware** - Set reasonable baseline

---

## Manual Testing Guide

### Test Environment Setup

#### Xcode Launch Configuration

```
Product → Scheme → Edit Scheme
  Build:
    ✓ All targets

Run:
  Info:
    Executable: Flowpoke
    Debug executable: ✓
  Pre-actions:
    None (or reset database if needed)
  Post-actions:
    None
  Options:
    ✓ Show environment variables
    ✓ Allow debugging of dylib versions
  Diagnostics:
    ✓ Malloc stack logging
    ✓ MallocStackLogging = 1
```

#### Database Reset (if needed)

```bash
# Clear app data between test runs
rm -rf ~/Library/Application\ Support/Flowpoke/
rm -rf ~/Library/Caches/Flowpoke/
rm -rf ~/Library/Preferences/com.flowpoke.FlowPoke.plist
```

### Pre-Test Checklist

Before each test session:

- [ ] Xcode clean build (`Cmd+Shift+K`)
- [ ] Database cleared (if testing fresh install)
- [ ] No other apps launching at login
- [ ] Network connected (if using cloud features)
- [ ] Accessibility APIs enabled (if monitoring apps)

---

## Test Scenarios

### 1. Basic Widget Functionality

#### Test: Widget Appears and Moves

**Steps:**
1. Build and run in Xcode
2. Observe widget appears in top-right corner
3. Click and drag widget to new position (left side of screen)
4. Click away (on desktop)
5. Quit app (Cmd+Q)
6. Relaunch app
7. Widget should appear in left position

**Expected:**
- Widget visible within 2 seconds of app launch
- Drag is smooth and responsive
- Position persists exactly where you left it

**Failure Modes:**
- Widget appears off-screen (multi-monitor bug)
- Position resets to default (persistence bug)
- Jerky dragging (performance issue)
- Widget blocks fullscreen apps (collection behavior issue)

#### Test: Click to Expand/Collapse

**Steps:**
1. Widget is showing collapsed view (timer + app name)
2. Click on widget
3. Should expand to show dashboard
4. Click again
5. Should collapse back

**Expected:**
- Smooth spring animation
- Dashboard fully visible and scrollable
- Collapse animation smooth

**Failure Modes:**
- Stiff or slow animation
- Dashboard content gets cut off
- Can't click buttons in dashboard

---

### 2. Multi-Monitor Testing

#### Test: Position Persistence on External Monitor

**Required:** Laptop + external monitor (or second display)

**Steps:**
1. Launch app
2. Drag widget to external monitor, position bottom-right
3. Quit app
4. Disconnect external monitor
5. Relaunch app
6. Widget should appear on primary monitor (not off-screen)

**Expected:**
- Widget relocates intelligently
- Doesn't appear off-screen
- Can see and interact with it

**Failure Modes:**
- Widget off-screen, invisible
- Widget on primary but in bad position
- App crashes on monitor disconnect

#### Test: Position Persists Across Monitor Changes

**Steps:**
1. Place widget at bottom-right of external monitor
2. Quit app
3. Disconnect external monitor
4. Relaunch (widget moves to primary)
5. Reconnect external monitor
6. Quit app
7. Relaunch
8. Widget should NOT jump back to external monitor (it relocated once)

**Expected:**
- Intelligent persistence (remembers relative position)
- Doesn't thrash between monitors

#### Test: Relative Positioning Works Across Resolutions

**Steps (if multiple monitors same size):**
1. Place widget at 20% from left, 80% from top
2. Quit app, relaunch
3. Should appear at same relative position
4. Works if you have monitors with different resolutions

**Expected:**
- Position scales with monitor dimensions
- Looks equally positioned on different size displays

---

### 3. Alert System Testing

#### Test: First Alert Appears Immediately

**Steps:**
1. App running, collapsed widget visible
2. Start focus session with "Deep Work" (allows Claude, Xcode, Warp)
3. Open "Twitter" or other distraction app
4. Check timer

**Expected:**
- Alert appears within 1 second
- Shows "Twitter" app name
- Shows "0s on this app"
- Has "Back to Work" and "5m break" buttons
- Alert positioned at top center

**Failure Modes:**
- Alert doesn't appear
- Wrong app name shown
- Buttons unresponsive
- Alert off-screen or positioned badly
- Alert blocks other windows

#### Test: Escalation to Alert 2

**Config:** Alert 2 delay = 15 seconds (change in settings for this test)

**Steps:**
1. Start above test with "Twitter" open
2. Look at first alert (subtle, opacity 0.95)
3. Wait 15 seconds without touching anything
4. Observe alert changes

**Expected:**
- Alert becomes slightly more opaque (0.98)
- Alert scales up slightly (1.02x)
- Color intensifies (orange → brighter orange)
- Still shows correct duration

**Failure Modes:**
- No visual change
- Alert dismissed unexpectedly
- Timer stops updating
- New alert appears instead of updating

#### Test: Escalation to Alert 3

**Config:** Alert 3 delay = 30 seconds (change in settings)

**Steps:**
1. Continue from Alert 2 test
2. Don't take action
3. Wait another 30 seconds
4. Observe alert changes

**Expected:**
- Alert becomes fully opaque (1.0)
- Alert scales larger (1.05x)
- Color turns red
- Still shows correct duration
- More persistent visual appearance

#### Test: "Back to Work" Action

**Steps:**
1. From any alert state
2. Click "Back to Work" button
3. Observe window focus

**Expected:**
- Alert disappears
- Switches to last productive app (Xcode, Claude, etc.)
- Focus session continues counting
- If you re-open distraction app, first alert appears (not alert 3)

**Failure Modes:**
- Alert doesn't close
- Doesn't switch window
- Switches to wrong app
- Escalation state not reset

#### Test: "Take Break" Action

**Config:** Break duration = 5 minutes (for testing, change in settings)

**Steps:**
1. From any alert state
2. Click "5m break" button
3. Alert closes
4. Open distraction app immediately
5. No alert should appear
6. Wait 5 minutes (in real time or simulate)
7. Open distraction app again
8. First alert should appear

**Expected:**
- Break timer respected (no alerts during)
- Escalation resets after break
- Timer is accurate

**Failure Modes:**
- Alert appears during break
- Alerts still escalate during break
- Break timer doesn't expire

---

### 4. Widget Display Testing

#### Test: Collapsed Widget Shows Correct Information

**Steps:**
1. Run app for 5 minutes focusing
2. Open distraction app for 1 minute
3. Return to focused work
4. Look at collapsed widget (not dashboard)

**Expected:**
- Timer shows: 5-6 minutes (total focused time today)
- App shows: "Xcode" or whatever currently focused
- Status indicator: Green dot (productive) or orange (distracted)
- Progress ring: Purple color, less than full

**Failure Modes:**
- Timer incorrect (off by minutes)
- App name is wrong
- Status indicator wrong color
- Timer doesn't update

#### Test: Dashboard Updates in Real-Time

**Steps:**
1. Expand widget to dashboard
2. Note time for "Xcode"
3. Wait 30 seconds without switching apps
4. Observe dashboard

**Expected:**
- Time increments for current app
- Display updates without lag
- Progress ring in widget updates
- Goal progress bar updates

**Failure Modes:**
- Time doesn't update
- Shows old data
- Displays glitchy or jumpy

#### Test: Dashboard Displays All Today's Apps

**Steps:**
1. Use multiple apps over 2-3 hours
2. Switch between: Xcode, Discord, Slack, Claude, Finder, etc.
3. Expand widget dashboard
4. Scroll list of apps

**Expected:**
- All apps appear in list
- Sorted by time (most to least)
- Time bars show relative duration
- No duplicate entries
- List scrollable if more than fit

**Failure Modes:**
- App missing from list
- Incorrect sorting
- Time bars wrong length
- Duplicate app entries

---

### 5. Settings and Persistence Testing

#### Test: Alert Timing Settings Persist

**Steps:**
1. Go to Settings
2. Change "Alert 2 Delay" to 45 seconds
3. Close settings
4. Quit app completely
5. Relaunch app
6. Go to Settings
7. Check Alert 2 Delay

**Expected:**
- Shows 45 seconds (saved correctly)

#### Test: Goal Settings Change Widget Display

**Steps:**
1. Settings → General
2. Change "Daily Goal" to 2 hours (120 minutes)
3. Close settings
4. Look at progress ring in widget

**Expected:**
- Progress ring changes (now needs 120 min instead of 240)
- If you had 60 minutes, ring is now 50% full

**Failure Modes:**
- Setting not saved
- Widget display doesn't update
- Ring calculation wrong

#### Test: Daily Goal Celebration

**Config:** Set daily goal to 10 minutes for testing

**Steps:**
1. Start using app, do focused work
2. Watch progress ring
3. When you reach 10 minutes, you should see celebration
4. Confetti animation or visual effect
5. Quit and relaunch app
6. Do more work (now at 15 minutes)
7. Should NOT see celebration again today

**Expected:**
- Celebration triggers when goal first reached
- Only once per day (even if more work done)
- Animation is visible but not annoying

**Failure Modes:**
- No celebration
- Celebration triggers multiple times
- Celebration persists after restart
- Animation lags

---

### 6. Fullscreen and Edge Case Testing

#### Test: Widget Hidden During Fullscreen Apps

**Steps:**
1. App running, widget visible
2. Open fullscreen app (Keynote presentation, game, etc.)
3. Widget should disappear
4. Exit fullscreen
5. Widget should reappear

**Expected:**
- Widget hidden automatically during fullscreen
- Reappears when you exit fullscreen
- No errors in console

**Failure Modes:**
- Widget stays on top of fullscreen app (annoying)
- Widget doesn't reappear after fullscreen
- App crashes

#### Test: Widget Visible in All Spaces

**macOS Feature:** Mission Control with multiple spaces/desktops

**Steps:**
1. Widget visible in Space 1
2. Open Mission Control
3. Create a new space (Space 2)
4. Go to Space 2
5. Widget should be visible here too

**Expected:**
- Widget appears in all spaces
- Position consistent across spaces

**Failure Modes:**
- Widget only in Space 1
- Position different per space
- Widget duplicates in different spaces

#### Test: App Monitoring Handles Crashes Gracefully

**Steps (advanced):**
1. App running
2. Force kill a monitored app (from Activity Monitor)
3. Activity Monitor shows killed app briefly
4. Flowpoke should handle this gracefully

**Expected:**
- No crash or exception
- Time continues tracking
- No zombie processes

**Failure Modes:**
- Flowpoke crashes
- Monitoring stops
- Database gets corrupted

---

### 7. Performance Testing

#### Test: Large Activity History Doesn't Slow UI

**Steps:**
1. Use app for 2+ weeks to accumulate activities
2. Or: Create test database with 1000s of activities
3. Expand widget to dashboard
4. Scroll through app list
5. Collapse and expand

**Expected:**
- All interactions responsive (< 16ms latency)
- Scrolling smooth (60fps)
- No "spinning beach ball"
- Memory stays under 100MB

**Measurement:**
```
Open Activity Monitor:
- Monitor CPU usage while scrolling (should be < 10%)
- Watch Memory tab (should stay below 100MB)
- Note any stutters or pauses
```

**Failure Modes:**
- Dashboard slow to load
- Scrolling jerky
- Memory keeps growing
- CPU spike when opening dashboard

#### Test: Memory Leak Detection (Advanced)

**Steps (if familiar with Xcode Instruments):**
1. Product → Profile (in Xcode)
2. Select "Leaks" instrument
3. Run app normally for 5 minutes
4. Switch between apps several times
5. Expand/collapse widget 10 times
6. Stop recording
7. Check Memory graph and Leaks timeline

**Expected:**
- Memory increases slightly then stabilizes
- No red "Leak" warnings
- Leaks count stays at 0

**Failure Modes:**
- Red leaks reported
- Memory grows unbounded
- References not released

---

## Automated Testing

### Unit Tests: Position Persistence

```swift
import XCTest

class FloatingPanelTests: XCTestCase {

    override func setUp() {
        super.setUp()
        // Clear UserDefaults before each test
        UserDefaults.standard.removeObject(forKey: "position.x")
        UserDefaults.standard.removeObject(forKey: "position.y")
        UserDefaults.standard.removeObject(forKey: "screenID")
    }

    func testSavePositionAsRelativeCoordinates() {
        let panel = FloatingPanel(contentView: NSView())
        let screen = NSScreen.main!

        // Position panel at 25%, 75% of screen
        let x = screen.visibleFrame.origin.x + (0.25 * screen.visibleFrame.width)
        let y = screen.visibleFrame.origin.y + (0.75 * screen.visibleFrame.height)
        panel.setFrameOrigin(NSPoint(x: x, y: y))

        // Save position
        panel.savePosition()

        // Verify relative coordinates were saved
        let savedX = UserDefaults.standard.double(forKey: "position.x")
        let savedY = UserDefaults.standard.double(forKey: "position.y")

        XCTAssertEqual(savedX, 0.25, accuracy: 0.01)
        XCTAssertEqual(savedY, 0.75, accuracy: 0.01)
    }

    func testRestorePositionFromRelativeCoordinates() {
        // Save relative position
        UserDefaults.standard.set(0.3, forKey: "position.x")
        UserDefaults.standard.set(0.5, forKey: "position.y")

        let panel = FloatingPanel(contentView: NSView())
        let screen = NSScreen.main!

        let expectedX = screen.visibleFrame.origin.x + (0.3 * screen.visibleFrame.width)
        let expectedY = screen.visibleFrame.origin.y + (0.5 * screen.visibleFrame.height)

        let actualOrigin = panel.frame.origin

        XCTAssertEqual(actualOrigin.x, expectedX, accuracy: 1.0)
        XCTAssertEqual(actualOrigin.y, expectedY, accuracy: 1.0)
    }

    func testPositionValidationOnScreenChange() {
        let panel = FloatingPanel(contentView: NSView())
        let screen = NSScreen.main!

        // Position off-screen (invalid)
        let offScreenX = screen.visibleFrame.maxX + 500
        let offScreenY = screen.visibleFrame.maxY + 500
        panel.setFrameOrigin(NSPoint(x: offScreenX, y: offScreenY))

        // Trigger screen change handling
        panel.screenDidChange()

        // Panel should have been repositioned
        let newOrigin = panel.frame.origin
        let isOnScreen = screen.visibleFrame.contains(newOrigin)

        XCTAssertTrue(isOnScreen, "Panel should be repositioned to visible screen")
    }
}
```

### Unit Tests: Alert Escalation

```swift
class AlertControllerTests: XCTestCase {

    var controller: AlertController!

    override func setUp() {
        super.setUp()
        controller = AlertController()
    }

    func testFirstAlertAppearsImmediately() {
        let expectation = XCTestExpectation(description: "First alert shown")

        controller.didSwitchToDistractionApp("Twitter")

        XCTAssertEqual(controller.currentLevel, .first)
        XCTAssertTrue(controller.isVisible)

        expectation.fulfill()
        wait(for: [expectation], timeout: 1.0)
    }

    func testSecondAlertAfterDelay() {
        @AppStorage("alert2DelaySeconds") var alert2Delay: Int = 1  // 1 second for testing

        let expectation = XCTestExpectation(description: "Second alert shown")

        controller.didSwitchToDistractionApp("Twitter")
        XCTAssertEqual(controller.currentLevel, .first)

        // Wait for second alert
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            XCTAssertEqual(self.controller.currentLevel, .second)
            expectation.fulfill()
        }

        wait(for: [expectation], timeout: 2.0)
    }

    func testReturnToWorkResetsEscalation() {
        controller.didSwitchToDistractionApp("Twitter")
        // Simulate some time passing...
        controller.currentLevel = .second

        controller.didReturnToProductiveApp()

        XCTAssertEqual(controller.currentLevel, .first)
        XCTAssertFalse(controller.isVisible)
    }
}
```

### UI Testing (if time permits)

```swift
class FloatingWidgetUITests: XCTestCase {

    func testExpandAndCollapseWidget() {
        let app = XCUIApplication()
        app.launch()

        let widget = app.windows["floating-widget"]
        XCTAssertTrue(widget.exists)

        // Collapsed state
        let timer = widget.staticTexts.containing(NSPredicate(format: "value CONTAINS '0:00'"))
        XCTAssertEqual(timer.count, 1)

        // Click to expand
        widget.click()
        let dashboard = widget.scrollViews["dashboard"]
        XCTAssertTrue(dashboard.waitForExistence(timeout: 1))

        // Click to collapse
        widget.click()
        XCTAssertFalse(dashboard.exists)
    }
}
```

---

## Performance Baseline

### Before First Release

Establish these measurements:

```markdown
## Performance Baseline (macOS 14, M1 Mac, Sonoma)

### Memory
- Idle (no focus session): 45-55 MB
- During focus session: 50-60 MB
- After 8 hours use: < 80 MB
- Max acceptable: 100 MB

### CPU
- Idle: < 2%
- During focus session: < 5%
- Dashboard open: < 10%
- Should not exceed: 15%

### UI Responsiveness
- Widget drag: 60 fps (< 16ms per frame)
- Expand/collapse: 300ms animation
- Alert display: < 500ms
- Dashboard scroll: 60 fps

### Startup
- Cold launch: < 3 seconds
- Warm launch: < 1 second

### Database
- Activity query (1000+ activities): < 100ms
- Dashboard load: < 200ms
- Insert activity: < 10ms

### Power Consumption
- Idle: < 5% CPU average
- Should not affect battery life noticeably
```

---

## Known Issues to Test For

### Common Failures in Floating Widget Apps

**Issue:** Widget position resets on every launch
- **Cause:** Not saving position in mouseUp (drag end)
- **Test:** Drag widget, check UserDefaults immediately after

**Issue:** Alert appears behind other windows
- **Cause:** Window level wrong (.floating instead of .statusBar for alerts)
- **Test:** Have fullscreen browser, trigger distraction alert

**Issue:** Widget off-screen after monitor disconnect
- **Cause:** Absolute coordinates instead of relative
- **Test:** Disconnect external monitor scenario

**Issue:** Multiple alerts appear at once
- **Cause:** Not checking if alert already visible
- **Test:** Rapid app switches

**Issue:** "Back to Work" doesn't switch windows
- **Cause:** Not tracking previous productive app
- **Test:** Check lastProductiveAppID is being set

**Issue:** Celebration shows multiple times per day
- **Cause:** Comparing dates incorrectly
- **Test:** Check celebrationDate is stored by date string, not timestamp

**Issue:** App uses excessive CPU
- **Cause:** Polling in tight loop instead of event-driven
- **Test:** Watch Activity Monitor while using

**Issue:** Database corrupts on app crash
- **Cause:** No transaction management
- **Test:** Force quit app during activity write

---

## Test Reporting Template

### Test Run Report

```markdown
# Flowpoke v2.0 Test Run - [Date]

**Tester:** [Name]
**Environment:** macOS 14.2, M1 MacBook Pro, 2x monitors
**Focus:** Alert escalation and multi-monitor

## Test Results

| Test | Expected | Actual | Status | Notes |
|------|----------|--------|--------|-------|
| First alert immediate | Alert < 1s | Alert ~200ms | PASS | Very responsive |
| Alert escalation 15s | Update to level 2 | Didn't happen | FAIL | Timer not firing |
| Drag to secondary monitor | Saves position | Saved correctly | PASS | Position persistent |
| Back to Work button | Switches to Xcode | Switched to Slack | FAIL | Wrong app switch |

## Issues Found

1. **Critical:** Alert escalation timer not firing
   - Steps to reproduce: Wait 15s on distraction app
   - Impact: Alerts don't escalate as intended
   - Priority: MUST FIX before release

2. **Major:** "Back to Work" switches to wrong app
   - Steps: Open Xcode, switch to Discord, alert, click Back
   - Impact: User forced to manually switch back
   - Priority: Must fix

3. **Minor:** Widget slightly blurry at edge
   - Steps: Expand widget, look at edge of content
   - Impact: Visual polish only
   - Priority: Nice to have

## Performance Metrics

- Idle memory: 48 MB
- Dashboard load: 120ms
- Alert display: 350ms
- CPU during monitoring: 3%

## Recommendations

1. Fix alert escalation before release (critical)
2. Debug "Back to Work" app switching
3. Collect more data before fixing blurriness

## Sign-off

- [ ] Ready for release
- [ ] Needs fixes (listed above)
- [ ] Needs more testing
```

---

## Continuous Testing During Development

### Daily Checklist (While Building)

- [ ] App builds without errors
- [ ] Widget appears on launch
- [ ] Can drag widget
- [ ] Position persists after restart
- [ ] No crashes in console
- [ ] Memory stays reasonable

### Weekly Checklist (Sprint end)

- [ ] All platforms tested (Ventura, Sonoma, M1, Intel)
- [ ] All features tested in isolation
- [ ] Feature interactions tested
- [ ] Edge cases considered
- [ ] Known issues documented
- [ ] Performance acceptable

### Before Release Checklist

- [ ] All manual tests passing
- [ ] Unit tests > 80% coverage
- [ ] No crashes in crash logs
- [ ] Performance within baseline
- [ ] Accessibility passes (VoiceOver test)
- [ ] Dark mode verified
- [ ] Multiple monitor scenarios tested
- [ ] Code reviewed
- [ ] Release notes written

---

## Testing Tools and Resources

### macOS Built-ins

- **Activity Monitor** - CPU, memory profiling
- **Console** - View system and app logs
- **Instruments** (in Xcode) - Advanced profiling
- **Accessibility Inspector** - Verify AX behavior

### Xcode Features

- **Debugger** - Breakpoints, step through code
- **LLDB** console - Runtime inspection
- **Network Link Conditioner** - Simulate slow network (if applicable)
- **Simulator** - Test on different macOS versions

### Commands (Terminal)

```bash
# View app logs
log stream --predicate 'process == "Flowpoke"'

# Check memory usage
ps aux | grep Flowpoke

# Monitor CPU
top -l 1 | grep Flowpoke

# List running apps
lsappinfo list

# Get app bundle info
mdls /Applications/Flowpoke.app
```

---

## Summary: What Actually Matters

After Flowpoke's redesign, these are the tests that caught real bugs:

1. **Multi-monitor position persistence** - Found coordinate bug
2. **Alert escalation timing** - Found timer scheduling bug
3. **Widget drag and reposition** - Found persistence timing bug
4. **Long session memory usage** - Found timer leak
5. **Dark mode rendering** - Found contrast issue

Everything else (animations, colors, edge cases) worked fine with manual testing.

**Recommendation:** Spend 80% of testing effort on these 5 areas.

---

**Last Updated:** December 30, 2025
**Next Update:** After first month of user testing with real users
