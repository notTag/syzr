# PRD — Center width setting (Ticket #26)

Branch: `t26-create-a-setting` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t26`
Status after PRD: → Design (new control row in Settings > General, see §8)

## 1. What we're building

A "Center width" setting in Settings > General. It sets how wide the Center shortcut (⌃⌥⌘C) makes
the window, as a percent of the usable screen width. The window stays full height and centered.
The value is stored in `config.json` as a new optional top-level key, `"centerWidth"`.

Today the width is a constant: `Layout.centerWidthFraction = 0.52` (`Sources/SyzrCore/Layout.swift:10`).

## 2. Who it's for

SYZR users who use Center and want a different column width than 52%. Examples: wider for
coding on an ultrawide display, narrower for reading.

## 3. Problem it solves

52% is hardcoded. Changing it means building from source. Every other sizing knob (modes,
shortcuts) is already in `config.json` and Settings. Center is the odd one out.

## 4. Requirements

### 4.1 Config (`Sources/SyzrCore/Config.swift`, `ConfigEditing.swift`)

- New stored property `Config.centerWidth: Int`, an integer percent.
- `topLevelKeys` gains `"centerWidth"`.
- Parse in `init(root:)` like `modes`: `root["centerWidth"].map(parseCenterWidth) ?? 52`.
  - Use the existing `exactInteger`. Valid range `10...100`.
  - Not an integer, or out of range → `ConfigError("must be an integer from 10 to 100").at("centerWidth")`,
    which reads `centerWidth: must be an integer from 10 to 100`.
- Absent key → 52. Existing configs behave exactly as today. No migration.
- Range lives in one place, e.g. `Config.centerWidthRange = 10...100` and `Config.defaultCenterWidth = 52`,
  shared by the parser and the Settings control.
- `Config.defaultJSON` gains `"centerWidth": 52` after `"modes"`, so fresh installs show the key.
- `serialized()` always writes `"centerWidth": N` as its own line after the `modes` line.
  Writing it even at 52 keeps the file self-describing and the output deterministic.
- The internal `init(modes:bindings:)` in `ConfigEditing.swift` gains `centerWidth`.
  `replacingCombos` and `resettingBindings` must carry the current `centerWidth` through.
  Add `withCenterWidth(_:) -> Config` for the Settings edit.

### 4.2 Layout (`Sources/SyzrCore/Layout.swift`)

- Delete `centerWidthFraction`.
- `frame(after:window:screen:stepPercent:)` gains `centerWidthPercent: Int`.
  `centerColumn(in:widthPercent:)` computes `(screen.width * CGFloat(widthPercent) / 100).rounded()`,
  same style as the existing step math.
- At 100% the result equals the screen frame horizontally. That is expected.
- `recenterIfWidthRefused` in `FocusedWindow.swift` needs no change: it already recenters whatever
  width the app accepted.

### 4.3 Wiring (`Sources/Syzr/main.swift`, `FocusedWindow.swift`)

- `WindowMover.perform(_:stepPercent:)` gains `centerWidthPercent:` and passes it to `Layout.frame`.
- `AppDelegate.run(_:)` passes `activeConfig.centerWidth`. `activeConfig` already falls back to the
  last good config or defaults, so a bad value never reaches Layout.
- Takes effect on the next Center press. No relaunch, no hotkey re-registration.

### 4.4 Settings UI (`Sources/Syzr/GeneralPane.swift`)

- New card above "Configuration file", using the existing `SettingRow` + `.settingsCard()`:
  - Title "Center width", detail "Width the Center shortcut uses."
  - Control: number `TextField` + `Stepper` (step 1), `%` suffix, range 10–100.
- Edits go through `SettingsModel.save` with `config.withCenterWidth(n)`, the same path keybinding
  edits use (`ConfigFile.save` then `reloadConfig`). Save failures surface via the existing
  `saveError`.
- Typed values commit on Return or focus loss, clamped to 10–100. Non-numeric input reverts to the
  current value.
- `.disabled(model.isReadOnly)` while a config problem is showing, matching the Keybindings pane.

### 4.5 Center explanation (`ConfigEditing.swift`, `InfoTip.swift`)

- `explanation` is a computed property with no config access today. Change it to
  `explanation(centerWidth: Int) -> String`; only `.center` uses the value:
  "Centers the window at N% of the screen width and full height."
- `InfoIcon` passes `model.config.centerWidth` (both `accessibilityValue` and the visible tip).

### 4.6 Docs

- `feature-map.md` line 14: "center column (52% width…)" → "center column (Center width setting,
  default 52%, full height)" and list the new General row on line 42.

## 5. Acceptance criteria

1. General pane shows "Center width" at 52% on a config without the key.
2. Set to N%, press ⌃⌥⌘C → window is N% of the usable screen width, full height, centered.
3. Value is saved as `"centerWidth": N` in `config.json`, survives relaunch and Reload Config.
4. A config with no `centerWidth` key behaves exactly as today (52%).
5. `"centerWidth": 5`, `101`, `52.5`, `"52"` or `true` → problem banner shows
   `centerWidth: must be an integer from 10 to 100`, app uses last good config or defaults.
6. Center info tip and its VoiceOver value show the configured percent.
7. Control is disabled while the problem banner is showing.

## 6. Tests

- `ConfigTests`: absent key → 52; valid value (e.g. 70); bounds 10 and 100 accepted; 9, 101,
  52.5, string, bool rejected with the message above; `defaultJSON` parses to 52.
- `ConfigEditingTests`: `serialized()` round-trip keeps `centerWidth`; `replacingCombos` and
  `resettingBindings` keep it; `withCenterWidth` changes only it.
- `ConfigEditingTests:138` (`centerExplanationMatchesLayout`): rewrite to check
  `explanation(centerWidth: 70)` contains "70%" (the constant it reads is deleted).
  `everyActionHasItsOwnExplanation` passes a width.
- `LayoutTests`: center at 70% on a known screen; existing `Center` suite cases
  (`LayoutTests.swift:295`) pass 52 explicitly. Every other `Layout.frame` call in tests gets the
  new argument too: keep it required (no default), so a missed call site fails to compile.

## 7. Out of scope

- Center height (stays full height).
- Per-display center widths.
- Any change to the Center shortcut combo or other actions.

## 8. Design

Needs Design under the board rule: new visible control in Settings > General. Scope is small.
Decide:
- Row placement: own card above "Configuration file" (proposed) or inside an existing card.
- Field + Stepper layout, field width, where the `%` sits.
- Whether to commit on every stepper click (proposed: yes) and on Return/blur for typed input.

## 9. Open questions

None.
