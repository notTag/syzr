# PRD — Center window hotkey ⌃⌥⌘C (Ticket #9)

> Change 2026-12-11: base modifier is ⌃⌥⌘ (`ctrl+option+cmd+c`), same as every other default. ⌘⌥⇧ dropped.

Branch: `t9-cmd-option-shift` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t9`
Status after PRD: → Development (no design pass needed, see §8)
Builds on: `docs/PRD-ticket-1.md` (window math), `docs/PRD-ticket-3.md` (config + bindings)

## 1. What we're building

A new window action, `center`, bound by default to ⌃⌥⌘C (`ctrl+option+cmd+c`). One press puts
the focused window in a centered column on its screen:
- width = 52% of the screen's visible width (rounded to whole points)
- height = 100% of the visible height (menu bar and Dock excluded)
- horizontally centered on the visible frame

It is an absolute layout: the result depends only on the screen, never on the window's current
frame or on the active mode step.

## 2. Who it's for

SYZR users on wide or ultrawide displays who want a single focused window in a comfortable
reading/writing column in the middle of the screen, without nudging width with grow/shrink and
moving it by hand.

## 3. Problem it solves

Today getting a centered column takes several presses (fill, then shrink N times, which keeps the
window centered only if it is not edge-justified) and the end width depends on the mode step. The
user wants one reproducible "center column" position in a single keystroke.

## 4. How it works

### 4.1 Layout (`Sources/SyzrCore/Layout.swift`)
- Add `case center` to `WindowAction`.
- `Layout.frame(after: .center, window:, screen:, stepPercent:)` returns:
  ```
  width = (screen.width * 0.52).rounded()
  x     = screen.midX - width / 2
  frame = CGRect(x: x, y: screen.minY, width: width, height: screen.height)
  ```
  then the existing `rounded(_:)` pass (x may land on .5).
- `screen` is the same visible-frame rect `fill` already receives; screen choice is unchanged
  (`Displays.indexOfDisplay(holding:among:)`: center point, else largest overlap).
- Ignores `window` and `stepPercent`. No `fitHorizontally` needed.
- 52% is a named constant (`centerWidthFraction = 0.52`), not config.
- If the app refuses that width (minimum or fixed size), the window is re-centered using the width
  it actually took, never starting left of the visible frame.

### 4.2 Config (`Sources/SyzrCore/Config.swift`)
- Add `case center` to `HotKeyAction`, **last** in case order (duplicate-combo rule is "first in
  action order wins", so appending keeps every existing binding's priority).
- `Config.defaultJSON` gains `"center": ["ctrl+option+cmd+c"]`.
- Key parser already supports `c` and `ctrl/option/cmd`; no `KeyCombo` changes.

### 4.3 Wiring (`Sources/Syzr/main.swift`)
- `handler(for:)` gains `case .center: return { [unowned self] in run(.center) }`.
- `HotKeys.swift` needs no change (registration is generic over bindings).

### 4.4 Behavior rules (inherited, no new code)
- No focused window / no Accessibility trust → same no-op as other window actions.
- Combo already registered by another app (Carbon `RegisterEventHotKey` fails) → logged, skipped,
  other hotkeys still register (#3).
- Rebind/unbind via `config.json` + Reload Config like any action.
- Existing `config.json` files (written on first launch by #3) have no `center` key → action is
  unbound there (#3 rule: missing action = unbound). User adds the line, or deletes the file to
  regenerate defaults. No auto-migration.

## 5. Acceptance criteria

- [ ] `WindowAction.center` + `HotKeyAction.center` exist; `center` is last in `HotKeyAction`
- [ ] `Layout.frame(after: .center…)` returns width = round(52% visible width), full visible
      height, x = midX − width/2, rounded
- [ ] Result is identical regardless of input window frame and `stepPercent`
- [ ] `Config.defaultJSON` binds `center` to `ctrl+option+cmd+c`; defaults parse
- [ ] Fresh config: ⌃⌥⌘C centers the focused window on primary and secondary displays
- [ ] Rebinding / removing `center` in config.json + Reload Config takes effect
- [ ] `feature-map.md` lists the action and default combo

## 6. Tests

`Tests/SyzrCoreTests/LayoutTests.swift`:
- primary screen, e.g. visible `(0, 25, 1440, 875)` → `(346, 25, 749, 875)`
  (1440 × 0.52 = 748.8 → 749; x = 720 − 374.5 = 345.5 → 346)
- offset secondary screen, e.g. visible `(1440, 0, 2560, 1415)` →
  width 1331 (2560 × 0.52 = 1331.2), x = 2720 − 665.5 = 2054.5 → 2055 → `(2055, 0, 1331, 1415)`
- same result for two different starting windows and two step percents

`Tests/SyzrCoreTests/ConfigTests.swift`:
- `DefaultConfig.matchesV1Registrations` must append `[kVK_ANSI_C, hyper]`
  (rename test if desired; it currently asserts the exact default list and will fail otherwise)
- `Config.defaults.uniqueBindings().duplicates` stays empty

Note: `CGFloat.rounded()` uses `.toNearestOrAwayFromZero`, so x.5 rounds up for
positive coordinates — expected values above assume that.

## 7. Out of scope

- Configurable width/height percentages (own ticket if wanted)
- Vertical centering at < 100% height
- Other presets (halves, thirds)
- Menu item for the action (window actions are hotkey-only)
- Migrating existing config.json files

## 8. Design

Not needed. No UI surface: one hotkey and one config key; menu bar is unchanged.

## 9. Risks

- ⌃⌥⌘C shares the ⌃⌥⌘ base of every other default; `c` is unbound there, so no internal
  conflict. Another app holding ⌃⌥⌘C → logged + skipped (#3), rebindable via config.
