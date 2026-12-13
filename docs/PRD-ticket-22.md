# PRD — Ticket #22: Default keybindings should be active on launch

Labels: bug, hotkeys · Replaces #13 (close #13 as a duplicate when this ships)
Branch: `t22-default-keybindings-should` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t22`

## What we're building

A change to how SYZR reads `config.json`: an action with **no entry** in `bindings` gets its
**default shortcut**. An action with an **empty array** (`"restore": []`) stays off. Settings writes
every action every time it saves, so a cleared action is always saved as `[]`.

This reverses the "missing = unbound" rule from #3. In its place: **missing = default, `[]` = off**.

## Who it's for

- Anyone whose `config.json` came from a build before #7–#18 (reinstall and update both keep the file
  in `~/Library/Application Support/SYZR/`). This includes the reporter.
- Everyone who updates in the future: each new action added later works right away, with no migration.

## Problem it solves

Reported 2026-12-13: after installing, most shortcuts do nothing until you click **Reset** on each one.

Root cause (main @ d83eb1a):
- `ConfigFile.createIfMissing` only writes `Config.defaultJSON` when no file exists, so an old file stays.
- `Config.parseBindings` skips actions that aren't in `bindings`, so they're unbound.
- Older configs have no `extendUp`, `extendDown`, `extendLeft`, `extendRight`, `center`, `displayNext`,
  `displayPrevious` or `restore`.
- `serialized()` (`bindingsBlock`) leaves out actions with no combos, so a Settings save turns
  "cleared" into "missing". Once missing means default, that would bring cleared actions back. It has to
  change in the same PR.

## How it should work

### 1. Parsing: fill in missing actions (`Sources/SyzrCore/Config.swift`, `parseBindings`)

1. Parse every action that is in the file, as today. An action present with `[]` adds no bindings.
2. Then, for each `HotKeyAction` **not** in `bindingsByName` (in `allCases` order), append its default
   bindings **after** all of the user's bindings.
3. **Leave out any default combo that a user binding already uses.** The user's binding wins.
   - Why drop it instead of keeping it as a later duplicate: `replacingCombos` puts bindings back in
     `allCases` order and `serialized()` saves that order. A kept duplicate default could then come
     before the user's binding after the next Settings save, and win next launch through `uniqueBindings`
     first-wins. Dropping it at fill time makes the user's binding win across every reload and save.
   - So `uniqueBindings` stays the same. User bindings come first in the list and conflicting defaults
     are never in it.
4. If an action loses all its default combos this way, it is unbound in memory. Settings shows it as
   **None** with **Use default …**, the same as today.
5. **Watch for recursion:** `Config.defaults` is built by `parse(defaultJSON)`. Only read `Self.defaults`
   when an action is missing, or pass the default bindings in directly. `defaultJSON` lists every action,
   so parsing it never reaches the fill path. Keep it that way. Using `Self.defaults` while it is still
   being set up would deadlock or crash.
6. With no `bindings` key at all, behavior stays the same (`Self.defaults.bindings`). `"bindings": {}`
   now gets every default instead of none.

### 2. Saving: write every action (`Sources/SyzrCore/ConfigEditing.swift`, `bindingsBlock`)

- Write every `HotKeyAction.allCases` entry. An action with no combos is written as `"name": []`.
- Remove the `boundActions` filter and the `"bindings": {}` special case.
- Key alignment uses the longest action name across all actions.
- After a load, every action is either in the file or filled in, so "no combos in memory" always means
  off. No new field on `Config` is needed.

### 3. Launch, reload and file handling: no changes

- `createIfMissing` stays the same: it writes the full `defaultJSON` when no file exists.
- `load` stays the same. Defaults are filled **in memory** only. `config.json` changes only when Settings
  saves (Reset, Use default, record, remove, Reset all), and that save writes every action.
- A broken file is never written to. The `Config error — using defaults / last good config` banner,
  the fallback and read-only Settings all stay as they are (`main.swift` `loadConfig`).

### 4. Settings UI: no changes

- Reset, Use default, remove and None look and act the same. Remove-last-combo now saves `[]`
  through the new serializer. Nothing to design.

## Acceptance criteria

- [ ] No `config.json`: one is written with every default, and all of them work on first launch.
- [ ] An action missing from an existing `config.json` gets its default on launch and on reload.
- [ ] An action cleared in Settings is saved as `[]` and stays off across relaunch, reload and update.
- [ ] Changed shortcuts are never touched.
- [ ] A default combo the user already uses for another action is not bound to the missing action. The
      user's binding stays active, including after any later Settings save.
- [ ] A broken `config.json` is never written to. The error banner and fallback work as today.
- [ ] Loading never writes the file. Only a Settings save does.
- [ ] `feature-map.md` line 38 ("Existing config.json files get no restore hotkey…") now describes
      missing = default and `[]` = off.

## Tests (SyzrCore, `Tests/SyzrCoreTests/`)

New:
- Missing action → default combos (for example an old config without `restore` → `ctrl+option+cmd+return`).
- `"restore": []` → unbound.
- Custom combo kept, and its default isn't added too.
- Default vs user conflict: `{"bindings": {"fill": ["ctrl+option+cmd+up"]}}` → `fill` keeps it,
  `extendUp` is unbound, and `uniqueBindings().duplicates` is empty.
- Saving that conflict and parsing it again gives the same config, and `fill` still owns the combo.
- `serialized()` writes every action. A cleared action is written as `[]`.
- Broken file untouched: `parse` of invalid JSON / unknown action still fails (the file-writing side
  lives in the app target; covered by `load` never writing, plus a manual check).

Existing tests that assert the old rule and must be changed to the new one:
- `ConfigTests.oldConfigWithoutExtendUpLeavesItUnbound`, `configWithoutExtendLeftLeavesItUnbound`,
  `configWithoutExtendRightLeavesItUnbound`, so missing now gives the default
- `ConfigTests.missingOrEmptyActionIsUnbound`: split it. Missing gives the default, `[]` stays off.
- `ConfigTests.missingModesKeepsDefaultModes`: `"bindings": {}` now gives the default bindings
- `ConfigEditingTests.resetKeepsModes`: still passes, but its input now gives the defaults anyway

## Known trade-off (no action needed)

Old builds wrote cleared actions by leaving them out of the file, so they look the same as never-set
actions. After this update, an action someone cleared in an older build comes back with its default. It
can be cleared again and stays off after that. The ticket accepts this ("missing → default").

## Out of scope

- Changing the default combos themselves (for example #23's grow change).
- Rewriting or migrating `config.json` on launch.
- Any Settings UI change.

## References

- `Sources/SyzrCore/Config.swift`: `defaultJSON`, `parseBindings`, `uniqueBindings`
- `Sources/SyzrCore/ConfigEditing.swift`: `serialized`, `bindingsBlock`, `replacingCombos`, `defaultCombos`, `resettingBindings`
- `Sources/Syzr/ConfigFile.swift`: `createIfMissing`, `load`, `save`
- `Sources/Syzr/main.swift`: `loadConfig`, `registerHotKeys`
- `Sources/Syzr/SettingsWindow.swift`: Reset / Use default / remove
- `docs/PRD-ticket-3.md`, `docs/PRD-ticket-7.md`, `docs/PRD-ticket-10.md`, `docs/PRD-ticket-12.md`
