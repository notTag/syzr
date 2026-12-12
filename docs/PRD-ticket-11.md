# PRD — Extend window left, ⌃⌥⌘⇧← (Ticket #11)

Branch: `t11-ctrl-cmd-option` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t11`
Next lane: Development. No design pass needed: this is a hotkey with no new UI (§9).
Builds on: `docs/PRD-ticket-1.md` (v1) and `docs/PRD-ticket-3.md` (config file). Both are merged.
Related: tickets #7/#8 (extend up/down, vertical) use the same "one edge fixed, other edge moves
one step" model. This ticket is the horizontal version for the left edge.

## 1. What we're building

A new window action, `extendLeft`. Pressing ⌃⌥⌘⇧← makes the focused window wider by moving its
**left edge left** one step. The right edge stays put. The step is the active mode's percent of
the screen's usable **width** (the same step `grow`/`shrink` use).

- Config name: `extendLeft`, in `WindowAction`, `HotKeyAction` and `Config.defaultJSON`
- Default binding: `ctrl+option+cmd+shift+left`. Users can rebind it in `config.json` like any
  other action.

## 2. Who it's for

SYZR users who keep a window docked on the right side of the screen (a browser, docs, a chat
app next to an editor) and want it a little wider without it drifting away from the right.

## 3. Problem it solves

- `grow` (⌃⌥⌘=) only keeps the right edge fixed when the window is **exactly** right-justified
  (within 2 pt, `Layout.isRightJustified`). A window that sits on the right side but not flush
  with the edge grows from its **center**, so its right edge moves too, and the user has to fix
  it with move/drag.
- `extendLeft` always keeps the right edge where it is, so "make this wider toward the middle"
  is one key, wherever the window sits.

## 4. Tech constraints

- Same stack: Swift + AppKit, macOS 13+, SwiftPM, no new dependencies.
- Geometry stays pure and unit-tested in `SyzrCore` (`Sources/SyzrCore/Layout.swift`). The AX
  and AppKit glue in `Sources/Syzr` doesn't change, apart from one new handler case.
- `Layout` works in AppKit coordinates and `screen` is the display's `visibleFrame`. The left
  edge is `minX`.
- `WindowMover.perform` already resolves the window's own display, so multi-monitor needs no new
  code.
- `KeyCombo.parse` already accepts `shift` and `left`. `ctrl+option+cmd+shift+left` is a
  different combo from `moveLeft`'s `ctrl+option+cmd+left` (Carbon treats the modifier masks as
  distinct), so both register.

## 5. How it works

### Geometry: `Layout.frame(after: .extendLeft, window:, screen:, stepPercent:)`

`frame(after:)` already computes `fitted = fitHorizontally(window, in: screen)` and the
width-based `step` for every action. `extendLeft` uses both as they are:

1. `newLeft = max(fitted.minX - step, screen.minX)`
2. `width = fitted.maxX - newLeft`
3. `withHorizontal(fitted, x: newLeft, width: width)`, then the existing `rounded(_:)`.

That is one new `case .extendLeft:` plus a ~3-line `extendLeft(_:in:by:)` helper next to `grow`.
No shared "edge" abstraction.

Behavior that follows:

| Start state | Result |
|---|---|
| Room to the left ≥ step | left edge moves left by step, right edge fixed |
| Room to the left < step | left edge clamps to `screen.minX` |
| Left edge already at `screen.minX` | no change (no-op; does not spill right) |
| Window right-justified | same as `grow` on a right-justified window: grows leftward |
| Window wider than the screen | `fitHorizontally` fits it to the screen; nothing left to extend |
| Window hanging off the right edge | `fitHorizontally` pulls it back on-screen first, then extends |
| Window on a secondary display | same rules against that display's `visibleFrame` (can have negative `minX`) |

- y and height don't change.
- The `minWidth` floor (200) doesn't apply: this action only makes windows wider.

### "When on the right side of the screen"

Assumption (flag in review if wrong): the ticket's parenthetical describes the main use case,
not a precondition. `extendLeft` works the same wherever the window is. Gating it on "window is
in the right half" would add a rule that is hard to predict (what about a centered window?) and
gives nothing over the always-on version.

### Binding and dispatch

- `WindowAction`: add `extendLeft`. `HotKeyAction`: add `extendLeft` (after `moveRight`, so
  duplicate-resolution order stays readable).
- `Config.defaultJSON`: add `"extendLeft": ["ctrl+option+cmd+shift+left"]`. No other default
  uses this combo, so `uniqueBindings()` won't drop it.
- `main.swift` `handler(for:)`: `case .extendLeft: return { [unowned self] in run(.extendLeft) }`.
- The `WindowAction` and `HotKeyAction` switches are exhaustive, so the compiler flags anything
  missed.

### Existing configs

Same rule as #3 and #7 (user decision 2026-12-11): an action **missing from `bindings` gets no
hotkey**. No change to `Config` parsing.

- Fresh installs, and anyone who deletes their config, get ⌃⌥⌘⇧← from `defaultJSON`.
- Existing users add `"extendLeft": ["ctrl+option+cmd+shift+left"]` to `bindings` and choose
  Reload Config. Put this line in the PR description.

### Merge coordination

Tickets #7, #8, #9 and #10 also add cases to `WindowAction`, `HotKeyAction`,
`Config.defaultJSON` and `handler(for:)`. Expect textual conflicts in those lists. Whoever
merges later rebases onto `main` and keeps every case. Watch the trailing comma in the JSON
literal.

## 6. Acceptance criteria

- [ ] `extendLeft` exists in `WindowAction` and `HotKeyAction`; the config name is `"extendLeft"`.
- [ ] A fresh install binds ⌃⌥⌘⇧← to `extendLeft`; the binding can be changed in `config.json`
      and picked up with Reload Config.
- [ ] Step = mode % × `visibleFrame.width`, rounded (same step as `grow`).
- [ ] The right edge stays fixed and the left edge moves left by the step.
- [ ] The left edge is clamped to `visibleFrame.minX`. If it's already there, nothing changes.
- [ ] A window wider than the screen, or hanging off it, is fitted to the screen first.
- [ ] y and height don't change.
- [ ] Works on the display the window is on (multi-monitor, including a display left of the
      primary).
- [ ] ⌃⌥⌘← (`moveLeft`) still works and is not affected.
- [ ] An existing config without `"extendLeft"` loads with no error; `extendLeft` is unbound and
      every other binding works as before.

## 7. Tests

Unit tests (`Tests/SyzrCoreTests/LayoutTests.swift`, new `@Suite struct ExtendLeft`), screen
1000×800 at origin, 10 % (step = 100):
- right-side, not flush: x=500, w=300 → x=400, w=400 (right edge stays 800)
- right-justified: x=700, w=300 → x=600, w=400
- clamp: x=50, w=300 → x=0, w=350
- already at left: x=0, w=500 → unchanged
- wider than screen: w=1200 → x=0, w=1000
- off the right edge: x=800, w=300 → fitted to x=700, then x=600, w=400
- secondary screen at `(-1000, 0, 1000, 800)`: same deltas relative to that screen
- y and height unchanged in every case above

Config tests (`ConfigTests.swift`):
- `Config.defaults` has `extendLeft` → `ctrl+option+cmd+shift+left`, and it is distinct from
  `moveLeft`'s combo (both survive `uniqueBindings()`)
- an old config whose `bindings` lacks `extendLeft` loads, and `extendLeft` has no binding

Manual check:
- a browser window on the right half, not flush: press ⌃⌥⌘⇧← several times; the left edge walks
  left until the screen edge, the right edge never moves.
- ⌃⌥⌘← still moves the window left.
- second display arranged left of the primary: same behavior.

## 8. Out of scope

- Extend right (⌃⌥⌘⇧→, right edge moves, left edge fixed). Natural mirror; no ticket yet. If
  it's wanted, it's one more 3-line case.
- Shrinking from the left edge.
- Showing bindings in the menu (ticket #12 covers a settings window).

## 9. Design needed?

No. No new UI, menu item or visual state: a hotkey plus geometry. → Development.

## 10. Risks / notes

- If another app owns ⌃⌥⌘⇧←, Carbon registration fails; `extendLeft` is logged and stays
  unbound, as for every other action.
- Apps with a max width or width snapping (terminals) may land a few points short; the next press
  still works.

## Open questions

None. One assumption recorded (§5, "When on the right side of the screen").
