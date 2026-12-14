# PRD: Hover highlight on settings rows (Ticket #28)

Branch: `t28-hovering-over-a` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t28`
Status after PRD: → Design (highlight color and fade), then Development

## 1. What we're building

A subtle background highlight on a settings row while the pointer is over it, like the hover
highlight in macOS System Settings lists. It applies to every row inside a `.settingsCard()` card:

- Keybindings pane: every `ActionRow` (`Sources/Syzr/SettingsWindow.swift:361`)
- General pane: every `SettingRow` (`Sources/Syzr/GeneralPane.swift:139`): Launch at Login,
  Shortcut repeat interval, Center width, config.json, Apply changes from disk

It's pointer feedback only. No new setting, model state, selection or behavior.

## 2. Who it's for

Anyone using SYZR's Settings window, mostly people editing shortcuts in the Keybindings list. That
list is tall and each row spreads the action label (left), shortcut fields (right) and Reset button
(far right) across the full width.

## 3. Problem it solves

Rows don't react to the pointer. In the Keybindings list it's hard to tell which shortcut fields
and Reset button belong to which action label, because the eye has to track across a wide gap
with only thin `Divider()`s as guides. A hover highlight ties the whole row together at the moment
the user is about to click in it, so they don't reset or re-record the wrong action.

## 4. How it should work

### Behavior

- Pointer enters a row → that row's background fills with the highlight color.
- Pointer leaves the row (into another row, a divider, outside the card, or outside the window) →
  highlight clears. Only one row is highlighted at a time.
- The highlight covers the full row edge to edge inside the card, including its 16 × 10 padding,
  and stays inside the card's rounded corners (`settingsCard()` already clips with `clipShape`).
- Read-only state (broken config.json): rows still highlight. It's pointer feedback, not an
  "editable" cue.
- Scrolling the Keybindings list under a still pointer: the row now under the pointer highlights
  (SwiftUI's `onHover` follows this; Design/Dev confirm by eye).

### Look

- Subtle, system-derived color that works in light and dark mode, e.g. `Color.primary.opacity(0.05)`
  or `Color(nsColor: .unemphasizedSelectedContentBackgroundColor)`. Design picks.
- Never the accent color and never reads as a selection.
- No animation, or a quick fade ≤ 0.1 s. Design picks.
- No change to window size, row size, layout or spacing.

### Must keep working

- Every control in a row: shortcut fields (`ComboField`), record mode, + / x buttons, Reset,
  info-icon tips (`InfoIcon` has its own `onHover`, `InfoTip.swift:40`; both must keep firing),
  toggle, text fields, stepper, Open Config… / Reload Config buttons.
- A row being recorded ("Type shortcut…") keeps its accent outline; the highlight sits behind it,
  never over it.

### Implementation sketch (Development)

- One small modifier next to `settingsCard()` in `SettingsWindow.swift`, e.g. `.hoverHighlight()`:
  `@State isHovered`, `.contentShape(Rectangle())`, `.onHover { isHovered = $0 }`,
  `.background(isHovered ? highlightColor : .clear)`.
- Apply it after the padding in `ActionRow.body` and in `SettingRow.body`. All five General rows
  go through `SettingRow`, so that one call covers General.
- Per-row `@State` is enough: plain `VStack`, no lazy stack, no reuse.
- Update DESIGN.md "Rows in a card" with the hover rule.

### Verification

- `scripts/test.sh` passes (no new unit test: view-only change).
- Run the app (`/run`), hover rows in General and Keybindings in light and dark mode, in both
  normal and read-only state, and while recording a shortcut. Attach screenshots to the PR.

## 5. Acceptance criteria

- [ ] Hovering any `ActionRow` or `SettingRow` highlights that full row, padding included, clipped
      to the card's rounded corners
- [ ] Only one row highlighted at a time; clears on leaving the row or window
- [ ] Color is subtle, system-derived, correct in light and dark, not accent, not selection-like
- [ ] No animation or a fade ≤ 0.1 s
- [ ] All row controls work as before; recording outline stays visible
- [ ] Highlights in read-only state too
- [ ] No layout, size or spacing change
- [ ] DESIGN.md "Rows in a card" documents the rule
- [ ] `scripts/test.sh` passes

## 6. Design needed

Yes, small. Design decides:

- Exact highlight color (and whether it's the same in both panes)
- Fade or no fade
- Whether the highlight should run under the dividers next to the row or stop at them

## 7. Out of scope

- Sidebar items (General / Keybindings / About): system `List(.sidebar)`; DESIGN.md forbids fills there
- Keyboard-focus highlighting of rows
- Click-to-select rows or any selection state
- About pane (no rows), menu bar menu (system `NSMenu`)

## 8. Assumptions (full auto)

- "Settings item" = a row inside a settings card, not a sidebar section
- Highlight applies in read-only mode too

## 9. Open questions

None blocking. Design items in section 6 are Design's call.
