# PRD: Turn on new shortcuts automatically for existing configs (Ticket #13)

Branch: `t13-turn-on-new` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t13`
Status after PRD: → Development (no UI change beyond what #12 already shows; skip Design)
Replaces: the "missing = unbound" rule from `docs/PRD-ticket-3.md` and `docs/PRD-ticket-7.md`
(Existing configs). Changes the save format from `docs/PRD-ticket-12.md` §6.5.

## 1. What we're building

A new rule for `bindings` in `config.json`:

| In `bindings` | Before (#3, #7, #12) | After (#13) |
|---|---|---|
| Action missing | Unbound | **Default combos** |
| `"action": []` | Unbound | Unbound (cleared on purpose) |
| `"action": ["…"]` | Those combos | Those combos (unchanged) |

Defaults are filled in **in memory** at parse time. SYZR still never writes `config.json` on
launch or Reload.

## 2. Who it's for

- **Anyone whose config predates an action.** Today that is every config written before #7–#11
  and #16 (`restore`, `center`, `extendUp`, `extendDown`, `extendLeft`, `extendRight`,
  `displayNext`, `displayPrevious`). Later, every config older than the next new action.
- **Settings window users (#12)**, whose cleared shortcuts must stay cleared.

## 3. Problem it solves

Found while testing #10: a pre-#7 config had none of the newer actions, so ⌃⌥⌘↩ and the rest
never registered and looked broken. New shortcuts only reached people who deleted their config or
found the action in Settings. The user decided on 2026-12-12 that new shortcuts turn on
automatically.

## 4. Decisions on the ticket's open points

| Question | Decision | Why |
|---|---|---|
| Missing action: always default, or only actions added after the original seven? | **Always default.** | No release has shipped (`gh release list` is empty, no git tags). The only way a missing key meant "deliberately off" was a hand edit or a Settings save since 2026-12-11, both on the owner's own builds. A per-action "introduced in" list would be permanent code for a one-time, near-empty case. Anyone affected clears the shortcut once more, and it then stays cleared as `[]`. |
| Apply defaults in memory, or write them into `config.json`? | **In memory.** | Keeps #3/#12's rule that launch and Reload never write the file, so a broken file can't be overwritten by accident. An action that stays missing also follows a changed default in a later release. |
| How is "cleared" stored? | **Empty array, `"action": []`.** | Already valid JSON for the existing schema (`[String]`), and `parseBindings` already accepts it. |
| New default combo already used by another action the user set? | **User's binding wins.** The filled-in default combo is dropped from memory. | Matches the ticket's AC. Dropping it (rather than relying on `uniqueBindings()` file order) keeps the filled-in default from ever beating an explicit binding. |

## 5. Tech constraints

- Swift, macOS 13+, SwiftPM, no dependencies. All logic in `SyzrCore`, unit tested.
- No new config keys, no version field, no migration.

## 6. How it works

### 6.1 Parsing (`Config.parseBindings`, `Sources/SyzrCore/Config.swift`)
- For each `HotKeyAction.allCases`:
  - key present → parse its combos exactly as today (`[]` gives no bindings);
  - key missing → note the action as **defaulted**.
- After all explicit bindings are parsed, add each defaulted action's
  `Config.defaults` bindings, **skipping any combo already used by an explicit binding**.
- `Config` gains `public let defaultedActions: Set<HotKeyAction>` (the actions that were missing
  from the file). `Config.defaults` has an empty set. A file with no `bindings` key at all keeps
  today's behavior (all defaults) and marks every action defaulted.
- Binding order stays `allCases` order, so `uniqueBindings()` and Settings rows don't change.

### 6.2 Saving (`Config.serialized` / `bindingsBlock`, `Sources/SyzrCore/ConfigEditing.swift`)
- Write every action that is **not** in `defaultedActions`, in `allCases` order.
  - Bound → its combos, as today (source text kept).
  - Unbound → `[]`. This replaces #12 §6.5 "unbound actions are left out".
- Actions in `defaultedActions` stay **missing**, so a Settings save never freezes a filled-in
  default into the file. They keep following future default changes.
- `replacingCombos(_:for:)` removes that action from `defaultedActions` (the user touched it, so
  it's explicit from now on, including a clear → `[]`).
- `resettingBindings()` writes every action explicitly with its defaults (empty
  `defaultedActions`), same file as `defaultJSON`.

### 6.3 Settings window (#12)
- No new UI. A defaulted action shows its default combo like any bound action.
- A defaulted action whose default was dropped for a conflict shows `None` and the existing
  `Use default ⌃⌥⌘…` button, which then flags the duplicate as today.

### 6.4 Broken config
- Unchanged: a file that fails to parse is never written; SYZR runs on the last good config or
  defaults, and Settings is read-only.

## 7. Acceptance criteria (refined)

1. A config whose `bindings` lacks an action registers that action's default combo(s) on launch
   and on Reload Config, without writing `config.json`.
2. `"action": []` leaves the action unbound after relaunch, Reload, and an app update.
3. Clearing a shortcut in Settings writes `"action": []`. It stays off after relaunch and Reload.
4. An action with explicit combos in the file keeps exactly those combos.
5. If an action's default combo is already used by an explicit binding of another action, the
   explicit binding stays active and the default combo is not registered.
6. A Settings save leaves defaulted (missing) actions missing in the file. Changing a defaulted
   action in Settings writes it explicitly.
7. A config that fails to parse is never overwritten (launch, Reload or Settings).
8. `Config.parse(config.serialized())` round-trips bindings and `defaultedActions`.

## 8. Tests (`Tests/SyzrCoreTests/ConfigTests.swift`, `ConfigEditingTests.swift`)

- Original-seven config → all 15 actions bound; newer actions use their defaults (AC 1).
- `"center": []` → `center` unbound, not in `defaultedActions` (AC 2).
- `replacingCombos([], for: .center)` then `serialized()` contains `"center": []`; parse gives
  unbound (AC 3).
- Custom `"moveLeft": ["ctrl+option+cmd+j"]` → only that combo (AC 4).
- `"cycleMode": ["ctrl+option+cmd+return"]` with `restore` missing → `cycleMode` keeps ⌃⌥⌘↩,
  `restore` has no bindings (AC 5).
- Serialize a config with defaulted actions → their keys are absent; after `replacingCombos` the
  key is present (AC 6).
- Existing invalid-JSON / unknown-key tests still pass; no write path added to load (AC 7).
- Round-trip test updated to compare `defaultedActions` too (AC 8).
- Update the test(s) that assert "missing = unbound" (#3/#7) to the new rule.

## 9. Out of scope

- Telling the user that new shortcuts were turned on (no "what's new" notice).
- A per-action "introduced in version" list (see §4).
- Changing any default combo.
