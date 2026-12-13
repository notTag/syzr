# PRD: Group the Extend shortcuts in Settings (Ticket #17)

Branch: `t17-group-the-extend` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t17`
Status after PRD: → Design (the visible row order changes, see §7)

## 1. What we're building

A new row order for the Keyboard Shortcuts list in the Settings window, with every Extend action in
one unbroken run. It is a reorder only: no new actions, controls or default shortcuts.

## 2. Who it's for

SYZR users who view or change their shortcuts in the Settings window (#12).

## 3. Problem it solves

Extend left is the 6th row. Extend up and Extend down are the 10th and 11th, after Fill, Full height
and Center. Someone setting up the Extend shortcuts has to look in two places and can miss a row.

## 4. How it should work

| # | Today | After |
|---|---|---|
| 1 | Cycle mode | Cycle mode |
| 2 | Grow | Grow |
| 3 | Shrink | Shrink |
| 4 | Move left | Move left |
| 5 | Move right | Move right |
| 6 | Extend left | Extend left |
| 7 | Fill | **Extend up** |
| 8 | Full height | **Extend down** |
| 9 | Center | Fill |
| 10 | Extend up | Full height |
| 11 | Extend down | Center |
| 12 | Display next | Display next |
| 13 | Display previous | Display previous |
| 14 | Restore | Restore |

"Group" means adjacent rows in the existing list. There is no section header, extra spacing or
collapsible group.

### Side effects

- `config.json`: the next save from Settings writes `bindings` in the new order. Loading does not
  depend on key order, so existing files work unedited and are not rewritten until a save.
- Shared shortcuts: when two actions have the same shortcut, the first in action order is active.
  Extend up and Extend down now beat Fill, Full height and Center. The "Also used by …" and
  "Not active: duplicate" notes swap rows to match. This only affects configs where the user gave one
  of those pairs the same shortcut; the defaults have no duplicates.

## 5. Implementation notes

- `Sources/SyzrCore/Config.swift`
  - `HotKeyAction`: move `extendUp, extendDown` to directly after `extendLeft`.
  - `Config.defaultJSON`: move the `extendUp` and `extendDown` lines to match. Values stay the same.
- No change needed elsewhere. These all follow `HotKeyAction.allCases`:
  - `SettingsView` in `Sources/Syzr/SettingsWindow.swift` (rows)
  - `parseBindings` in `Config.swift` (binding order, so which duplicate wins)
  - `replacingCombos` and `bindingsBlock` in `Sources/SyzrCore/ConfigEditing.swift` (saved order)
- Leave `WindowAction` in `Layout.swift` alone. Its order is not shown to the user.

## 6. Acceptance criteria

- [ ] Settings rows appear in the "After" order in §4
- [ ] Each row still shows, records, resets and clears its own shortcut
- [ ] Default shortcuts and action names are unchanged; existing config files load without edits
- [ ] New test in `Tests/SyzrCoreTests/ConfigTests.swift`: the actions whose raw value starts with
      `extend` sit at consecutive positions in `HotKeyAction.allCases`. Matching on the prefix means
      the test also covers Extend right when #16 adds it
- [ ] `scripts/test.sh` passes
- [ ] Manual check: the Extend rows are adjacent in the Settings window

## 7. Design

The ticket has a UI component, so the lane rules send it to Design. The scope is small: confirm the
row order in §4 against the existing list styling. No new components, copy or visual styles.

## 8. Related tickets

- #16 (Extend right): its row goes directly after Extend left. Whichever ticket lands second puts it there.
- #15 (Settings sidebar): moves this list into a "Keybindings" pane. The order carries over.
- #18 (rename Fill): edits the same enum and JSON lines, so expect a small merge conflict.

## 9. Out of scope

- Adding Extend right
- Headers or grouping for other actions
- Changing any default shortcut

## 10. Open questions

None.
