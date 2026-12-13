# PRD — Change "Fill" to "Fullscreen" (Ticket #18)

Branch: `t18-change-fill-to` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t18`
Status after PRD: → Design (visible Settings copy, see §8)

## 1. What we're building

The action bound to ⌃⌥⌘F is shown as "Fullscreen" instead of "Fill". Wording only: the shortcut,
the window behavior and the `config.json` key stay as they are.

## 2. Who it's for

SYZR users who read or change shortcuts in the Settings window.

## 3. Problem it solves

"Fill" doesn't say what gets filled. "Fullscreen" names the result: the window takes the whole
usable screen.

## 4. How it works

### 4.1 Label

`HotKeyAction.label` (`Sources/SyzrCore/ConfigEditing.swift`) builds every label from the enum raw
value. Add an override that returns `"Fullscreen"` for `.fill`; every other action keeps the derived
label. One special case in `label` is enough, no label table.

Both places that show the name read `label`, so neither needs its own change:

- Action row — `ActionRow` in `Sources/Syzr/SettingsWindow.swift`
- Duplicate note, "Also used by Fullscreen" — `Config.duplicateNote` in `ConfigEditing.swift`

### 4.2 What must not change

- The enum case `HotKeyAction.fill` and its raw value. The raw value is the `config.json` key, and
  `Config.parseBindings` rejects unknown names, so a rename would make an existing config with
  `"fill"` fail to load (`unknown action "fill"`).
- `WindowAction.fill` and `Layout`: the window still fills the visible area, keeping the menu bar
  and Dock.
- Config error paths such as `bindings.fill[0]`. They name the key the user has to fix in the file.

### 4.3 Docs

`feature-map.md`, hotkey line: `F fill` → `F fullscreen`.

## 5. Out of scope

- Native macOS fullscreen in its own Space
- `fullscreen` as a config key, alias or migration
- Rewording older PRDs in `docs/`
- Regrouping Settings rows (#17)

## 6. Acceptance criteria

1. The Settings row for ⌃⌥⌘F reads "Fullscreen"; "Fill" no longer appears as an action name
2. The duplicate note reads "Also used by Fullscreen" when this action is the one sharing a shortcut
3. A config with a `"fill"` binding loads, and saving writes the key `"fill"`
4. The default shortcut and the resulting window frame are unchanged
5. All other action labels are unchanged
6. `feature-map.md` says `F fullscreen`

## 7. Verification

Automated, in `Tests/SyzrCoreTests/ConfigEditingTests.swift`, run with `scripts/test.sh`:

- `HotKeyAction.fill.label == "Fullscreen"` and `HotKeyAction.fill.rawValue == "fill"`
- Duplicate note: bind ⌃⌥⌘F to `.grow`, which comes before `.fill` in the action order, and expect
  `"Also used by Fullscreen"` on the `.grow` binding
- Existing label, round-trip and `fillMatchesScreen` tests still pass

Manual: open Settings and check that the row reads "Fullscreen" and its layout is intact.

## 8. Design decision

The change is visible in the Settings window, so it has a UI component and goes to Design under the
board's rule. The design scope is small: confirm the word "Fullscreen" in the existing row and
duplicate note. No new layout, control or state is needed.

Known trade-off for Design: on macOS, "full screen" usually means the native mode with its own
Space. The ticket title asks for "Fullscreen", so that is the wording specified here.

## 9. Open questions

None.
