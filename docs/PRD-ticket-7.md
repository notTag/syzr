# PRD — Extend window upward, ⌘⌥⇧↑ (Ticket #7)

Branch: `t7-cmd-option-shift` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t7`
Next lane: Development. No design pass needed: this is a hotkey with no new UI (§9).
Builds on: `docs/PRD-ticket-1.md` (v1) and `docs/PRD-ticket-3.md` (config file). Both are merged.
Sibling: ticket #8 (⌘⌥⇧↓, extend downward) mirrors this one. Build the shared geometry once (§5).

## 1. What we're building

A new window action, `extendUp`. Pressing ⌘⌥⇧↑ makes the focused window taller by moving its
**top edge up** one step. The bottom edge stays put. The step is the active mode's percent of the
screen's usable **height**.

- Config name: `extendUp`, in `WindowAction`, `HotKeyAction` and `Config.defaultJSON`
- Default binding: `cmd+option+shift+up`. This is ⌘⌥⇧, not the ⌃⌥⌘ used by every other default.
  Users can rebind it in `config.json` like any other action.

## 2. Who it's for

SYZR users who size windows from the keyboard. Today they can resize width (grow and shrink) and
jump to full height, but they can't add height bit by bit. A typical case: a terminal or editor
docked to the bottom half that needs to be a little taller without filling the whole column.

## 3. Problem it solves

- Height today is all or nothing (`fullHeight`), or a mouse drag.
- Width already has stepped resizing. Height should work the same way, with the same modes, so the
  user doesn't have to learn a second model.

## 4. Tech constraints

- Same stack: Swift + AppKit, macOS 13+, SwiftPM, no new dependencies.
- Geometry stays pure and unit-tested in `SyzrCore` (`Layout.swift`). The AX and AppKit glue in
  `Sources/Syzr` doesn't change, apart from one new handler case.
- Coordinates: `Layout` works in AppKit coordinates (y points up), and `screen` is the
  `visibleFrame` (below the menu bar, above the Dock). So the **top** edge is `maxY`, and
  "extend up" means increasing `maxY` while `minY` stays fixed.
- `WindowMover.perform` already picks the window's own display (`Displays.indexOfDisplay`) and
  passes that display's `visibleFrame`, so multi-monitor support needs no new code.

## 5. How it works

### Geometry: `Layout.frame(after: .extendUp, window:, screen:, stepPercent:)`

1. **Vertical step** = `(screen.height × stepPercent / 100).rounded()`.
   The width-based `step` stays as it is for the horizontal actions. Compute the height step
   separately, for the vertical actions only.
2. **Fit vertically first** with a new `fitVertically(_:in:)`, the vertical twin of
   `fitHorizontally`:
   - `height = min(window.height, screen.height)`
   - `y = clamp(window.minY, screen.minY ... screen.maxY - height)`
   - x and width are copied unchanged.
3. **Extend**: `newTop = min(fitted.maxY + step, screen.maxY)`, then
   `height = newTop - fitted.minY`, then `y = fitted.minY`.
4. Round the result with the existing `rounded(_:)`.
5. **x and width come from the original `window`**, not from `fitHorizontally`. This follows the
   AC "width and x untouched" and works the way `fullHeight` already does. Don't run
   `fitHorizontally` for this action.

Behavior that follows from these rules:

| Start state | Result |
|---|---|
| Room above ≥ step | top moves up by step, bottom fixed |
| Room above < step | top clamps to `screen.maxY` |
| Top already at `screen.maxY` | no change (no-op; does **not** spill downward, that is #8's job) |
| Window taller than screen | fitted to the screen height (top = `screen.maxY` or bottom = `screen.minY`); nothing further to extend |
| Window partly below `screen.minY` | `fitVertically` moves it up so the bottom sits on `screen.minY`, then the top extends |
| Window on a secondary display | same rules, using that display's `visibleFrame` (it can have a non-zero or negative `minY`) |

Code-shape hint for #8: put `fitVertically` and the height step in one place, so that
`extendDown` only adds its own 3-line case (top fixed, `newBottom = max(minY - step, screen.minY)`).
Don't build a generic "edge" abstraction for two cases.

**Coordinating with #8** (PRD: `docs/PRD-ticket-8.md` on `t8-cmd-option-shift`): both tickets
touch the same files (`Layout.swift`, `Config.swift`, `main.swift`, and the tests) and need the
same vertical step and `fitVertically`. Whichever ticket merges **second** rebases onto `main`
and reuses the first ticket's step and fit code instead of adding its own copy.

### Binding and dispatch

- `HotKeyAction`: add `extendUp`.
- `Config.defaultJSON`: add `"extendUp": ["cmd+option+shift+up"]`. `KeyCombo.parse` already
  accepts `cmd`, `option`, `shift` and `up`, and the combo includes a non-shift modifier.
- `main.swift` `handler(for:)`: `case .extendUp: return { [unowned self] in run(.extendUp) }`.
- Because `WindowAction` and `HotKeyAction` switches must be exhaustive, the compiler flags any
  place that's missed.

### Existing configs (see Open Question 1)

Every install since ticket #3 has a `config.json` with a full `bindings` object, written on first
launch. Under #3's rule, an action that is **missing from `bindings` gets no hotkey**
(`Config.parseBindings` does a `continue` on a missing key). So under the current code, **no
existing user gets ⌘⌥⇧↑** unless they add the line by hand or delete their config. That
contradicts this ticket's AC ("existing configs without `extendUp` get the default binding").

Default this PRD takes (pending OQ1): **an action key that is absent from `bindings` → that
action's default combos. An explicit `[]` → unbound.**
- Change: in `parseBindings`, when the key is missing, append that action's bindings from
  `Config.defaults` instead of skipping it. `init(root:)` already falls back to `Self.defaults`
  for `modes`, so this matches existing code. This is safe while `defaultJSON` lists every action;
  a config test should guard that.
- Side effect: it changes a merged #3 rule. "Remove `fill` from `bindings` to unbind it" becomes
  "set `"fill": []`". Update the #3 test or acceptance item to match, and change the
  `PRD-ticket-3.md` wording.

## 6. Acceptance criteria

- [ ] `extendUp` exists in `WindowAction` and `HotKeyAction`; the config name is `"extendUp"`.
- [ ] A fresh install binds ⌘⌥⇧↑ to `extendUp`, and the binding can be changed in `config.json` and
      picked up with Reload Config.
- [ ] Step = mode % × `visibleFrame.height`, rounded.
- [ ] The bottom edge stays fixed and the top edge moves up by the step.
- [ ] The top is clamped to `visibleFrame.maxY` (below the menu bar). If the top is already there,
      nothing changes.
- [ ] A window taller than the screen is first fitted to the screen height.
- [ ] x and width don't change.
- [ ] Works on the display the window is on (multi-monitor, including a display arranged
      above or below the primary).
- [ ] An existing config without `"extendUp"` gets the default binding (per OQ1 resolution).

## 7. Tests

Unit tests (`Tests/SyzrCoreTests/LayoutTests.swift`, new `@Suite struct ExtendUp`), with
screen 1000×800 and 10 % steps (step = 80):
- normal grow: y=100, h=400 → y=100, h=480
- clamp at top: y=100, h=650 → h=700 (top = 800)
- already at top: y=400, h=400 → unchanged
- taller than screen: h=900 → y=0, h=800
- partly below the screen: y=-50, h=400 → y=0, h=480
- non-primary screen: screen at `(1000, -300, 1000, 800)` gives the same deltas relative to that
  screen's `minY`/`maxY`
- x and width unchanged in every case above

Config tests (`ConfigTests.swift`):
- `Config.defaults` contains `extendUp` → `cmd+option+shift+up`
- an old config with a `bindings` object that doesn't have `extendUp` still loads, and (per OQ1)
  `extendUp` gets the default combo
- `"extendUp": []` → unbound
- every `HotKeyAction` case appears in `defaultJSON`, which guards the fallback

Manual check (real windows):
- single monitor: a Terminal window at half height. Press ⌘⌥⇧↑ several times; the top climbs
  until it reaches the menu bar, then stops.
- multi-monitor: the same on a second display, including one arranged above the primary.
- an app with a maximum height or fixed height (e.g. System Settings) doesn't crash or jump;
  the AX set is best effort, as for the other actions.

## 8. Out of scope

- Shrinking height (no ticket yet)
- Extending downward: ticket #8
- Showing the binding in the menu. The menu doesn't list hotkeys today.
- Detecting conflicts with other apps' shortcuts

## 9. Design needed?

No. There is no new UI, menu item or visual state. The feature is a hotkey and some geometry. →
Development.

## 10. Risks / notes

- ⌘⌥⇧↑ is a global Carbon hotkey, so while SYZR runs it takes the combo from every app. Some
  editors bind ⌘⌥⇧↑ (multi-cursor or line operations). Users can rebind it; we keep the AC
  default.
- If Carbon registration fails because another app owns the combo, `extendUp` is logged and
  stays unbound. This is the same behavior as today, no new work.
- Some apps snap sizes to cell grids (terminals). The result can be a few points short of
  `visibleFrame.maxY`. That's acceptable, and the next press still works.

## Open questions

1. **Missing action keys in an existing `config.json`**: should an action that is absent from
   `bindings` fall back to its default (needed for existing users to get ⌘⌥⇧↑, and for #8's
   ⌘⌥⇧↓), with only `[]` meaning unbound? That reverses #3's rule that "missing = unbound". The
   other choice is to keep #3's rule, so existing users add `"extendUp"` by hand or regenerate
   their config. This PRD assumes the **fallback** answer.
