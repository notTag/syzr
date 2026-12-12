# PRD: Settings window for custom keybindings (Ticket #12)

Branch: `t12-settings-window-for` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t12`
Status after PRD: → Design (it has UI, see §10), then Development
Builds on: `docs/PRD-ticket-3.md` (JSON config, merged in PR #2)

## 1. What we're building

A **Settings window** opened from the SYZR menu bar menu (`Settings…`, ⌘,). It lists every
hotkey action and its combos. From the window, users can:
- record a new combo by clicking a field and pressing the keys,
- add a second (or third) combo to an action, or remove one,
- reset one action, or every action, to the shipped defaults,
- bind an unbound action to its default in one click.

Every change is written to `config.json` and applied right away, the same as `Reload Config`.
Hand-editing the JSON still works. The window is another way to edit the same file.

## 2. Who it's for

- **Existing users whose config predates newer actions.** Under #3's rule, an action that is
  missing from `bindings` is unbound. People who installed before #7–#10 never get ⌃⌥⌘↑, ⌃⌥⌘↓ and
  the rest. The window shows these actions as `None` and offers "Use default ⌃⌥⌘↑".
- **Keyboard-first users who don't want to edit JSON**, or don't know key names like
  `ctrl+option+cmd+shift+=`.
- **Users with a combo conflict** (another app owns ⌃⌥⌘←, for example) who need to rebind
  quickly and see whether the new combo actually registered.

## 3. Problem it solves

- The only way to rebind today is Open Config → edit JSON → Reload Config. A typo there produces
  a config error, and SYZR falls back to the last good config.
- New default hotkeys never reach existing configs. The user decided on 2026-12-11 (during #7's
  PRD) to keep the "missing = unbound" rule and fix discovery with a UI.
- A combo that another app owns fails Carbon registration without any visible sign. Today the
  failure is only logged (`HotKeyCenter.replaceAll`).

## 4. Decisions on the ticket's open points

| Question | Decision | Why |
|---|---|---|
| Edit the mode list too? | **No.** Hotkeys only. Saving keeps `modes` exactly as they are. | The ticket is about keybindings. Modes are a one-line JSON edit with no discovery problem. Possible follow-up ticket. |
| SwiftUI or AppKit? | **SwiftUI view inside an AppKit `NSWindow`** (`NSHostingController`). The key recorder uses an `NSEvent` local monitor. | macOS 13+, no deps. The app has an AppKit lifecycle (`main.swift`, `.accessory`), so the SwiftUI `Settings` scene isn't available. A hosted view is the smallest bridge. |
| Multiple combos per action? | **Yes.** Each action shows a list of combos, with `+` to add and `×` to remove. | The config schema allows arrays, and `grow` ships with two. A single-combo UI would silently drop the second combo on save. |
| Save button or instant apply? | **Instant apply.** Every valid change writes the file and re-registers hotkeys. No Save or Cancel. | This is the macOS settings convention, and nothing can get "half saved". Design may revisit this. |

## 5. Tech constraints

- Swift, macOS 13+, SwiftPM, no third-party dependencies (same as #1 and #3).
- Split:
  - `SyzrCore` (unit tested, no running app): config → JSON serialization, combo ↔ canonical
    text, combo → display symbols, default lookup per action, duplicate detection.
  - `Syzr`: window, SwiftUI views, recorder, file write, hook into `reloadConfig()`.
- This PRD **changes #3 §5.1 "SYZR never rewrites an existing file"**. SYZR now rewrites the file,
  but **only** when the user makes a change in the Settings window. Launch, Reload and Open Config
  still never write to an existing file.

## 6. How it works

### 6.1 Opening the window
- New menu item `Settings…` with key equivalent `,` (⌘,). It goes above `Open Config…` in
  `StatusMenu.refresh()`.
- There is one window instance. If it is already open, bring it to the front. Because the app runs
  as `.accessory`, call `NSApp.activate(ignoringOtherApps: true)` and then
  `makeKeyAndOrderFront`. Otherwise the window opens behind the frontmost app and gets no key
  events.
- Closing the window just hides it. Nothing is pending, because changes are already applied.

### 6.2 What the window shows
- One row per `HotKeyAction.allCases`, in enum order, with a human label (e.g. "Grow",
  "Move left", "Cycle mode"). The label lives next to the enum in `SyzrCore`. When #7–#10 merge
  and add actions, they show up automatically.
- Each combo is shown with macOS symbols: `⌃⌥⌘←`, `⌃⌥⌘⇧=`. Modifier order is ⌃ ⌥ ⇧ ⌘, the
  standard macOS menu order.
- Unbound action: shows `None`. If the action has a default, the row also shows
  `Use default ⌃⌥⌘↑`.
- Per-row `Reset` (to that action's defaults). It is disabled when the row already matches the
  defaults.
- Window footer: `Reset All to Defaults` (asks for confirmation; only `bindings` are reset) and
  `Open Config…` for power users.

### 6.3 Recording a combo
- Clicking a combo field or `+` puts that field into recording mode ("Type shortcut…").
- **While recording, SYZR unregisters all its hotkeys.** Otherwise, pressing an already bound
  combo (e.g. ⌃⌥⌘=) would resize a window instead of being recorded. Hotkeys are re-registered
  when recording ends, whether it commits or is cancelled.
- The recorder uses a local `NSEvent` monitor for `.keyDown`. It reads `keyCode` and the
  modifier flags, then converts them to Carbon masks (`controlKey`, `optionKey`, `cmdKey`,
  `shiftKey`) so the result is a `KeyCombo`.
- Rules, the same as `KeyCombo.parse`:
  - Plain Esc (no modifiers) cancels. Plain ⌫ clears that combo.
  - A combo without ctrl, option or cmd is rejected with the inline message "Add ⌃, ⌥ or ⌘".
    The field stays in recording mode.
  - A key that is not in `KeyCombo.keyCodes` (numpad, non-ANSI keys) is rejected with "Key not
    supported".
  - Clicking outside the field cancels.

### 6.4 Validation and feedback
- **Duplicate combos** (two actions, or one action twice): both fields are marked with a warning
  and "Also used by Grow". The duplicate is still saved. At registration time, the first binding
  in file order wins, as `uniqueBindings()` already does, and the field that lost says
  "Not active: duplicate".
- **Registration failure:** `HotKeyCenter.replaceAll` returns the combos that failed
  `RegisterEventHotKey`. Those fields show "Couldn't register. Another app may be using this
  shortcut." This is best effort: Carbon may not report a conflict with every other app
  `[~60% confidence that eventHotKeyExistsErr fires for combos owned by other processes; would need a spike with a second app holding the combo]`.
  If Carbon reports nothing, the UI shows nothing. Detecting other conflicts is out of scope.
- **Broken config file:** if `config.json` currently fails to parse, the window shows the
  config SYZR is actually running on (last good config, or defaults) as **read-only**. A banner
  shows the error message and buttons for `Open Config…` and `Reload Config`. The window never
  overwrites a hand-edited file that has an error, because that would lose the user's work.

### 6.5 Saving
- `SyzrCore` gains a serializer that turns a `Config` into JSON with the same layout as
  `Config.defaultJSON`: `modes` first, then `bindings`, with actions in `allCases` order and
  combos written as canonical text (`ctrl+option+cmd+left`).
  - Unbound actions are **left out** of `bindings`, which keeps the #3 "missing = unbound"
    rule. An action that was cleared, or never bound, stays missing.
  - `modes` is written back unchanged.
  - Combo text from the user's file is kept when the combo is unchanged (`Binding.source`). Only
    combos recorded in the window get canonical text. Aliases like `alt+cmd+f` survive a save.
- Write atomically (`Data.write(options: .atomic)`) to `ConfigFile.url`, then call the existing
  `reloadConfig()` path. That path validates the file, updates `lastGoodConfig`, re-registers
  hotkeys and clears any config error in the menu.
- Hand edits made while the window is open: `Reload Config`, and the window becoming key, both
  refresh the window from the active config.
- Formatting and key order in the user's hand-edited file are **not** kept after a window save.
  JSON has no comments, so no content is lost. This is noted here so the Development lane
  doesn't try to diff-patch the file.

## 7. Acceptance criteria (refined)

1. `Settings…` (⌘,) in the menu opens one window and brings it to the front. Opening it again
   only focuses the existing window.
2. The window lists every `HotKeyAction` with its combo(s) as macOS symbols, or `None`.
3. Recording: click a field and press a combo, and it is saved and active right away. Esc cancels.
   ⌫ clears the combo. A combo without ⌃, ⌥ or ⌘, or with an unsupported key, is rejected inline.
4. Pressing an already bound SYZR combo while recording records it and does not move a window.
5. An action can have more than one combo (add with `+`, remove with `×`). `grow`'s two default
   combos both show and survive a save.
6. An unbound action that has a default shows `Use default <combo>`. One click binds it.
7. Per-action `Reset` and `Reset All to Defaults` (confirmed) restore the default bindings and
   leave `modes` unchanged.
8. Duplicate combos are flagged on both rows, and the inactive one is marked.
9. A combo that fails Carbon registration is flagged on its row.
10. Every change writes `config.json` atomically and takes effect at once. `modes` is unchanged.
    After a save, `Config.parse` gives back the same bindings (round trip).
11. When `config.json` is broken, the window is read-only, shows the error, and never writes.
12. Hand-editing plus `Reload Config` still works, and an open window updates to match.

## 8. Testing

`SyzrCoreTests` (swift-testing, like the existing suites):
- Serializer round trip: `parse(serialize(c)) == c` for the defaults, a config with unbound
  actions, and a config with aliased source text.
- Canonical text round trip for **every** entry in `KeyCombo.keyCodes` × all modifier sets:
  `parse(canonicalText(combo)) == combo`.
- Display symbols for a few fixed combos (`⌃⌥⌘←`, `⌃⌥⇧⌘=`, `⌃⌥⌘F1`).
- `defaultCombos(for:)` returns `grow`'s two combos, and empty for an action with no default.

Manual (Development lane): record over a live combo, confirm the window doesn't move; open a
broken config and confirm the window is read-only; hold a combo in another app (e.g. a
BetterTouchTool shortcut) and check whether the failure shows up.

## 9. Out of scope

- Editing the mode list (possible follow-up).
- Detecting conflicts with other apps' shortcuts beyond Carbon registration failure.
- Launch at login (#2) and any other non-hotkey settings.
- Keeping the hand-edited file's formatting or key order across a window save.
- Undo or redo inside the window (Reset covers recovery).

## 10. Design pass needed

Yes. The ticket has UI, so it goes to the Design lane next. Design owns:
- the layout of the action list (Form vs Table, label wording),
- the look of a multi-combo row and its recording state,
- the placement and wording of warnings (duplicate, registration failure, broken config banner),
- whether instant apply (§4) holds up, or whether an explicit Save is clearer.

Everything in §5–§6.5 about behavior (suspending hotkeys while recording, validation rules,
read-only on a broken file, serialization) is fixed, whatever the layout.
