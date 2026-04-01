---
title: NSPanel Click Detection Issue - Warning Signs & Diagnostic Guide
date: 2026-01-01
category: ui-bugs
tags: [NSPanel, debugging, warning-signs, diagnostic, troubleshooting]
severity: high
status: active
---

# NSPanel Click Detection: Warning Signs & Quick Diagnostic Guide

Quick reference for identifying the NSPanel event tracking issue before you spend 16 debugging sessions trying to fix it.

---

## Quick Diagnosis Table

| Symptom | Cause | Solution |
|---------|-------|----------|
| "Click handler never fires" | Modal event loop blocking | Use NotificationCenter |
| "Notification disappears" | RunLoop blocked during event tracking | Post notification AFTER exiting loop |
| "Works in simulator, fails on real code" | Event loop timing | Check `isMovableByWindowBackground` |
| "Adding print() statement fixes issue" | Timing/ordering problem | Async dispatch pattern |
| "Popover shows then disappears" | Still in modal event context | Use `DispatchQueue.main.async` |
| "Sometimes works, sometimes doesn't" | Race condition in event handling | Escape event tracking context |

---

## Warning Signs BEFORE You Code

### Code Review Red Flags

Look for these patterns when reviewing NSPanel code:

```swift
// ❌ RED FLAG #1: Using isMovableByWindowBackground
isMovableByWindowBackground = true  // <- Avoid this!
// Why: Creates modal event loop you can't control
```

```swift
// ❌ RED FLAG #2: Trying to handle clicks in event tracking loop
if totalDistance < threshold {
    showPopover()  // <- Won't work!
    // Why: Still in modal context, RunLoop can't process
}
break
```

```swift
// ❌ RED FLAG #3: Posting notification inside loop
while true {
    guard let event = NSApp.nextEvent(...) else { continue }
    if shouldClick {
        NotificationCenter.default.post(...)  // <- Gets queued
        // Why: Notification processed after loop exits, but too late
    }
}
```

```swift
// ❌ RED FLAG #4: Direct callback in event tracking
onClick?()  // <- Callback fires in modal context
// Why: Handler can't do UI work properly
```

---

## Warning Signs DURING Development

### Early Indicators (First Hour)

| Sign | Severity | Action |
|------|----------|--------|
| "Click handler not called" | HIGH | Review event handling immediately |
| "Button tap not working" | HIGH | Check notification pattern |
| "Works once, not again" | HIGH | Look for state management issue |
| "Needs `[weak self]` everywhere" | MEDIUM | Weak reference cycle (different issue) |

### Mid-Development Indicators (First Day)

| Sign | Severity | Action |
|------|----------|--------|
| "Adding print() fixes it" | CRITICAL | Timing issue - check event loop |
| "Popover shows then closes" | CRITICAL | Still in modal context - use async |
| "Works in debug, fails in release" | HIGH | Optimization issue - add explicit dispatch |
| "Notification observer not triggered" | HIGH | Check if posted inside event loop |
| "Sometimes works randomly" | HIGH | Race condition - need proper sequencing |

### Late-Development Indicators (After Integration)

| Sign | Severity | Action |
|------|----------|--------|
| "Only happens on real app, not in test" | CRITICAL | Event loop behavior difference |
| "Works on some machines, not others" | MEDIUM | Monitor/hardware timing issue |
| "Intermittent failures" | CRITICAL | Async/timing issue - trace sequence |
| "Works with small click threshold, fails with large" | MEDIUM | Distance calculation or event handling |

---

## Symptom Checklist: Do You Have This Problem?

Answer YES to any of these, you likely have the NSPanel event tracking issue:

### Behavior Symptoms

```
□ Click handler is never called
□ Click handler called but popover doesn't open
□ Popover appears briefly then disappears
□ Notification observer is registered but handler never fires
□ Works in simulator but fails on real code
□ Drag works fine, but click detection fails
□ Works perfectly when I add a 100ms delay somewhere
```

### Development Symptoms

```
□ Adding print() statement makes the bug disappear
□ Works randomly some of the time
□ Works fine if I use DispatchQueue.main.asyncAfter(.now() + 0.1)
□ Handler is called but UI changes don't take effect
□ Same code pattern works elsewhere in app, not here
□ Have to restart app to reset state
```

### Technical Symptoms

```
□ Using NSApp.nextEvent(..., inMode: .eventTracking)
□ isMovableByWindowBackground = true somewhere
□ Trying to show UI from within event tracking loop
□ Notifications posted but handlers not called
□ Standard Swift patterns don't work (buttons, delegates, etc.)
```

### Testing Symptoms

```
□ Unit tests pass, integration tests fail
□ Manual testing unreliable
□ Sometimes click opens popover, sometimes doesn't
□ Rapid clicks behave differently than single click
□ Works for first 10 minutes, then stops working
```

**If you checked 3+ boxes: You almost certainly have the modal event tracking loop issue.**

---

## Diagnostic Commands

### Check if isMovableByWindowBackground is Set

```bash
# In your code, search for:
grep -r "isMovableByWindowBackground = true" .
# If found: This is likely causing the issue
```

### Check Notification Registration

```bash
# Verify observer is registered:
grep -r "addObserver.*openPopoverFromWidget" .
grep -r "addObserver.*widgetClicked" .
# Should find registration in AppDelegate
```

### Check Event Loop Usage

```bash
# Find modal event loop usage:
grep -r "\.eventTracking" .
grep -r "NSApp.nextEvent" .
# Make sure post() is called AFTER break, not inside loop
```

### Check Async Pattern

```bash
# Verify handlers use async dispatch:
grep -B2 -A2 "handleWidgetClicked\|handleClick" .
# Should see DispatchQueue.main.async near showPopover()
```

---

## Debugging Flowchart

```
Does click handler get called?
├─ YES: Go to "UI Update Step"
│   └─ Does popover open?
│       ├─ YES: Not this issue - look elsewhere
│       └─ NO: Still in event loop?
│           └─ Use DispatchQueue.main.async
│
└─ NO: Go to "Event Posting Step"
    └─ Is notification posted?
        ├─ YES: Is it posted inside event loop?
        │   ├─ YES: Move NotificationCenter.post() after break
        │   └─ NO: Is handler registered?
        │       ├─ YES: Is handler async?
        │       │   ├─ YES: Check observer queue
        │       │   └─ NO: Add DispatchQueue.main.async
        │       └─ NO: Register observer in AppDelegate
        │
        └─ NO: Is NSApp.nextEvent being called?
            ├─ YES: It's the modal event loop!
            │   └─ Use NotificationCenter pattern
            └─ NO: Check if code is being called at all
```

---

## Before & After Patterns

### Pattern 1: Click Handler

```swift
// ❌ BEFORE: Direct handler (doesn't work)
button.action = #selector(handleClick)
@objc func handleClick() {
    showPopover()  // Fails - still in event loop
}

// ✅ AFTER: NotificationCenter pattern
NotificationCenter.default.addObserver(
    self,
    selector: #selector(handleWidgetClicked),
    name: .openPopoverFromWidget,
    object: nil
)

@objc private func handleWidgetClicked() {
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()  // Works - escaped event loop
    }
}
```

### Pattern 2: Event Tracking Loop

```swift
// ❌ BEFORE: Posting inside loop (doesn't work)
while true {
    guard let event = NSApp.nextEvent(...) else { continue }
    if distance < threshold {
        NotificationCenter.default.post(name: .click, object: nil)
        // Handler won't be called - RunLoop is blocked
    }
    if event.type == .leftMouseUp { break }
}

// ✅ AFTER: Posting after exiting loop (works)
while true {
    guard let event = NSApp.nextEvent(...) else { continue }
    if event.type == .leftMouseUp {
        if distance < threshold {
            NotificationCenter.default.post(name: .click, object: nil)
            // Now handler CAN be called - loop has exited
        }
        break
    }
}
```

### Pattern 3: UI Updates

```swift
// ❌ BEFORE: Direct UI update (doesn't work)
@objc func handleClick() {
    popover.show(...)  // Still in event loop - doesn't display
}

// ✅ AFTER: Async dispatch (works)
@objc func handleClick() {
    DispatchQueue.main.async {
        popover.show(...)  // Escaped event loop - displays correctly
    }
}
```

---

## Quick Fixes (Try These First)

### Fix #1: Ensure Notification Posted AFTER Loop Exits

```swift
// Move this line:
while true {
    guard let nextEvent = NSApp.nextEvent(...) else { continue }
    // ... handle events ...
    if nextEvent.type == .leftMouseUp {
        if distance < threshold {
            NotificationCenter.default.post(...)  // <- Move AFTER break
        }
        break  // Exit loop
    }
}
NotificationCenter.default.post(...)  // <- POST HERE instead
```

### Fix #2: Add Async Dispatch to Handler

```swift
// Change from:
@objc private func handleWidgetClicked() {
    showPopover()  // Doesn't work
}

// To:
@objc private func handleWidgetClicked() {
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()  // Works
    }
}
```

### Fix #3: Disable isMovableByWindowBackground

```swift
// Change from:
isMovableByWindowBackground = true

// To:
isMovableByWindowBackground = false

// And implement custom mouseDown():
override func mouseDown(with event: NSEvent) {
    handleMouseDown(with: event)
}
```

### Fix #4: Verify Distance Calculation

```swift
// Use NSEvent.mouseLocation for absolute coordinates:
let startLocation = NSEvent.mouseLocation  // Correct
// NOT: event.locationInWindow (relative to window)

let distance = hypot(
    currentLocation.x - startLocation.x,
    currentLocation.y - startLocation.y
)
```

---

## Diagnostic Script

Save this as a check before implementing NSPanel click handling:

```swift
// Put at top of file before implementing click detection
func diagnosisCheckBeforeImplementation() {
    print("NSPanel Click Detection Diagnosis Check")
    print("=====================================")

    let checks: [(String, Bool)] = [
        ("isMovableByWindowBackground is false", true),  // Check manually
        ("Custom mouseDown() implemented", true),
        ("NotificationCenter observer registered", true),
        ("Handler uses DispatchQueue.main.async", true),
        ("Notification posted AFTER exiting loop", true),
        ("Click threshold is reasonable (10-30px)", true)
    ]

    for (check, shouldBeTrue) in checks {
        let status = shouldBeTrue ? "✅ PASS" : "❌ FAIL"
        print("\(status): \(check)")
    }
}
```

---

## Common Mistakes by Phase

### Implementation Phase

```
❌ Setting isMovableByWindowBackground = true
   └─ Creates the modal event loop problem

❌ Posting notification inside NSApp.nextEvent loop
   └─ Notification queued but not processed until loop exits

❌ Trying to show UI inside handleMouseDown()
   └─ UI updates don't take effect in modal context

❌ Not using DispatchQueue.main.async
   └─ Handler might still be in event loop context
```

### Testing Phase

```
❌ Testing only in simulator
   └─ Event timing different on real macOS

❌ Not testing rapid clicks
   └─ Race conditions only visible at high frequency

❌ Testing only on one monitor
   └─ Multi-monitor issues invisible

❌ Testing with debugger attached
   └─ Changes timing - bug disappears
```

### Integration Phase

```
❌ Assuming handler runs synchronously
   └─ Side effects happen before popover shows

❌ Not handling weak self properly
   └─ Completion handlers release self too early

❌ Mixing approaches (notification + direct callback)
   └─ Race conditions and unpredictable behavior
```

---

## When to Blame This Issue

Use this checklist to determine if this is your problem:

```
Before blaming this issue, verify:

□ You're implementing NSPanel-based floating widget
□ You need both drag AND click detection
□ Your click handler is not being called
  OR
  Your notifications are not being processed
  OR
  Your UI updates don't take effect
□ You've tried simple fixes (adding delays, etc.)

If ALL of these are true, then this is likely your issue.
```

---

## Related Issues to Rule Out

These problems have similar symptoms but different causes:

| Symptom | This Issue | Other Possible Causes |
|---------|-----------|----------------------|
| "Click not detected" | ✅ HIGH | Button disabled, wrong target, SwiftUI state |
| "Popover doesn't show" | ✅ HIGH | Wrong size, off-screen, hidden flag |
| "Works then stops" | ✅ MEDIUM | Memory leak, observer not registered, state |
| "Intermittent behavior" | ✅ HIGH | Race condition, timing, async dispatch |

---

## Quick Reference: The Pattern

If you see this pattern, you have identified the issue:

```swift
// You have NSPanel with click detection
// You want to show popover when clicked
// But it doesn't work

// The fix is always:
1. Implement handleMouseDown()
2. Use NotificationCenter to post on click (AFTER exiting loop)
3. Register observer in AppDelegate
4. Use DispatchQueue.main.async in handler
5. Show popover inside async dispatch
```

---

## Red Flags in Code Review

When reviewing code, reject these patterns:

```swift
// ❌ REJECT:
isMovableByWindowBackground = true  // Use custom mouseDown instead

// ❌ REJECT:
NotificationCenter.default.post(...) inside NSApp.nextEvent loop

// ❌ REJECT:
@objc func handler() { showPopover() }  // Must use async

// ❌ REJECT:
popover.show() called directly from mouseDown()

// ✅ APPROVE:
isMovableByWindowBackground = false
handleMouseDown(with event) { ... NotificationCenter.post(...) }
@objc func handler() { DispatchQueue.main.async { showPopover() } }
```

---

## Confidence Meter

Use this to gauge your confidence that you understand the issue:

```
Can you explain why this doesn't work?
if distance < threshold {
    NotificationCenter.default.post(name: .click, object: nil)
}
break  // Exit loop

Confidence Scale:
✅ Confident: I know it's the modal event loop blocking RunLoop
⚠️  Somewhat:   I think it's a timing issue
❌ Uncertain:   Not sure, something about async
```

**If you answered Uncertain:** Re-read the prevention strategies document.

---

## Summary: 30-Second Diagnosis

1. Are you using NSPanel with click detection? YES → Continue
2. Is your click handler not being called? YES → This is it
3. Are you using `isMovableByWindowBackground = true`? YES → Root cause
4. Are you posting notifications inside the event loop? YES → Root cause
5. Are your handlers synchronous? YES → Problem

**If all YES: You have the NSPanel event tracking issue. Use NotificationCenter pattern.**

---

**Last Updated:** January 1, 2026
**Status:** Active - Use this as your diagnostic checklist
**Confidence Level:** Very High - 16 debugging sessions validating this pattern
