# PRD — Ticket #23: Grow's default keybinding is ⌃⌥⌘= only

Labels: chore, macos, hotkeys, config
Branch: `t23-grow-s-default` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t23`

## PRD needed?
Small chore, no UI work. A short PRD is kept anyway: it records the scope, what happens to existing configs, and what the Reset button does now.

## What
Drop `ctrl+option+cmd+shift+=` (⌃⌥⌘⇧=, the "+" key) from Grow's shipped defaults. Grow's only default becomes `ctrl+option+cmd+=` (⌃⌥⌘=).

## Who
Syzr users, both new installs and anyone who clicks Reset / "Use default" on Grow in Settings.

## Problem
Grow ships with two combos. ⌃⌥⌘⇧= is redundant and takes up a hyper+shift slot the user might want for something else. Every other action ships with a single default, so Grow should match.

## How it works
- `Sources/SyzrCore/Config.swift` `defaultJSON`: `"grow": ["ctrl+option+cmd+="]`
- Single source of truth: `Config.defaultCombos(for:)` (`Sources/SyzrCore/ConfigEditing.swift:62`) reads `defaults`, and Settings' Reset / "Use default" uses it (`Sources/Syzr/SettingsWindow.swift:340`). No UI code changes.
- New installs: the config.json written on first launch has only the single combo
- Existing config.json: user-owned, left untouched. Users who still have ⌃⌥⌘⇧= can remove it in Settings or press Reset.
- ⌃⌥⌘⇧= is unbound by default, so users can assign it to anything

## Changes
1. `Sources/SyzrCore/Config.swift`: remove the `ctrl+option+cmd+shift+=` entry from `grow`
2. `Tests/SyzrCoreTests/ConfigEditingTests.swift` `defaultCombosPerAction`: expect only `KeyCombo(keyCode: kVK_ANSI_Equal, modifiers: hyper)`
3. `feature-map.md` defaults line: `= / + grow` → `= grow`

## Out of scope
- Migrating existing user config files
- `docs/PRD-ticket-12.md` (kept as a historical record)

## Acceptance
- `swift test` passes
- Fresh config (delete config.json, relaunch): Grow shows only ⌃⌥⌘=, and ⌃⌥⌘⇧= does nothing
- Settings → Grow → Reset restores only ⌃⌥⌘=

## Design
None needed: there's no UI/UX change, and the Settings row already renders whatever combos the action has.
