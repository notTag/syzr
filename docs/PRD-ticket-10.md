# PRD — Restore window to its original frame (Ticket #10)

> Spec change: default binding is ⌃⌥⌘↩ (`ctrl+option+cmd+return`), same base as the other defaults, not ⌘⌥⇧↩. `return` is not otherwise bound, so no conflict.

Branch: `t10-cmd-option-shift` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t10`
Status after PRD: → Development (no design pass needed, see §8)
Builds on: `docs/PRD-ticket-3.md` (config-driven hotkeys, merged in PR #2)

## 1. What we're building

A new global hotkey, **⌃⌥⌘↩** (`ctrl+option+cmd+return`), that puts the focused window back
to the frame (position + size) it had right before SYZR first changed it.

- SYZR saves a window's frame the first time any SYZR window action touches it.
- Restore writes that frame back and forgets it.
- It ships as a new config action `restore`, so users can rebind it like every other action.

## 2. Who it's for

SYZR users who nudge a window with several grow/shrink/move presses, overshoot or change their
mind, and want a one-key way back to where they started, without dragging the window back by
hand.

## 3. Problem it solves

Every SYZR action is one-way. `WindowMover.perform` (`Sources/Syzr/FocusedWindow.swift`) reads
the AX frame, runs `Layout.frame(after:)` and writes the result. Nothing remembers the frame
from before. After a few steps (or one `fill`) the user's hand-placed layout is gone, and
macOS has no undo for window geometry.

## 4. Tech constraints

- Same stack: Swift + AppKit, macOS 13+, SwiftPM, no new dependencies.
- Same split as #1/#3:
  - `SyzrCore`: pure, unit tested (swift-testing). Holds the action enum, key table, default
    JSON, the saved-frame store and the clamp math.
  - `Syzr`: Accessibility I/O, `NSScreen`, hotkey wiring.
- In memory only. Nothing written to disk or `UserDefaults`.

## 5. How it works

### 5.1 Saving the original frame
- In `WindowMover.perform`, after reading `accessibilityFrame` and **before** writing the new
  frame: save the read frame for that window **only if nothing is saved for it yet**.
- Applies to every `WindowAction` (grow, shrink, moveLeft, moveRight, fill, fullHeight), and to
  #7–#9's actions automatically if they route through `perform`. They should.
- `cycleMode` never calls `perform`, so it never saves. Nothing to do.
- Save the **raw AX frame** (top-left origin, exactly what was read). Restoring then writes back
  exactly what was there, with no flip round-trip.
- Save even if the action turns out to be a no-op (frame already at its limit). Cheap, and it
  keeps the rule simple: "first SYZR action on a window saves".

### 5.2 Window identity
- Key = the window's `AXUIElement`. `FocusedWindow.current()` returns a fresh element each call,
  but `CFEqual`/`CFHash` compare the underlying window, so two lookups of the same window
  match.
- Swift CF types should already be `Hashable` through `CFEqual`/`CFHash`
  [~80% confidence — confirm in a quick test; if not, wrap the element in a small
  `Hashable` struct that calls `CFEqual`/`CFHash`].

### 5.3 Store (SyzrCore)
Generic over the key so tests don't need AX:

```swift
public struct OriginalFrames<WindowKey: Hashable> {
    public mutating func saveIfAbsent(_ frame: CGRect, for window: WindowKey)
    public mutating func take(for window: WindowKey) -> CGRect?   // returns and removes
    public mutating func removeAll(where isGone: (WindowKey) -> Bool)
}
```

- One entry per window. Later saves for the same window are ignored.
- `take` removes the entry, so the next SYZR action after a restore saves a fresh original.
- The app holds one instance, `OriginalFrames<AXUIElement>`, on `WindowMover` (main thread
  only, since hotkeys fire on the main run loop).

### 5.4 Pruning closed windows
- Before each save and each restore, drop entries whose element is dead: a cheap AX read
  (e.g. `kAXRoleAttribute`) that returns `.invalidUIElement`.
- `// ponytail:` linear scan of the store on each hotkey press. Fine for the tens of windows a
  session touches; revisit only if that grows.

### 5.5 Restore action
1. Get the focused window. No window or no Accessibility trust → do nothing (same as other
   actions).
2. Prune, then `take` the saved frame. Nothing saved → do nothing. No beep, no log noise beyond
   an `info` line.
3. Decide where it goes:
   - Flip the saved frame to AppKit coordinates (`Displays.flipped`, current primary height).
   - Saved frame still lands on a connected display
     (`Displays.indexOfDisplay(holding:among:)` over `NSScreen.screens` frames is non-nil) →
     write the saved AX frame back unchanged.
   - It doesn't (its display was unplugged) → clamp it onto the `visibleFrame` of the screen
     the window is on **now** (same screen lookup `perform` uses), flip back, write.
4. Write with the existing `setAccessibilityFrame` (position → size → position).

### 5.6 Clamp rule (SyzrCore, pure)
`Layout.clamp(_ frame: CGRect, into screen: CGRect) -> CGRect`:
- width = `min(frame.width, screen.width)`, height = `min(frame.height, screen.height)`
- origin shifted the least amount needed to sit fully inside `screen`
- result rounded with the existing `Layout.rounded`
- Can reuse the shape of `fitHorizontally`, extended to both axes.

### 5.7 Config + keys (SyzrCore)
- `HotKeyAction` gains `restore`, **last** in case order. Case order is the duplicate-resolution
  order from #3, so existing actions keep priority.
- `Config.defaultJSON` gains `"restore": ["ctrl+option+cmd+return"]`.
- `KeyCombo.keyCodes` gains `"enter": kVK_Return` (alias of `return`). `kVK_ANSI_KeypadEnter`
  is not bound by default (out of scope); add a key name for it only if trivial.
- `main.swift` `handler(for:)` gets `case .restore: return { WindowMover.restore() }`.

### 5.8 Existing config files (upgrade path)
- #3 writes `config.json` once and never rewrites it, and an action missing from `bindings`
  is **unbound**. So users who already have a config file get **no** restore hotkey until they
  add the line. Fresh installs (or a deleted file) get it by default.
- This PRD keeps #3's rule (see §9). Document it in `feature-map.md`.

## 6. Acceptance criteria

- [ ] Grow a window a few times, move it, ⌃⌥⌘↩ → it's back at its exact pre-SYZR position and
      size.
- [ ] Press ⌃⌥⌘↩ again → nothing happens.
- [ ] After a restore, the next SYZR action saves a fresh original (restore returns to that one).
- [ ] Two windows, each adjusted → each restores to its own original.
- [ ] `fill` then restore → original frame, not the filled one.
- [ ] Cycle mode alone, then restore → nothing happens.
- [ ] Window never touched by SYZR → restore does nothing.
- [ ] Saved on an external display, display unplugged, restore → window lands fully inside its
      current screen's visible frame, size capped to fit.
- [ ] Close an adjusted window → its entry is pruned (store doesn't grow forever).
- [ ] `restore` rebindable in config.json; `…+enter` parses the same as `…+return`.
- [ ] Unit tests (`SyzrCoreTests`):
  - default config includes `restore` → `kVK_Return` + ctrl|option|cmd
  - `enter` alias parses to `kVK_Return`
  - `OriginalFrames`: first save wins, `take` returns then clears, `take` on unknown key is
    nil, `removeAll(where:)` drops matching keys
  - `Layout.clamp`: already-inside unchanged, off-screen shifted in, oversized capped
- [ ] `feature-map.md` updated (hotkey, store location, upgrade note).

## 7. Out of scope

- Persisting saved frames across SYZR restarts
- Multi-step undo history (only the one original frame)
- Keypad Enter as a second default binding (user can add it in config)
- Restoring windows that aren't focused, or "restore all"
- A menu item for restore

## 8. Design needed?

No. It's a hotkey with no visible UI: no menu change, no window, no feedback overlay. →
Development.

## 9. Decisions (defaulted, change if wrong)

- Restore = position + size, not size alone (from the ticket).
- Saved frame is the raw AX frame; it's clamped only when its display is gone. A saved frame
  that was partly off-screen on a still-connected display is restored as-is: that's where the
  user had it.
- No migration for existing `config.json` files: upgraders add the `restore` line themselves
  (keeps #3's "missing = unbound" rule; #7–#9 face the same choice). If upgraders should get
  new defaults automatically, that's a #3 rule change and its own ticket.
- `restore` goes last in `HotKeyAction` so it loses combo ties to older actions.
