---
title: Widget Click Detection - Visual Diagrams
category: ui-bugs
date: 2026-01-01
---

# Widget Click Detection - Visual Diagrams

## 1. Why Previous Approaches Failed

### The Modal Event Tracking Loop Problem

```
Approach #14 & #15: Direct Call from Inside Loop
════════════════════════════════════════════════════════════════

Mouse Click Event
    │
    ▼
TransparentHostingView.mouseDown()
    │
    ▼
FloatingPanel.handleMouseDown()
    │
    ▼
┌──────────────────────────────────────────────────────┐
│ MODAL EVENT TRACKING LOOP (Main Thread LOCKED)       │
│                                                       │
│  while true {                                         │
│      nextEvent = NSApp.nextEvent(...)                │
│      // Blocking call - main thread stuck here       │
│      if distance < threshold {                       │
│          appDelegate.togglePopover()   ❌ FAILS      │
│          // Main thread still locked!                │
│          // Popover can't display - no event loop    │
│      }                                               │
│  }                                                   │
└──────────────────────────────────────────────────────┘
    │
    ▼
Loop exits on mouseUp
    │
    ▼
Main thread finally free (but popover never showed)

PROBLEM: The popover display operation requires the main thread to be
         free and processing events. While the tracking loop is running,
         the main thread is completely blocked.
```

## 2. How Approach #16 Works

### The Notification-Based Context Escape

```
Approach #16: NotificationCenter Post & Observe
════════════════════════════════════════════════════════════════

Time →

1. CLICK EVENT DETECTED
   ─────────────────────
   User clicks widget
   │
   ▼
   TransparentHostingView.mouseDown() [CALLED]
   │
   ▼
   FloatingPanel.handleMouseDown() [CALLED]
   │
   ▼
   ┌────────────────────────────────────────────┐
   │ Modal Event Tracking Loop STARTS           │
   │ (Main Thread LOCKED - can't update UI)     │
   └────────────────────────────────────────────┘


2. CLICK VS DRAG DETECTION
   ───────────────────────
   │
   ▼
   Track mouse position
   │
   ▼
   MouseUp detected
   │
   ▼
   totalDistance = 15px (< 20px threshold) → CLICK
   │
   ▼

   >>> NotificationCenter.default.post(...) <<<

   ✅ Notification is QUEUED (async, doesn't execute yet)
   │
   ▼
   Loop breaks on mouseUp (normal behavior)


3. TRACKING LOOP EXITS
   ──────────────────
   │
   ▼
   handleMouseDown() returns
   │
   ▼
   TransparentHostingView.mouseDown() returns
   │
   ▼
   NSApp event dispatcher releases modal context
   │
   ▼
   ┌────────────────────────────────────────────┐
   │ MAIN THREAD IS NOW FREE                    │
   │ ✅ Can process new events and UI updates   │
   └────────────────────────────────────────────┘


4. NOTIFICATION DELIVERY
   ──────────────────────
   │
   ▼
   >>> NotificationCenter delivers queued notification <<<
   │
   ▼
   AppDelegate.handleWidgetClicked() [CALLED]
   │
   ▼
   DispatchQueue.main.async { self.showPopover() }
   │
   ▼
   showPopover()
   │
   ▼
   ┌────────────────────────────────────────────┐
   │ popover.show(...)                          │
   │ ✅ SUCCEEDS - main thread is free!         │
   └────────────────────────────────────────────┘
   │
   ▼
   Popover displays to user

SUCCESS: Notification was posted inside the loop, but its handler
         executes after the loop exits, when the main thread is free!
```

## 3. Code Execution Flow

### Synchronous View (What Happens in Code)

```
TransparentHostingView.mouseDown()
    │
    ├─→ if let panel = window as? FloatingPanel
    │       panel.handleMouseDown(with: event)
    │       ↓
    │    FloatingPanel.handleMouseDown()
    │       ├─→ startScreenLocation = NSEvent.mouseLocation
    │       ├─→ while true {
    │       │       nextEvent = NSApp.nextEvent(...)  // BLOCKS HERE
    │       │       ├─ case .leftMouseDragged: move window
    │       │       ├─ case .leftMouseUp:
    │       │       │   totalDistance = hypot(...)
    │       │       │   ✅ POST NOTIFICATION HERE ✅
    │       │       │   NotificationCenter.default.post(
    │       │       │       name: .openPopoverFromWidget,
    │       │       │       object: nil
    │       │       │   )
    │       │       │   break
    │       │       }
    │       └─→ // handleMouseDown returns
    │
    └─→ // mouseDown returns
        // At this point: notification has been posted but handler
        // hasn't run yet. Main thread will be free shortly.

AppDelegate.handleWidgetClicked()
    │
    ├─→ DispatchQueue.main.async {
    │       self.showPopover()
    │       ├─→ guard let popover = popover else { return }
    │       ├─→ guard let button = statusItem?.button else { return }
    │       ├─→ if !popover.isShown {
    │       │       popover.show(...)  ✅ WORKS NOW
    │       │   }
    │       └─→ // showPopover completes
    │   }
    │
    └─→ // handler returns
```

## 4. Event Timeline Diagram

```
                   TIME AXIS →

User Action        Click detected       Loop exits        Popover shows
│                  │                    │                 │
├─ Mouse down       ├─ Post notification ├─ Main free      ├─ Notification
│                  │   (queued)         │   again         │   delivered
└────────┬──────────┴────────────────────┴─────────────────┴────► UI Updated
         │
         ├ T=0ms    ├ T=0-5ms           ├ T=5-10ms        ├ T=10-15ms
         │          │                    │                 │
         │          │ MODAL CONTEXT      │ CONTEXT         │ HANDLER
         │          │ Still locked       │ Released        │ Executes
         │          │ Post notification  │ Main free       │ Popover
         │          │ (queued)           │                 │ displays
         │          │                    │                 │
```

## 5. Comparison: Failed vs. Working Approach

### Side-by-Side Timeline

```
APPROACH #15 (Direct Call + DispatchQueue) - ❌ FAILS
════════════════════════════════════════════════════════════════

[Modal Loop Running]  [Loop Exits]  [Main Thread Free]
       │                  │                │
       │ Queue block       │                │ ← Block runs here
       │ (blocked)         │                │
       │   DispatchQueue.main.async {      │
       │     togglePopover() ← Still fails │
       │   }                                │
       │                                    │
       └────────────────────────────────────┘
                 Problem: Block is queued on a main thread
                 that's still locked by the modal loop.
                 The main thread can't execute the block
                 until the loop exits, but by then the
                 popover can't display.


APPROACH #16 (NotificationCenter) - ✅ WORKS
════════════════════════════════════════════════════════════════

[Modal Loop Running]  [Loop Exits]  [Main Thread Free]
       │                  │                │
       │ Post notification │                │ ← Notification delivered
       │ (queued in        │                │   and handler runs here
       │  different        │                │
       │  queue)           │                │
       │                   │                │
       │                   │      DispatchQueue.main.async {
       │                   │        showPopover() ✅ SUCCESS
       │                   │      }
       │                   │                │
       └───────────────────┴────────────────┴────► Time
                 Solution: Notification uses a separate
                 dispatch mechanism (NotificationCenter's
                 internal queue) that doesn't block on
                 the modal context. Handler executes after
                 main thread is free.
```

## 6. Three-Component Architecture

```
┌─────────────────────────────────────────────────────────────────────┐
│ FLOATING WIDGET CLICK DETECTION ARCHITECTURE                        │
└─────────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────┐
│ COMPONENT 1: Click Detection & Event Forwarding      │
│ ─────────────────────────────────────────────────── │
│                                                      │
│  TransparentHostingView                              │
│  ├─ mouseDown(with:)                                 │
│  │  └─> forwards to FloatingPanel.handleMouseDown() │
│  │                                                   │
│  FloatingPanel.handleMouseDown()                     │
│  ├─ Enters modal event tracking loop                 │
│  ├─ Detects drag vs. click (distance threshold)      │
│  ├─ >>> POSTS NOTIFICATION <<<                       │
│  └─ Saves position on drag, breaks on mouseUp        │
│                                                      │
│  File: Flowpoke/Infrastructure/FloatingPanel.swift  │
└──────────────────────────────────────────────────────┘
                         │
                         │ Notification posted
                         │ (.openPopoverFromWidget)
                         ▼
┌──────────────────────────────────────────────────────┐
│ COMPONENT 2: Notification Definition                 │
│ ─────────────────────────────────────────────────── │
│                                                      │
│  Notification.Name extension                         │
│  ├─ static let openPopoverFromWidget                 │
│  │  = Notification.Name("openPopoverFromWidget")     │
│  │                                                   │
│  File: Flowpoke/Services/CalendarService.swift      │
└──────────────────────────────────────────────────────┘
                         │
                         │ Notification delivered
                         │ (async)
                         ▼
┌──────────────────────────────────────────────────────┐
│ COMPONENT 3: Notification Observation & Display      │
│ ─────────────────────────────────────────────────── │
│                                                      │
│  AppDelegate                                         │
│  ├─ addObserver for .openPopoverFromWidget           │
│  ├─ @objc handleWidgetClicked()                      │
│  │  └─> DispatchQueue.main.async {                   │
│  │       showPopover()                               │
│  │      }                                            │
│  └─ showPopover()                                    │
│     └─> popover.show(relativeTo:...)                 │
│                                                      │
│  File: Flowpoke/App/AppDelegate.swift               │
└──────────────────────────────────────────────────────┘
                         │
                         ▼
                    Popover displayed
                    to user ✅
```

## 7. Click Distance Threshold Visualization

```
Widget Position: (500, 100)

Scenario 1: QUICK CLICK (15px movement)
─────────────────────────────────────────
  Mouse down at (500, 100)
          │
          ▼
  Mouse up at (510, 105)
          │
          Distance = √(10² + 5²) = 11.18px
          │
          ▼ (11.18 < 20.0)
          │
          ✅ POST NOTIFICATION → Popover opens


Scenario 2: DELIBERATE DRAG (50px movement)
─────────────────────────────────────────────
  Mouse down at (500, 100)
          │
          ▼ (Dragging...)
          │
  Mouse up at (550, 120)
          │
          Distance = √(50² + 20²) = 53.85px
          │
          ▼ (53.85 >= 20.0)
          │
          ✅ SAVE POSITION → Don't open popover


Threshold = 20.0 pixels
(Generous enough for quick clicks, strict enough for drag detection)
```

## 8. Key Insight: Context Release

```
THE FUNDAMENTAL INSIGHT
════════════════════════════════════════════════════════════════

Why can NotificationCenter succeed where direct calls fail?

Direct Function Call from Event Loop:
    Main Thread: [LOCKED BY MODAL LOOP] ← togglePopover() can't update UI
    Event Loop:  Running
    Result:      ❌ FAILS

NotificationCenter Post:
    Main Thread: [LOCKED BY MODAL LOOP] ← Notification queued, not executed
    Event Loop:  Running
    Result:      Notification queued successfully (doesn't need free thread)

... later, after loop exits ...

Direct Function Call from Event Loop (Now):
    Main Thread: [FREE - Modal context released] ← Now can update UI!
    Event Loop:  Processing notification delivery
    Result:      ✅ SUCCESS - Popover displays

THE KEY: The notification is posted while the thread is locked, but its
         handler executes after the lock is released. This decoupling is
         what makes it work.
```

## 9. Sequence Diagram

```
Actor: User          TransparentHostingView    FloatingPanel    AppDelegate    Popover
  │                        │                        │               │            │
  │  Clicks Widget          │                        │               │            │
  ├───────────────────────>│                        │               │            │
  │                        │  mouseDown()           │               │            │
  │                        ├──────────────────────>│               │            │
  │                        │                       │ handleMouseDown()          │
  │                        │                       │ (enters loop)             │
  │                        │                       │                           │
  │  Waits < 20px          │                       │ (detecting)              │
  │  Distance              │                       │                           │
  │                        │                       │                           │
  │  Releases Mouse        │                       │ POST NOTIFICATION         │
  │                        │                       ├─────────────────────────>│(queued)
  │                        │                       │                           │
  │                        │ (returns)            │ (exits loop)               │
  │                        │<──────────────────────                           │
  │                        │ (returns)                                         │
  │                        │<──────────────────────                           │
  │                        │                                                   │
  │                        │                       │         handleWidgetClicked()
  │                        │                       │         (async)           │
  │                        │                       │         ├───────────────>│ show()
  │                        │                       │         │                ├──────────>│
  │ Popover Opens          │                       │         │                │           │
  │<──────────────────────────────────────────────────────────────────────────────────────│

Timeline:
  T+0ms   : User clicks
  T+5ms   : Notification posted (queued)
  T+10ms  : handleMouseDown() returns, modal context released
  T+12ms  : Notification delivered
  T+13ms  : handleWidgetClicked() executes
  T+14ms  : showPopover() executes
  T+15ms  : Popover visible to user
```

---

## Summary

The key to understanding why Approach #16 works is recognizing that:

1. **Notifications are asynchronous** - Posted inside the loop, delivered outside
2. **Modal context is synchronous** - Blocks the entire call stack
3. **Decoupling is the solution** - Break the synchronous chain with async dispatch
4. **Timing matters** - Notification handler runs when context is finally released

This is why NotificationCenter succeeds where direct calls and even DispatchQueue.main.async fail.
