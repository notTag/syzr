# PRD — Extend window right, ⌃⌥⌘⇧→ (Ticket #16)

Branch: `t16-add-extend-right` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t16`
Next lane: Development. No design pass needed (§9).
Builds on: `docs/PRD-ticket-11.md` (`extendLeft`). This is its mirror image.

## 1. What we're building

A new window action, `extendRight`. ⌃⌥⌘⇧→ makes the focused window wider by moving its **right
edge right** one step. The left edge stays put. The step is the active mode's percent of the
screen's usable width, the same step `grow` and `extendLeft` use.

- Config name: `extendRight`
- Default binding: `ctrl+option+cmd+shift+right`, changeable in Settings and `config.json`
- Settings label: "Extend right"

## 2. Who it's for

SYZR users who keep a window on the left or in the middle of the screen (an editor, a terminal)
and want it wider toward the right without its left edge moving.

## 3. Problem it solves

- `grow` (⌃⌥⌘=) keeps the left edge fixed only when the window is already flush with the left of
  the screen (within 2 pt). Anywhere else it grows from the center, or leftward if the window is
  flush right, so the left edge moves.
- `extendLeft` (⌃⌥⌘⇧←) covers the other side only. Up, down and left can each be extended today;
  right can't.

## 4. Tech constraints

- Swift + AppKit, SwiftPM, no new dependencies.
- Geometry stays pure and unit-tested in `SyzrCore`.
- `Layout` works in AppKit coordinates against the display's `visibleFrame`. The right edge is
  `maxX`.
- `KeyCombo.parse` already accepts `shift` and `right`. No other default uses this combo.

## 5. How it works

### Geometry (`Sources/SyzrCore/Layout.swift`)

`frame(after:)` already computes `fitted` and the width-based `step`. Use both, as `extendLeft`
does:

1. `newRight = min(fitted.maxX + step, screen.maxX)`
2. `width = newRight - fitted.minX`
3. `withHorizontal(fitted, x: fitted.minX, width: width)`, then the existing `rounded(_:)`

That is one enum case, one switch case and a small `extendRight(_:in:by:)` helper next to
`extendLeft`. No shared "edge" abstraction.

| Start state | Result |
|---|---|
| Room to the right ≥ step | right edge moves right by step, left edge fixed |
| Room to the right < step | right edge stops at `screen.maxX` |
| Right edge already at `screen.maxX` | nothing changes |
| Window flush left | same as `grow` there: grows rightward |
| Window wider than the screen | fitted to the screen; nothing left to extend |
| Window hanging off the left | pulled back on-screen first, then extended |
| Window hanging off the right | pulled back on-screen, so it is flush right; nothing left to extend |
| Window on another display | same rules against that display's `visibleFrame` |

The left edge is fixed for any window that starts on-screen. The two "hanging off" rows and
the too-wide row are the only cases where it moves, because the window is fitted first.

### Binding and dispatch

- `Sources/SyzrCore/Config.swift`: add `extendRight` to `HotKeyAction` right after `extendLeft`,
  and `"extendRight": ["ctrl+option+cmd+shift+right"]` to `defaultJSON` in the same position.
- `Sources/Syzr/main.swift`, `handler(for:)`:
  `case .extendRight: return { [unowned self] in run(.extendRight) }`.
- Settings needs no code: it lists `HotKeyAction.allCases` and derives the label from the name.

### When the app refuses the new width

No change expected in `Sources/Syzr/FocusedWindow.swift`. `extendLeft` needs
`restoreRightEdgeIfWidthRefused` because it moves the window's origin. `extendRight` keeps the
origin, and `setAccessibilityFrame` sets the origin again after the size, so a refused width
should only leave the right edge short. This is reasoned from the code, not tested: confirm it by
hand (§7).

### Existing configs

An action missing from `bindings` has no hotkey (rule from #3). Fresh installs get ⌃⌥⌘⇧→.
Existing users turn it on in Settings, or add
`"extendRight": ["ctrl+option+cmd+shift+right"]` to `bindings` and choose Reload Config. Put that
line in the PR description. #13 covers changing the rule.

### Docs

Update the defaults line in `feature-map.md` ("⇧← extend left #11") to include
"⇧→ extend right #16".

## 6. Acceptance criteria

- [ ] `extendRight` exists in `WindowAction` and `HotKeyAction`, right after `extendLeft`.
- [ ] A fresh install binds ⌃⌥⌘⇧→ to it; it can be changed in Settings and in `config.json`.
- [ ] Settings shows it as "Extend right", below "Extend left".
- [ ] The right edge moves right by mode % × `visibleFrame.width`, rounded. For an on-screen
      window the left edge, y and height don't change.
- [ ] The right edge stops at `visibleFrame.maxX`. If it is already there, nothing changes.
- [ ] A window wider than the screen, or hanging off it, is fitted to the screen first.
- [ ] It works on the display the window is on, including one left of the primary.
- [ ] If the app refuses the new width, the left edge still stays where it was.
- [ ] `moveRight` (⌃⌥⌘→) and `extendLeft` (⌃⌥⌘⇧←) behave as before.
- [ ] A config without `"extendRight"` loads with no error and leaves it unbound.
- [ ] `feature-map.md` lists the new default.

## 7. Tests

`Tests/SyzrCoreTests/LayoutTests.swift`, new `@Suite struct ExtendRight`, screen 1000×800 at the
origin, 10 % (step = 100):

| Case | Start x, width | Expected x, width |
|---|---|---|
| left side, not flush | 200, 300 | 200, 400 |
| flush left | 0, 300 | 0, 400 |
| clamps at right edge | 650, 300 | 650, 350 |
| already at right edge | 500, 500 | 500, 500 |
| wider than screen | -100, 1200 | 0, 1000 |
| hanging off left | -100, 300 | 0, 400 |
| hanging off right | 800, 300 | 700, 300 |
| screen at (-1000, 0) | -800, 300 | -800, 400 |
| screen at (-1000, 0), clamps | -350, 300 | -350, 350 |

Plus one test that y and height are unchanged.

`Tests/SyzrCoreTests/ConfigTests.swift`, mirroring the two `extendLeft` tests:
- the default `extendRight` and `moveRight` combos are distinct and both survive
  `uniqueBindings()`
- a config whose `bindings` lacks `extendRight` loads and leaves it unbound

Run with `scripts/test.sh`.

Manual check:
- A window in the middle of the screen: press ⌃⌥⌘⇧→ repeatedly. The right edge walks to the
  screen edge and stops; the left edge never moves.
- A terminal that snaps its width to whole columns: the left edge never moves.
- ⌃⌥⌘→ still moves and ⌃⌥⌘⇧← still extends left.
- A display left of the primary, if one is available.

## 8. Out of scope

- Shrinking from either edge.
- Turning new shortcuts on automatically for existing configs (#13).
- Grouping the Extend shortcuts in Settings (#17). That ticket should include `extendRight`.

## 9. Design needed?

No. The only visible change is one more row in an existing Settings list, built by existing code.

## 10. Risks / notes

- #17 may touch the same `HotKeyAction` list. Whoever merges second keeps every case.
- If another app owns ⌃⌥⌘⇧→, registration fails and the action stays unbound, as for any other
  action.

## Assumptions

- `extendRight` works wherever the window sits, not only on the left side. Same rule as
  `extendLeft`.

## Open questions

None.
