# PRD: DESIGN.md for the Settings window's glass design (Ticket #25)

Branch: `t25-create-a-design` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t25`
Status after PRD: → Development (docs only, no UI change, nothing new to design)

## 1. What we're building

A `DESIGN.md` at the repo root, next to `feature-map.md`. It describes how the Settings window
looks and is built: window, sidebar, pane layout, cards, rows, components, colors, and what the
system draws as Liquid Glass on macOS 26. It also adds two screenshots (light and dark) under
`docs/screenshots/`.

The doc describes what ships today. It does not change any UI code.

## 2. Who it's for

- **Developers (and agents in the Development lane)** adding a new Settings pane, such as a future
  "Modes" pane. They should be able to build it from `DESIGN.md` alone.
- **The Design and Design Match Review lanes**, who need one reference to design against and to
  check built screens against.
- **The owner**, who gets a record of the visual decisions that today exist only in code.

## 3. Problem it solves

The Settings look lives in four files (`SettingsWindow.swift`, `GeneralPane.swift`,
`AboutPane.swift`, `InfoTip.swift`). Each new pane re-derives spacing, card style and colors by
reading them, and small differences creep in. There is also nothing that says which surfaces are
system glass and which are opaque, so a new pane could put custom fills over glass or miss how the
window looks on macOS 13–15.

## 4. Decisions

| Question | Decision | Why |
|---|---|---|
| File name and place | `DESIGN.md`, repo root | Next to `feature-map.md`. Ticket asks for it. |
| Scope | Settings window only | Menu bar dropdown is a system `NSMenu`, nothing custom to document. |
| "Glass design" | macOS 26 Liquid Glass as the current code renders it | The code uses no glass APIs (`glassEffect` etc.). Glass comes from the system for `List(.sidebar)`, the titlebar and standard controls. |
| Code changes | None | Doc-only ticket. Where the doc tells a new pane to reuse a helper that is `private` today (see 5.4), it says so; making it reusable is that pane's ticket. |
| Source of truth on conflict | The code | The ticket's "What to capture" list has a few values that differ from the source (listed in 6). `DESIGN.md` uses the source values. |
| Screenshots | `docs/screenshots/design-settings-light.png`, `design-settings-dark.png` | Matches the existing `docs/screenshots/` folder. Keybindings pane open, since it shows sidebar, card, rows and the action bar. |
| Design lane | Skipped | Nothing new to design; the doc records existing UI. |

## 5. How it should work (contents of `DESIGN.md`)

Sections in this order. Every value below was checked against the source on `main` at `d83eb1a`.

### 5.1 Window (`SettingsWindow.swift`)

- `NSWindow` hosting `SettingsView`, frame 776×620 (content size derived from it), style mask
  `[.titled, .closable]` (no resize, no minimize), title "SYZR Settings".
- `isReleasedWhenClosed = false`, centered, frame autosave name `SettingsWindow`.
- Opening activates the app; closing stops shortcut recording and hides the app (`NSApp.hide`).
- Becoming key reloads config and refreshes the login item; resigning key stops recording and
  dismisses info tips.

### 5.2 Layout

- `HStack(spacing: 0)`: sidebar `List(...).listStyle(.sidebar)` at width 215, then `Divider`, then
  the selected pane filling the rest.
- Sidebar takes focus on appear.
- Sections, in order: General `gearshape`, Keybindings `keyboard`, About `info.circle`.
  Default selection: Keybindings. Changing section stops any recording.

### 5.3 Glass (macOS 26) vs. opaque

| Surface | macOS 26 | macOS 13–15 |
|---|---|---|
| Titlebar | System glass | Standard titlebar |
| Sidebar (`List(.sidebar)`) | System glass, translucent | Standard vibrant sidebar material |
| Push buttons, switches | System glass controls | Standard Aqua controls |
| Pane background | Opaque window background | Same |
| Cards, `ComboField`, `InfoBubble`, `ProblemBanner` | Opaque system colors, drawn by us | Same |

- Min target is `.macOS(.v13)` (`Package.swift`). No code branches on OS version.
- Glass only appears when built with the macOS 26 SDK (current toolchain: Swift 6.3, SDK 26.4).
  The doc states this so nobody chases a "missing glass" bug on an old SDK.
- Rule: never put custom fills or backgrounds on the system-glass surfaces.

### 5.4 Pane anatomy

- Content padding 20 on all sides.
- Section title: `.headline`. Subtitle: default font, `.secondary`.
- Vertical spacing: General stack 16; Keybindings stack 12; title + subtitle group 2;
  General's "Configuration file" group 8 (title to card).
- Bottom action bar (Keybindings): `Divider`, then a trailing-aligned `HStack`, padding 20
  horizontal × 12 vertical.
- Card, `settingsCard()` (`SettingsWindow.swift`, internal, reusable): radius 8, fill
  `controlBackgroundColor`, 1pt `separatorColor` stroke, clipped to the shape.
- Rows inside a card: `VStack(spacing: 0)` with a `Divider` between rows (none before the first).
  Row padding 16 horizontal × 10 vertical.
- `SettingRow` (`GeneralPane.swift`, **file-private today**): `HStack(spacing: 12)` of title over
  `.callout` `.secondary` detail (spacing 2), `Spacer`, trailing control.
- Long lists go in a `ScrollView` inside the card (Keybindings).

### 5.5 Components

- **ProblemBanner**: `VStack(spacing: 6)`, padding 12, full width, fill red at 10% opacity, radius 8.
  `exclamationmark.triangle.fill` in red + `.headline` title; detail `.callout.monospaced()`;
  `.callout` `.secondary` note; Open Config… / Reload Config buttons.
- **ComboField**: plain button, text width 130, 4pt vertical padding, radius 6, fill
  `windowBackgroundColor`. Stroke `separatorColor` 1pt; accent 2pt while recording. Text: accent
  while recording ("Type shortcut…"), `.secondary` when unbound ("None"), else `.primary`.
- **Slot notes** under a combo: `.caption`; orange note + orange `exclamationmark.triangle` for
  duplicates; red for registration/recording errors; `.secondary` for "Esc to cancel · ⌫ to clear".
- **Info icon**: plain `info.circle`, `.secondary`, `.primary` while its tip shows. Shows on hover
  or keyboard focus, Esc dismisses.
- **InfoBubble**: width 280, `.callout`, padding 10 × 8, radius 6, fill `controlBackgroundColor`
  (light) / `windowBackgroundColor` (dark), `separatorColor` stroke, shadow black 0.2 / radius 6 / y 3.
  Placed 5pt below the icon, above it if it doesn't fit. Not hit-testable.
- **"Reloaded" confirmation**: green `checkmark` + `.secondary` "Reloaded", spacing 4, clears after
  2 seconds.
- **Reset** (per row): plain button, accent when the row differs from defaults, `.secondary` and
  disabled when it matches.
- **"Use default …"**: `.link` button style, shown on unbound rows that have defaults.
- **Remove / add**: `xmark.circle.fill` / `plus.circle`, plain, `.secondary`, in a 40pt column.
- **Reset All to Defaults…**: push button in the action bar, opens a destructive confirmation dialog.

### 5.6 Color semantics

System colors only, so light and dark both work with no extra code.

| Meaning | Color |
|---|---|
| Error, broken config | `.red` |
| Duplicate shortcut warning | `.orange` |
| Active, recording, changed-from-default | `Color.accentColor` |
| Muted, unbound, hints | `.secondary` |
| Success | `.green` (checkmark only) |
| Surfaces | `controlBackgroundColor`, `windowBackgroundColor`, `separatorColor` |

### 5.7 About pane (`AboutPane.swift`)

- Centered `VStack(spacing: 8)` filling the pane.
- Glyph: `macwindow` at 34pt with a bold 11pt `arrow.up.left.and.arrow.down.right` overlay
  (offset y 3), white, in a 64×64 blue rounded rectangle (radius 14), hidden from accessibility.
- "SYZR" `.title` bold; version line `.secondary`, selectable ("Version X (build)" or
  "Development build"); blurb centered, width 240, 8pt extra top padding.

### 5.8 Do / don't for new panes

- Do: 20pt padding, `.headline` title + `.secondary` subtitle, `settingsCard()`, 16×10 rows with
  `Divider`s, system colors with the meanings above, a bottom action bar for pane-wide actions.
- Do: when reusing `SettingRow`, move it out of `GeneralPane.swift` and drop `private` in that
  pane's ticket.
- Don't: custom fills, materials or `glassEffect` over the sidebar or titlebar; hard-coded RGB
  colors; new corner radii (use 8 for cards/banners, 6 for small fields/bubbles); a second sidebar
  style.
- Add a section: new `SettingsSection` case with title + SF Symbol, and a case in `selectedPane`.

### 5.9 Screenshots

Two macOS 26 screenshots of the Keybindings pane, light and dark, in `docs/screenshots/`, linked
from `DESIGN.md`. Window screenshot only (⌘⇧4 + Space or `screencapture -l<windowid>`), so the glass
sidebar shows against the desktop behind it.

## 6. Ticket values corrected from source

| Ticket says | Source says |
|---|---|
| Subtitle `.secondary` (implied `.callout`) | Pane subtitle is default font; only `SettingRow` detail is `.callout` |
| Reset / "Use default" are link buttons | Reset is `.plain` with accent/secondary color; only "Use default" is `.link` |
| About: `.title` bold name, 64pt glyph | Correct; glyph is `macwindow` 34pt + arrow overlay in the 64pt tile |
| `SettingRow` reusable | It's `private` in `GeneralPane.swift` |

## 7. Out of scope

- Any UI code change, including making `SettingRow` internal.
- The menu bar dropdown.
- Adopting explicit Liquid Glass APIs or redesigning anything.

## 8. Acceptance criteria

1. `DESIGN.md` exists at the repo root with sections 5.1–5.9.
2. Every measurement, color and symbol in it matches the source (spot-check the four Swift files).
3. Two macOS 26 screenshots (light, dark) showing the glass sidebar are in `docs/screenshots/` and
   linked from `DESIGN.md`.
4. It states what differs on macOS 13–15 and that glass needs the macOS 26 SDK.
5. A reader can sketch a hypothetical "Modes" pane (section case, padding, card, rows, action bar,
   colors) from `DESIGN.md` alone without opening the Swift files.
6. `feature-map.md` links to `DESIGN.md` (one line).
7. `git diff main -- Sources/` is empty.
