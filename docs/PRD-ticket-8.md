# PRD — Extend window down (Ticket #8)

Branch: `t8-cmd-option-shift` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t8`
Status after PRD: → Development (no design pass needed, see §9)
Builds on: `docs/PRD-ticket-1.md` (v1 layout), `docs/PRD-ticket-3.md` (config + bindings)
Sibling: #7 extend up (⌘⌥⇧↑), worktree `.worktrees/t7`. Same files; see §6.4.

## 1. What we're building

A new window action, `extendDown`, bound by default to ⌘⌥⇧↓ (`option+cmd+shift+down`).
Each press keeps the focused window's top edge where it is and moves its bottom edge down by
one step of the active mode, until the bottom reaches the Dock / bottom of the usable screen.

It is SYZR's first vertical step action. Everything today is horizontal (grow, shrink, move
left/right) plus the two one-shot actions (fill, full height).

## 2. Who it's for

Current SYZR users who already size windows by keyboard in % steps and want the same control
over height: e.g. a terminal or editor placed at the top of the screen that they want to
lengthen a bit at a time, without jumping straight to full height (⌃⌥⌘H).

## 3. Problem it solves

- Height today is all-or-nothing: leave it, or `fullHeight` it. There is no gradual change.
- Users fall back to dragging the bottom edge with the mouse, which is what SYZR exists to
  avoid.

## 4. How it works (user view)

- Press ⌘⌥⇧↓ with a window focused.
- The window grows downward by `mode% × usable screen height`. With the 5 % mode on a display
  whose usable height is 1080 pt, that is 54 pt per press.
- Top edge, left edge and width do not move.
- When the next step would pass the bottom of the usable area, the window stops exactly at it.
- Pressing again at the bottom does nothing.
- The active mode (menu bar title) sets the step, the same as for grow/shrink.
- Rebindable through `config.json` → `bindings.extendDown`, like every other action.

## 5. Behavior spec

### 5.1 Inputs

Same as every `Layout` action: the window frame and the screen's `visibleFrame` in AppKit
coordinates (origin bottom-left, y grows **up**), plus `stepPercent`. The display is picked by
the existing `Displays.indexOfDisplay` logic in `WindowMover.perform`. No change there.

### 5.2 Math (AppKit coords: "down" = lower `minY`, top = `maxY`)

```
verticalStep = (screen.height * stepPercent / 100).rounded()

fitted   = fitVertically(window, in: screen)
             height = min(window.height, screen.height)
             minY   = clamp(window.minY, screen.minY ... screen.maxY - height)
             x, width unchanged

if fitted.minY - screen.minY <= justifiedTolerance  → return fitted   (already at bottom)

newMinY = max(fitted.minY - verticalStep, screen.minY)
result  = CGRect(x: fitted.minX, y: newMinY,
                 width: fitted.width, height: fitted.maxY - newMinY)
```

Result goes through the existing `rounded(_:)`.

### 5.3 Rules

| Case | Result |
|---|---|
| Room below ≥ one step | height += step, top fixed |
| Room below < one step | bottom snaps to `screen.minY`, top fixed |
| Bottom within 2 pt (`justifiedTolerance`) of `screen.minY` | unchanged |
| Window taller than the usable height | fit to screen height first (`fitVertically`), then the rule above (ends as full height) |
| Window partly below the bottom / above the top | `fitVertically` pulls it inside first, same idea as `fitHorizontally` |
| x / width | never changed, not even clamped (same as `fullHeight`) |

### 5.4 Config

- `HotKeyAction.extendDown` (raw value `"extendDown"`).
- `Config.defaultJSON` gains `"extendDown": ["option+cmd+shift+down"]`.
- `KeyCombo` already knows `down` and all three modifiers: no parser change.
- Existing `config.json` files with a `bindings` object do **not** gain the binding (#3 rule:
  a missing action is unbound). Users add it via `Open Config…`. Fresh installs get it.

## 6. Implementation notes

### 6.1 `Sources/SyzrCore/Layout.swift`
- Add `case extendDown` to `WindowAction`.
- In `frame(after:...)`, compute `verticalStep` from `screen.height`. Leave the horizontal
  `step` as it is.
- Add `fitVertically(_:in:)` and `extendDown(_:in:by:)` as pure `static func`s next to
  their horizontal counterparts.

### 6.2 `Sources/SyzrCore/Config.swift`
- Add `extendDown` to `HotKeyAction` and its line to `defaultJSON`.

### 6.3 `Sources/Syzr/main.swift`
- `handler(for:)`: `case .extendDown: return { [unowned self] in run(.extendDown) }`.
  The `switch` is exhaustive, so the compiler flags it if it is missed.

### 6.4 Coordination with #7 (extend up)
Both tickets add to the same enums, the same `switch`es and the same `defaultJSON` block, and
both need `verticalStep` + `fitVertically`. Whichever lands second rebases and reuses the
first one's `verticalStep` / `fitVertically`. It does not add a second copy.

### 6.5 Docs
- `docs/feature-map.md` → Global hotkeys: add `⌘⌥⇧↓ extend down` and note it is ticket #8.

## 7. Acceptance criteria

- [ ] Fresh install: `config.json` contains `"extendDown": ["option+cmd+shift+down"]`.
- [ ] ⌘⌥⇧↓ on a window at the top half of the screen, 5 % mode → height grows by
      `round(0.05 × visibleFrame.height)`, top edge / x / width unchanged.
- [ ] Repeated presses stop with the bottom edge flush on the Dock / bottom of the usable area,
      never under it.
- [ ] At the bottom, a press changes nothing.
- [ ] Switching mode (e.g. 25 %) changes the step size accordingly.
- [ ] Works on a secondary display (window on display 2 extends within display 2).
- [ ] Removing `extendDown` from `bindings` + Reload → ⌘⌥⇧↓ unbound, other actions fine.
- [ ] All existing hotkeys and their defaults behave as before.
- [ ] Unit tests in `Tests/SyzrCoreTests/LayoutTests.swift`:
  - full step with room below
  - partial step clamps to `screen.minY`
  - already at bottom (within tolerance) → unchanged
  - taller than screen → screen height
  - screen with non-zero origin (Dock/menu bar inset, secondary display offset)
  - x and width unchanged in every case
- [ ] `ConfigTests`: defaults include the `extendDown` binding. `"extendDown"` is accepted as an
      action name.

## 8. Out of scope

- Retract / shrink from the bottom (the counterpart action)
- Extend up (#7), center (#9), reset to original size (#10)
- Migrating existing config files to add the new default binding
- Apps that enforce a max height or ignore AX resizes (same limitation as existing actions)
- Changing the existing ⌃⌥⌘ defaults to the ⌘⌥⇧ family

## 9. Design needed?

No. There is no new UI: no menu items, windows or visuals. The only user-facing surface is a
hotkey and one line in the config file. → Development.

## 10. Decisions this PRD made (beyond the ticket)

- Vertical step uses `visibleFrame.height`. Horizontal actions keep using width.
- Bottom tolerance reuses `justifiedTolerance` (2 pt). No new constant.
- `fitVertically` mirrors `fitHorizontally` so off-screen or too-tall windows behave
  predictably. x and width are never touched.
- At the bottom: no-op. It does not grow upward instead.
- Risk, unverified: a global Carbon hotkey takes ⌘⌥⇧↓ from every app. A few editors bind that
  combo, e.g. for line duplication or selection. The user can rebind it.
  [~70% confidence there is no macOS system-level conflict. Confirming that needs a check of
  System Settings → Keyboard Shortcuts on the target OS.]
