# PRD: Modifier-key legend in the Keybindings pane (Ticket #24)

Branch: `t24-add-a-legend` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t24`
Status after PRD: → Design (legend look and copy), then Development

## 1. What we're building

One line of small, grey hint text at the bottom of the Settings → Keybindings pane that explains the
modifier symbols the shortcut rows use:

> ⌃ Control   ⌥ Option   ⇧ Shift   ⌘ Command

It is static text. No new setting, type or behavior.

## 2. Who it's for

- **Users new to the Mac** or who never learned the modifier glyphs (⌃ and ⌥ are the usual mix-ups).
- **Anyone checking a shortcut** against a keyboard or a doc that spells out "Ctrl+Opt+…".

## 3. Problem it solves

The pane draws every shortcut with Mac modifier glyphs (built by `KeyCombo` in
`Sources/SyzrCore/KeyCombo.swift`, order ⌃ ⌥ ⇧ ⌘). Nothing on screen says what they mean, so a user
who doesn't know them can't read, check or recreate their shortcuts.

## 4. How it should work

### Placement
`KeybindingsPane` in `Sources/Syzr/SettingsWindow.swift` (lines ~254–302) is:

```
VStack(spacing: 0)
  VStack(spacing: 12) { ProblemBanner? · header · ScrollView{rows}.settingsCard() }  .padding(20)
  Divider()
  HStack { Spacer · "Reset All to Defaults…" }
```

The legend goes inside the inner `VStack(spacing: 12)`, directly after the `.settingsCard()` /
`.presentsInfoTips(from:)` ScrollView, so it sits below the card and above the divider and footer.
The ScrollView absorbs the height; the window size (`contentSize`, line ~147) does not change.

### Look
- `.font(.caption)` (or smaller), `.foregroundStyle(.secondary)` (or `.tertiary`)
- Same glyphs as the rows: ⌃ ⌥ ⇧ ⌘ (U+2303, U+2325, U+21E7, U+2318), not `^` `alt` etc.
- Order ⌃ Control, ⌥ Option, ⇧ Shift, ⌘ Command, matching `KeyCombo`
- One line at the window's fixed width; no truncation
- Not interactive: no button styling, no hover, no tooltip
- Alignment (leading vs centered) and exact copy are Design's call; default is leading, copy above

### States
- Normal: shown
- Read-only (broken `config.json`, `ProblemBanner` visible, `model.isReadOnly`): still shown, same look
- General and About panes: not shown

### Suggested implementation
```swift
Text("⌃ Control   ⌥ Option   ⇧ Shift   ⌘ Command")
    .font(.caption)
    .foregroundStyle(.secondary)
```
A single `Text` is enough. An `HStack` of four `Text`s is fine if Design wants even spacing.
Accessibility: VoiceOver reads the glyphs by name already, so no extra label is needed.

## 5. Acceptance criteria

- [ ] Legend sits below the shortcuts card, above the divider and "Reset All to Defaults…" footer
- [ ] Explains ⌃ Control, ⌥ Option, ⇧ Shift, ⌘ Command, in that order
- [ ] Uses the same glyphs as the shortcut rows
- [ ] `.caption` or smaller, `.secondary` or `.tertiary` color; reads as a hint, not a control
- [ ] Fits on one line at the fixed window size; window size unchanged
- [ ] Shows in normal and read-only states
- [ ] Only in the Keybindings pane
- [ ] `scripts/test.sh` passes

## 6. Verification

Static text, so no new unit tests. Build, open Settings → Keybindings, check both states
(break `config.json` for read-only), and attach a screenshot to the PR.

## 7. Out of scope

- Legends for other keys (arrows, Return, function keys)
- Per-shortcut tooltips
- Changing how shortcuts are drawn
- Legends in the menu bar menu or onboarding window

## 8. Open questions

None blocking. Design picks final copy ("⌃ Control" vs "⌃ = Control") and alignment.
