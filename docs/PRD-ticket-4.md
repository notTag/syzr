# PRD — Move windows between displays (Ticket #4)

Branch: `t4-move-windows-between` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t4`
Status after PRD: → Development (no design pass needed, see §9)
Builds on: `docs/PRD-ticket-1.md` (v1, §7 listed cross-display moves as out of scope) and
`docs/PRD-ticket-3.md` (config file + rebindable hotkeys)

## 1. What we're building

Two new hotkey actions that send the focused window to another display:
- `displayNext`: to the next display in left-to-right order, wrapping around
- `displayPrevious`: to the previous display, wrapping around

The window keeps its **relative** place and size: a window that covers the left 40 % of its
display covers the left 40 % of the target display. Both actions are rebindable through the
#3 config file like every other action. No menu or UI changes.

## 2. Who it's for

SYZR users with two or more displays (laptop + external monitor, dual monitors). Today they have
to drag the window across and then fix its size with SYZR's own hotkeys again.

## 3. Problem it solves

- v1 keeps every action on the window's current display (`WindowMover.perform` picks one
  `NSScreen` and clamps to its `visibleFrame`). There is no keyboard way to change displays.
- Dragging between displays of different sizes leaves the window at the wrong size: half of a
  1440 pt laptop screen is not half of a 2560 pt monitor. SYZR thinks in percentages of the
  usable width, so the move should keep the percentages.

## 4. Tech constraints

- Same stack and split as #1 / #3: Swift + AppKit, macOS 13+, SwiftPM, no dependencies.
  - `SyzrCore`: display ordering and the frame transfer math, pure, unit tested in
    `SyzrCoreTests` (swift-testing).
  - `Syzr`: reading `NSScreen.screens`, AX read/write (reuse `FocusedWindow`).
- All geometry in AppKit coordinates. Convert at the AX boundary with the existing
  `Displays.flipped(_:primaryHeight:)`, same as `WindowMover.perform`.

## 5. Behavior

### 5.1 Display order
- Order = `NSScreen.screens` frames sorted by `frame.minX`, ties broken by `frame.minY`
  (lower first, AppKit coords). Read fresh on every key press, so plugging or unplugging a
  display needs no handling.
- `displayNext` = index + 1 in that order, wrapping last → first.
  `displayPrevious` = index − 1, wrapping first → last.
- With two displays both actions go to "the other one".
- Vertically stacked displays (same `minX`) are ordered bottom to top. Arrangement-aware
  direction (left/right/up/down) is out of scope (§8).

### 5.2 Source display
- Same rule as today: `Displays.indexOfDisplay(holding:among:)` (window center, then largest
  overlap). If that returns `nil` (window fully off-screen), use `NSScreen.main`.

### 5.3 Frame transfer (pure function)
Inputs: window frame `W`, source usable frame `S` (`visibleFrame`), target usable frame `T`.

1. Normalize `W` into `S`: clamp width and height to `S`, slide `W` inside `S`
   (horizontal part = existing `Layout.fitHorizontally`; do the same vertically).
2. Express `W` as fractions of `S`:
   `fx = (W.minX − S.minX) / S.width`, `fy = (W.minY − S.minY) / S.height`,
   `fw = W.width / S.width`, `fh = W.height / S.height`.
3. Apply to `T`: `x = T.minX + fx·T.width`, `y = T.minY + fy·T.height`,
   `width = fw·T.width`, `height = fh·T.height`.
4. Width floor `Layout.minWidth` (200 pt), capped at `T.width`. Slide back inside `T` if the
   floor pushed it out.
5. Round to whole points (reuse `Layout`'s rounding).

Results that fall out of this, and that tests should pin:
- left-justified on `S` → left-justified on `T`; right-justified → right-justified
  (same 2 pt tolerance as `Layout`)
- filled (`W == S`) → filled (`== T`)
- full height → full height
- equal-size displays → same offset and size, only shifted

### 5.4 Writing the frame
- Use the existing `FocusedWindow.setAccessibilityFrame` (position, size, position). The
  second position write matters here: apps clamp size against the old display.
- macOS limits the size to the old display until the app notices the new one. 100 ms after the
  move, if the window is still at the target origin with another size, write the frame again.
- Apps that enforce min/max sizes may not take the exact frame. Slide the window inside the
  target display after that second write.

### 5.5 No-ops (log only, `os.Logger` category `window`, like v1)
- Only one display.
- No AX trust, no focused window, AX read error (existing `FocusedWindow.current()` path).
- Native fullscreen windows: not supported; whatever AX does is accepted, no special handling.

## 6. Config and hotkeys

### 6.1 Actions
Add to `HotKeyAction` in `Sources/SyzrCore/Config.swift`, **appended after `fullHeight`** so
the #3 duplicate-resolution order of existing actions does not change:
`cycleMode, grow, shrink, moveLeft, moveRight, fill, fullHeight, displayNext, displayPrevious`

### 6.2 Defaults
`Config.defaultJSON` gains:

```json
"displayNext":     ["ctrl+option+cmd+]"],
"displayPrevious": ["ctrl+option+cmd+["]
```

- `]` / `[` are already in the #3 key-name table and are not used by any v1 default.
- Not ⌃⌥⌘⇧←/→: shift-arrows read as "move further", and `previous`/`next` wrap, so a
  direction arrow would lie on the wrap-around.

### 6.3 Existing config files
- #3 rule stays: an action missing from a present `bindings` object is **unbound**. A
  `config.json` written before this change has no `displayNext`/`displayPrevious`, so those
  users get no hotkey until they add the two lines (or delete the file so SYZR rewrites the
  defaults). SYZR still never rewrites an existing file.
- Fresh installs and users without a `bindings` key get the defaults.

### 6.4 Code changes (guide, not mandate)
- `SyzrCore/Displays.swift`:
  - `static func displayOrder(_ frames: [CGRect]) -> [Int]` (indices sorted per §5.1)
  - `static func neighbor(of index: Int, step: Int, among frames: [CGRect]) -> Int?`
    (`nil` when fewer than 2 displays)
  - `static func transfer(_ window: CGRect, from source: CGRect, to target: CGRect) -> CGRect`
    (§5.3)
- `SyzrCore/Config.swift`: two new cases + `defaultJSON` lines.
- `Syzr/FocusedWindow.swift` (`WindowMover`): a `sendToDisplay(step: Int)` next to
  `perform`. Share the "read focused window + flip" prefix rather than copying it.
- `Syzr/main.swift`: `handler(for:)` gets the two cases (`step: +1` / `-1`).
- `feature-map.md`: add the two hotkeys.

## 7. Acceptance criteria

- [ ] Fresh install: ⌃⌥⌘] and ⌃⌥⌘[ move the focused window between two displays, both ways.
- [ ] Three displays: `displayNext` visits them left → right and wraps; `displayPrevious`
      goes the other way.
- [ ] A left-justified half-width window on a 1440 pt laptop lands left-justified and
      half-width on a 2560 pt monitor (and back).
- [ ] A filled window (⌃⌥⌘F) stays filled on the target; a full-height window stays full
      height.
- [ ] Single display: keys do nothing, nothing breaks, one log line.
- [ ] Rebinding `displayNext` in `config.json` + Reload Config works; removing it unbinds it.
- [ ] Existing SYZR hotkeys and the #3 config behavior are unchanged (all existing tests pass).
- [ ] Unit tests in `SyzrCoreTests` cover:
  - display order: side by side, tie on `minX`, negative origins (display left of primary)
  - neighbor wrap both directions, 1 display → `nil`
  - transfer: equal sizes, smaller → larger, larger → smaller, left/right-justified,
    filled, full height, `minWidth` floor, window larger than source (normalize)
  - default config parses with the two new bindings

## 8. Out of scope

- Direction-aware moves (to the display physically left/right/above/below)
- "Send to display N" hotkeys
- Moving all windows of an app, or swapping windows between displays
- Native fullscreen Spaces, moving between Spaces
- Menu items for these actions
- Auto-adding new default bindings to existing config files (see §6.3)

## 9. Design needed?

No. Two hotkey actions, no menu, window, or visual change. Behavior is fully specified by
§5. Next lane: Development.

## 10. Decisions this PRD made (beyond the ticket)

- Next/previous with wrap, ordered left → right, instead of direction-aware moves.
- Proportional transfer (keeps percentages) instead of keeping the absolute size.
- Default keys ⌃⌥⌘] / ⌃⌥⌘[.
- New actions are appended to `HotKeyAction` to keep #3's duplicate order stable.
- Existing config files keep #3's "missing action = unbound" rule; no migration.
