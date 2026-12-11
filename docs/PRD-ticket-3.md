# PRD — Custom hotkeys and mode values (Ticket #3)

Branch: `t3-custom-hotkeys-and` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t3`
Status after PRD: → Development (no design pass needed, see §9)
Builds on: `docs/PRD-ticket-1.md` (v1, merged in PR #1)

## 1. What we're building

A user-editable JSON config file for SYZR that sets:
- the **mode list**: the step sizes (integer % of usable screen width) that the cycle hotkey and
  the menu offer, and
- the **hotkey bindings** for each of the 7 window/mode actions.

Two new menu items, `Open Config…` and `Reload Config`, apply changes without relaunching. A
fresh install writes v1's values to the file, so default behavior does not change.

## 2. Who it's for

v1 users who:
- find ⌃⌥⌘ awkward, or have those combos taken by another tool (Rectangle, BetterTouchTool, IDE
  shortcuts),
- want step sizes v1 doesn't ship (e.g. 3 %, 33 %, 50 %) or fewer modes to cycle through.

They are keyboard-first people who are comfortable editing a JSON file. Anyone who wants a GUI
recorder is out of scope (§8).

## 3. Problem it solves

- v1 hard-codes the hotkeys (`Sources/Syzr/main.swift` `shortcuts()`, base modifiers fixed in
  `HotKeyCenter.baseModifiers`). When another app owns a combo, Carbon registration fails, and
  that action can't be used at all.
- v1 hard-codes the modes (`enum Mode` 1/2/5/10/25 in `Sources/SyzrCore/Mode.swift`). Users
  who always want 33 % or 50 % steps have to press grow several times.

## 4. Tech constraints

- Same stack as v1: Swift + AppKit, macOS 13+, SwiftPM, no third-party dependencies.
- JSON via `Foundation.JSONSerialization` or `JSONDecoder`. No new packages.
- Split (same as v1):
  - `SyzrCore`: pure config model, JSON parse and validate, key-name and modifier tables, mode
    list logic. Unit tested in `SyzrCoreTests` (swift-testing `@Suite`, like the existing tests).
  - `Syzr`: file I/O at the Application Support path, Carbon registration, menu.
- Carbon modifier and key constants (`cmdKey`, `kVK_ANSI_*`) live in `Carbon.HIToolbox`.
  `SyzrCore` can import `Carbon.HIToolbox` for the constants only, or hard-code the
  numeric values. Developer's call. Tests must not need a running app.

## 5. Config file

### 5.1 Location and lifecycle
- Path: `~/Library/Application Support/SYZR/config.json`
  (`FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)`).
- On launch, if the file is missing: create the `SYZR` directory and write the default file
  (§5.3). If the write fails, log it and run on in-memory defaults. No error entry for this.
- On `Open Config…`, if the file is missing (the user deleted it), write the defaults first,
  then open it.
- SYZR never rewrites an existing file. User comments are impossible in JSON anyway, but
  formatting and key order are theirs.

### 5.2 Schema

```json
{
  "modes": [1, 2, 5, 10, 25],
  "bindings": {
    "cycleMode":  ["ctrl+option+cmd+0"],
    "grow":       ["ctrl+option+cmd+=", "ctrl+option+cmd+shift+="],
    "shrink":     ["ctrl+option+cmd+-"],
    "moveLeft":   ["ctrl+option+cmd+left"],
    "moveRight":  ["ctrl+option+cmd+right"],
    "fill":       ["ctrl+option+cmd+f"],
    "fullHeight": ["ctrl+option+cmd+h"]
  }
}
```

- Top-level keys: `modes` and `bindings`. Both are optional:
  - missing `modes` → default mode list
  - missing `bindings` → all default bindings
- Any other top-level key is a validation error. Strict matching catches typos like `"mode"`.
- `bindings` keys must be one of the 7 action names above, case-sensitive. An unknown key is a
  validation error.
- An action that is missing from `bindings`, or has `[]`, gets **no hotkey**. (This only
  applies when `bindings` itself is present.)
- Each binding value is an array of strings. A bare string is a validation error. One shape
  keeps the parser and the docs simple.

### 5.3 Default file
- Exactly the JSON above. Store it as a string literal in `SyzrCore` so the key order stays
  readable. `JSONEncoder` would sort keys alphabetically.
- Unit test: parsing the default literal gives the v1 mode list and exactly the 8 v1
  registrations (same key codes and modifiers as today's `shortcuts()`).

### 5.4 Mode list rules
- Non-empty array of integers, each in 1…100.
- Duplicates are dropped silently, keeping the first occurrence. `[5, 10, 5]` → `[5, 10]`.
- Errors (the whole file is invalid): empty array, a non-integer (`2.5`, `"5"`), a value out
  of range.
- Cycle order = file order, and it wraps (`[25, 5, 50]`: 25→5→50→25). The list is **not**
  sorted.

### 5.5 Binding string grammar
- `modifier+modifier+…+key`, split on `+`, case-insensitive, whitespace around tokens trimmed.
  The last token is the key. Every earlier token is a modifier.
- Modifiers (aliases accepted):

  | Canonical | Aliases | Carbon |
  |---|---|---|
  | `ctrl` | `control` | `controlKey` |
  | `option` | `opt`, `alt` | `optionKey` |
  | `cmd` | `command` | `cmdKey` |
  | `shift` | — | `shiftKey` |

- At least one modifier other than `shift` is required. `shift+f` and bare `f` are errors,
  because they would hijack normal typing.
- A repeated modifier (`cmd+cmd+f`) is allowed and has no extra effect.
- Key names (US ANSI layout, fixed table → `kVK_*`):
  - letters `a`–`z`
  - digits `0`–`9`
  - `f1`–`f20`
  - `left`, `right`, `up`, `down`
  - `=`, `-`, `[`, `]`, `;`, `'`, `,`, `.`, `/`, `\`, `` ` ``
  - `space`, `return`, `tab`, `escape`, `delete`
- There is no `+` key name. Use `shift+=`. `ctrl+option+cmd++` does not parse (empty token)
  and is an error.
- Parse errors (unknown modifier, unknown key, empty token, no non-shift modifier) make the
  **whole file invalid**. A typo should be loud, not silently unbound.

### 5.6 What "invalid" means: two tiers

| Problem | Scope | Result |
|---|---|---|
| Not JSON, wrong types, unknown key, bad mode value, unparseable binding | Whole file | Reject the file. Use the fallback config (§6.3). Log. Show the error entry in the menu. |
| Same combo bound twice in the file | One binding | Keep the first in action order (`cycleMode, grow, shrink, moveLeft, moveRight, fill, fullHeight`, then array order). Skip the rest. Log. |
| Combo already taken (Carbon `RegisterEventHotKey` fails) | One binding | Skip it. Log. The other bindings still register. |

- Duplicates are resolved in a fixed action order, not JSON key order, because
  `JSONSerialization`/`JSONDecoder` don't preserve dictionary order.
- Per-binding skips are logged only (`os.Logger`, category `hotkeys`), the same as v1. They
  don't add a menu entry.

## 6. How it works

### 6.1 Launch
1. Ensure the file exists (§5.1).
2. Read and parse it. If it's valid, that becomes the active config. If not, use the defaults
   and set the error state.
3. Resolve the active mode (§6.4), build the menu, and register the hotkeys.

### 6.2 Menu (additions to v1 §5.1, in order)
1. Configured modes, each as `N%`. The active one has a checkmark.
2. `Grant Accessibility…` (v1, unchanged, shown only when not trusted).
3. separator
4. `Config error — using defaults` or `Config error — using last good config`. Shown only while
   the last load failed. Its tooltip is the first validation error message
   (e.g. `bindings.grow[1]: unknown key "plus"`). Clicking it does the same as
   `Open Config…`.
5. `Open Config…`: `NSWorkspace.shared.open(configURL)`. If that returns `false` (no app is
   registered for `.json`), fall back to `NSWorkspace.shared.activateFileViewerSelecting([configURL])`.
6. `Reload Config`
7. separator, `Quit SYZR` (⌘Q, unchanged)

The menu bar title still shows the active percent (`7%`).

### 6.3 Reload
1. Read and parse the file.
2. Valid → swap in the new config and clear the error state.
   Invalid → **keep the config currently running** (last good, or defaults if nothing has been
   good since launch). Set the error state with the matching entry text from §6.2.
3. Unregister **all** hotkeys, then register from the active config. Do this even when the
   load failed, so the two steps stay simple and symmetric.
4. Re-resolve the active mode (§6.4) and refresh the menu.

There is no file watching. Reload happens only when the user picks the menu item.

### 6.4 Active mode resolution
`UserDefaults` key `mode` (an Int percent) stays the same as v1. No migration code is needed,
because v1 already stores a raw percent.
- Stored value is in the list → use it.
- No stored value (fresh install, `integer(forKey:)` returns `0`) → `5` if the list contains
  it (v1 parity), otherwise the first mode.
- Stored value is not in the list (removed by a config edit) → the **first** mode in the list.
- After a reload removes the active mode, the same rule applies: first mode.
- Selecting a mode in the menu or cycling writes the new percent back.

### 6.5 Code changes (guide, not mandate)
- `SyzrCore/Mode.swift`: replace `enum Mode` with a small value type, e.g.
  `struct ModeList { let percents: [Int] }`, with `resolve(stored:) -> Int` and
  `next(after:) -> Int`. `Layout` takes the step percent as an `Int` (today it reads
  `mode.percent` at `Layout.swift:18`). Update `ModeAndDisplayTests` and `LayoutTests` to match.
- New `SyzrCore/Config.swift`:
  - `enum Action: String, CaseIterable` (the 7 names; `CaseIterable` order = duplicate-resolution
    order)
  - `struct KeyCombo: Hashable { keyCode: Int; modifiers: Int }`
  - `struct Config { modes: [Int]; bindings: [Action: [KeyCombo]] }`
  - `static func parse(_ data: Data) -> Result<Config, ConfigError>`
  - `static let defaultJSON`
  - `ConfigError` carries a human-readable message with the JSON path.
- `Syzr/HotKeys.swift` (`HotKeyCenter`):
  - Drop `baseModifiers`. Each binding now carries its full modifier mask.
  - Install the Carbon event handler **once**, not on every `register` call. Today `register`
    calls `installHandler()` each time, so a reload would stack handlers.
  - Keep each `EventHotKeyRef`. Add `unregisterAll()` (`UnregisterEventHotKey` on each ref,
    then clear `actions`).
  - Dedupe combos in `register` (§5.6) and log the skipped ones.
- `Syzr/main.swift`: `shortcuts()` becomes a mapping from `Action` → closure, built from the
  config's bindings.
- `Syzr/StatusMenu.swift`: modes come from the config. Add the 3 items from §6.2. Add a
  `reload` hook back to `AppDelegate`.

## 7. Acceptance criteria

- [ ] Fresh install (no file, no stored mode): the file is created with exactly §5.3's
      contents. The title shows `5%`. All 8 v1 hotkeys work. The menu lists 1/2/5/10/25.
- [ ] `modes: [3, 33, 50]` + Reload → the menu lists `3%`, `33%`, `50%`. Cycle goes
      3→33→50→3. A stored `5` becomes `3`.
- [ ] `modes: [5, 10, 5]` → the menu shows `5%`, `10%`. No error.
- [ ] `modes: []`, `[0]`, `[101]`, `[2.5]` → error entry shown, previous config kept.
- [ ] Rebinding `grow` to `["cmd+shift+up"]` + Reload → ⌘⇧↑ grows. ⌃⌥⌘= no longer does
      anything.
- [ ] Removing `fill` from `bindings` → ⌃⌥⌘F unbound. All other actions still work.
- [ ] The same combo on `grow` and `shrink` → `grow` wins, one log line, everything else
      registers.
- [ ] A combo owned by another app → that binding is skipped and logged, the rest work.
- [ ] Bad JSON on launch → `Config error — using defaults`, and v1 behavior. Bad JSON on a
      later reload → `Config error — using last good config`, and the last good bindings
      still work.
- [ ] Fixing the file + Reload → the error entry disappears.
- [ ] `Open Config…` opens the file. If the file was deleted, it is recreated first.
- [ ] Reloading many times does not double-fire actions (single event handler).
- [ ] Unit tests in `SyzrCoreTests` cover:
  - default literal = v1 table
  - mode rules (§5.4)
  - grammar: aliases, case, whitespace, every error kind
  - unknown keys
  - missing `modes` / `bindings`
  - active-mode resolution (§6.4)

## 8. Out of scope

- Settings or Preferences window, in-app hotkey recorder (possible future ticket)
- Live file watching or auto-reload
- Per-app or per-display bindings or modes
- Rebinding Quit or menu items
- Non-US keyboard layouts (key names map to physical ANSI positions)
- Fractional or pixel-based steps
- Import/export, iCloud sync
- Surfacing per-binding conflicts in the menu (log only)
- Schema versioning field (add one when the schema first changes incompatibly)

## 9. Design needed?

No. The only UI changes are three plain text items in the existing `NSMenu`. They use the
same native menu pattern as v1's `Grant Accessibility…`. There are no new windows, layouts,
or visuals. The editing surface is the user's own text editor. A GUI recorder would need
design, and is out of scope here.

## 10. Decisions this PRD made (beyond the ticket)

- Binding values are always arrays, never bare strings.
- `modes` / `bindings` are optional at the top level. A missing action inside `bindings` means
  unbound.
- Unknown keys and unparseable bindings reject the whole file. Duplicates and OS conflicts
  skip one binding.
- On a failed reload, keep the last good config. On a failed launch, use the defaults. The
  error entry text says which.
- A fresh install defaults to `5%` (v1 parity). A stored mode that is no longer configured
  becomes the first mode.
- Modifier aliases `control`/`opt`/`alt`/`command` are accepted.
- The key-name table goes beyond the ticket's list: arrows up/down, punctuation,
  space/return/tab/escape/delete, f1–f20.
- The event handler is installed once, which fixes a latent handler-stacking issue that
  reload would expose.
