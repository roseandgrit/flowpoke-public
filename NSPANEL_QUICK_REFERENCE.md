# NSPanel Click Detection: Quick Reference Card

**Print this and keep it handy when building NSPanel-based floating widgets.**

---

## The Problem in 10 Seconds

```
isMovableByWindowBackground = true
        ↓
Modal event tracking loop
        ↓
RunLoop blocked
        ↓
Click handlers fail
Notifications disappear
UI updates don't work
```

---

## The Solution in 10 Seconds

```swift
isMovableByWindowBackground = false  // Custom handling
handleMouseDown() with distance check
Post notification AFTER exiting loop
Handle with DispatchQueue.main.async
Show popover = works!
```

---

## The Complete Pattern (40 Lines)

```swift
// 1. INITIALIZATION
isMovableByWindowBackground = false

// 2. EVENT HANDLING
override func mouseDown(with event: NSEvent) {
    handleMouseDown(with: event)
}

func handleMouseDown(with event: NSEvent) {
    let startLocation = NSEvent.mouseLocation
    var lastLocation = startLocation
    let threshold: CGFloat = 20.0

    while true {
        guard let nextEvent = NSApp.nextEvent(
            matching: [.leftMouseUp, .leftMouseDragged],
            until: .distantFuture,
            inMode: .eventTracking,
            dequeue: true
        ) else { continue }

        if nextEvent.type == .leftMouseDragged {
            let delta = NSEvent.mouseLocation - lastLocation
            setFrameOrigin(frame.origin + delta)
            lastLocation = NSEvent.mouseLocation
        }

        if nextEvent.type == .leftMouseUp {
            let distance = hypot(...) // Calculate distance
            
            // POST AFTER EXITING LOOP!
            if distance < threshold {
                NotificationCenter.default.post(
                    name: .openPopoverFromWidget,
                    object: nil
                )
            }
            break
        }
    }
}

// 3. REGISTER OBSERVER (AppDelegate)
NotificationCenter.default.addObserver(
    self,
    selector: #selector(handleWidgetClicked),
    name: .openPopoverFromWidget,
    object: nil
)

// 4. HANDLE WITH ASYNC DISPATCH
@objc private func handleWidgetClicked() {
    DispatchQueue.main.async { [weak self] in
        self?.showPopover()
    }
}
```

---

## Critical Checklist

| Item | Status | Notes |
|------|--------|-------|
| `isMovableByWindowBackground = false` | ✓ | Must be false |
| Implement `handleMouseDown()` | ✓ | Custom click detection |
| Use `NSEvent.mouseLocation` | ✓ | Screen coordinates |
| Calculate distance with `hypot()` | ✓ | Distance from click start |
| Threshold of 20 points | ✓ | Good UX default |
| Post notification AFTER `break` | ✓ | Critical timing |
| Register observer in AppDelegate | ✓ | Must be done |
| Handler uses `DispatchQueue.main.async` | ✓ | Escape event loop |
| Popover shown inside async block | ✓ | Works correctly |

---

## Warning Signs (Fail Checklist)

```
□ "Click handler never fires"
□ "Notification disappears"
□ "Popover shows then closes"
□ "Works with print() statement but not without"
□ "Sometimes works, sometimes doesn't"
□ "Code looks right but doesn't work"
```

**If you checked any:** You have the event tracking loop issue.

---

## Quick Diagnosis

```
Does click detect?
├─ NO → Notification posted inside loop?
│   └─ YES → Move post() after break
│   └─ NO → Is handler async?
│       └─ NO → Add DispatchQueue.main.async
└─ YES → Continue
```

---

## 4 Quick Fixes (Try in Order)

1. **Move notification post AFTER break**
   ```swift
   // From: if distance < threshold { post() }; break
   // To:   break; if distance < threshold { post() }
   ```

2. **Add async dispatch to handler**
   ```swift
   // From: @objc func handler() { showPopover() }
   // To:   @objc func handler() { DispatchQueue.main.async { showPopover() } }
   ```

3. **Verify isMovableByWindowBackground is false**
   ```swift
   // isMovableByWindowBackground = false  // MUST be false
   ```

4. **Check distance calculation**
   ```swift
   let distance = hypot(currentX - startX, currentY - startY)
   // Use NSEvent.mouseLocation, not event.locationInWindow
   ```

---

## Testing Checklist (5 Minutes)

- [ ] Click on widget → popover opens
- [ ] Drag widget across screen → window moves
- [ ] Drag > 20 pixels → popover does NOT open
- [ ] Drag < 20 pixels → popover opens
- [ ] Repeat: All behaviors consistent

**Pass all = implementation correct**

---

## Common Mistakes (Do NOT Do)

```swift
// ❌ DON'T: isMovableByWindowBackground = true
// ❌ DON'T: Post notification inside nextEvent loop
// ❌ DON'T: Show popover directly in handleMouseDown()
// ❌ DON'T: Use event.locationInWindow for distance
// ❌ DON'T: Forget DispatchQueue.main.async

// ✅ DO: isMovableByWindowBackground = false
// ✅ DO: Post notification after break
// ✅ DO: Use DispatchQueue.main.async
// ✅ DO: Use NSEvent.mouseLocation
// ✅ DO: Follow the complete pattern above
```

---

## Reference Values

| Setting | Value | Reason |
|---------|-------|--------|
| Click Threshold | 20.0 points | Forgiving for user tremor |
| Window Level | `.floating` | Float above other windows |
| Opacity | 0.95 | Default visibility |
| Widget Size | 260 × 64 | Use hardcoded, not frame |
| Distance calc | `hypot()` | True Euclidean distance |

---

## Multi-Monitor Support (Add These)

```swift
// Save position as relative coordinates
let relativeX = (frame.origin.x - screen.visibleFrame.origin.x) / screen.visibleFrame.width
UserDefaults.standard.set(relativeX, forKey: "position.x")

// Save screen ID
UserDefaults.standard.set(screen.displayID, forKey: "screenID")

// Listen for monitor changes
NotificationCenter.default.addObserver(
    self,
    selector: #selector(screenDidChange),
    name: NSApplication.didChangeScreenParametersNotification,
    object: nil
)
```

---

## When This Pattern Is Needed

```
You need: Click detection + window dragging
On: NSPanel-based floating widget
In: macOS app

Use this pattern = Success
Skip this pattern = 16 debugging sessions
```

---

## Confidence Check

Can you explain:
1. Why `isMovableByWindowBackground = true` breaks click detection?
2. Why notifications don't work inside the event tracking loop?
3. Why `DispatchQueue.main.async` fixes the handler?
4. How to detect click vs drag with distance threshold?

**If YES to all 4:** You understand the pattern completely
**If NO to any:** Review the full documentation

---

## Time Estimate

| Task | Time |
|------|------|
| Implement pattern correctly | 30 min |
| Test all scenarios | 60 min |
| Debug if wrong | 16+ hours (without docs) |
| Debug with docs | 30 min |

---

## File Locations

```
/Flowpoke/docs/solutions/ui-bugs/
├── NSPANEL_CLICK_DETECTION_INDEX.md (start here)
├── nspanel-click-detection-prevention.md
├── nspanel-event-handling-best-practices.md
├── nspanel-click-testing-guide.md
└── nspanel-warning-signs.md
```

---

## Emergency Commands

```bash
# Check if isMovableByWindowBackground is set
grep -r "isMovableByWindowBackground = true" .

# Find all NotificationCenter observers
grep -r "addObserver.*openPopover" .

# Check for notification posts
grep -r "NotificationCenter.default.post" .

# Find event tracking loops
grep -r "\.eventTracking" .
```

---

## One-Minute Summary

1. **Problem:** NSPanel click detection fails due to modal event loop
2. **Root cause:** `isMovableByWindowBackground = true` blocks RunLoop
3. **Solution:** Use NotificationCenter pattern with async dispatch
4. **Key steps:**
   - Set `isMovableByWindowBackground = false`
   - Implement `handleMouseDown()` with distance check
   - Post notification AFTER exiting loop
   - Handle with `DispatchQueue.main.async`
5. **Verify:** Click opens popover, drag moves window, drag > 20px doesn't open popover

---

**Questions?** See full documentation: `NSPANEL_CLICK_DETECTION_INDEX.md`

**Need to debug?** See: `nspanel-warning-signs.md`

**Need to test?** See: `nspanel-click-testing-guide.md`

**Need code?** See: `nspanel-event-handling-best-practices.md`

