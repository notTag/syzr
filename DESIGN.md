# SYZR Design — Settings window and copied notice

How the Settings window looks and is built, plus the menu bar's "Copied to clipboard!" notice (section 9). Build a new pane from this file alone; the code is the
source of truth if the two ever disagree. Menu bar dropdown is a plain system `NSMenu` and is out of
scope.

| Light | Dark |
|---|---|
| ![Settings on macOS 26, light, Keybindings pane](docs/screenshots/design-settings-light.png) | ![Settings on macOS 26, dark, Keybindings pane](docs/screenshots/design-settings-dark.png) |

## 1. Window

Source: `Sources/Syzr/SettingsWindow.swift` (`SettingsWindow`).

- `NSWindow` hosting `SettingsView` in an `NSHostingController`.
- Frame 776 × 620; the SwiftUI content size is derived from that frame.
- Style mask `[.titled, .closable]`: no resize, no minimize, no zoom.
- Title "SYZR Settings".
- `isReleasedWhenClosed = false`, centered on first open, frame autosave name `SettingsWindow`.
- Opening activates the app and makes the window key.
- Becoming key: reloads `config.json` and refreshes the Launch at Login state.
- Resigning key: stops shortcut recording, dismisses any info tip.
- Closing: stops recording and hides the app (`NSApp.hide`), unless an update window is still open.

## 2. Layout

```
┌───────────────── SYZR Settings ─────────────────┐
│ sidebar 215 │ │ pane (fills the rest)            │
│  General    │D│  20pt padding                    │
│  Keybindings│i│  Title / subtitle                │
│  Touchpad   │v│  card                            │
│  About      │ │──────────────────────────────────│
│             │ │  action bar (optional)           │
└─────────────┴─┴──────────────────────────────────┘
```

- `HStack(spacing: 0)`: sidebar, `Divider()`, selected pane at `maxWidth/maxHeight: .infinity`.
- Sidebar: `List(SettingsSection.allCases, selection:)` with `.listStyle(.sidebar)`, width 215.
  Each row is `Label(title, systemImage:)`.
- Sidebar takes keyboard focus on appear.
- Sections, in order:

| Section | SF Symbol |
|---|---|
| General | `gearshape` |
| Keybindings | `keyboard` |
| Touchpad bindings | `hand.draw` |
| About | `info.circle` |

- Opens on Keybindings, then keeps the last section until quit. Changing section stops recording.

## 3. Glass (macOS 26) vs. opaque

SYZR uses no glass APIs (`glassEffect`, `.glass` button styles, materials). Everything glass comes
from the system because the window uses standard AppKit/SwiftUI chrome.

| Surface | macOS 26 | macOS 13–15 |
|---|---|---|
| Titlebar | System macOS 26 titlebar (larger window corner radius) | Standard titlebar |
| Sidebar `List(.sidebar)` | System sidebar material: flat gray, edge-to-edge, not the floating glass panel | Standard vibrant sidebar material |
| Push buttons, switches | System glass controls | Standard Aqua controls |
| Pane background | Opaque window background | Same |
| Cards, `ComboField`, `InfoBubble`, `ProblemBanner` | Opaque system colors we draw | Same |

- The sidebar is a bare `List` in an `HStack`, not a `NavigationSplitView`, so macOS 26 does not
  draw it as a floating Liquid Glass panel. Getting that look means moving to
  `NavigationSplitView`; that's a redesign ticket, not a fill or material added here.
- Minimum target `.macOS(.v13)` (`Package.swift`). No code branches on OS version.
- Glass needs a macOS 26 build **and** the macOS 26 SDK. A build from an older SDK runs on macOS 26
  with the pre-26 look: not a bug in SYZR.
- Rule: never add fills, backgrounds, materials or `glassEffect` to the sidebar or titlebar. Keep
  glass a system decision.

## 4. Pane anatomy

Keybindings (title + subtitle, banner first, action bar):

```
VStack(alignment: .leading, spacing: 0)
  VStack(alignment: .leading, spacing: 12)        .padding(20)
    ProblemBanner              (if config is broken)
    VStack(spacing: 2)
      Title      .headline
      Subtitle   .secondary
    Card       .settingsCard()
  Divider()
  HStack { Spacer(); Button }  .padding(.horizontal, 20) .padding(.vertical, 12)
```

General (title only, banner under it, no action bar):

```
ScrollView
  VStack(alignment: .leading, spacing: 16)        .padding(20)
    Title          .headline
    ProblemBanner  (if config is broken)
    Card           .settingsCard()   one per setting or related pair
    VStack(spacing: 8) { heading .headline; Card }
```

- Content padding: 20 on all sides.
- Section title: `.font(.headline)`. Subtitle (optional): default font, `.foregroundStyle(.secondary)`,
  grouped with the title in `VStack(alignment: .leading, spacing: 2)`.
- `ProblemBanner` placement differs today: above the title in Keybindings, below it in General.
  New panes follow Keybindings (banner first) so the error is the first thing read.
- Main stack spacing: 16 (General), 12 (Keybindings). Pick 16 for a form of separate cards, 12
  for one tall scrolling card.
- Labeled group (heading over a card, e.g. General's "Configuration file"): `VStack` spacing 8.
- Panes without an action bar end the stack with `Spacer()` so content stays top-aligned. General scrolls
  instead, because the error banner makes it taller than the window.
- Bottom action bar for pane-wide actions: `Divider()`, then trailing `HStack` padded 20 × 12.
  Destructive actions open a `.confirmationDialog` with a `role: .destructive` button.

### Card — `settingsCard()`

`extension View` in `SettingsWindow.swift`, internal, reusable as is.

- `RoundedRectangle(cornerRadius: 8)`.
- Fill `Color(nsColor: .controlBackgroundColor)`, content clipped to the shape.
- 1pt stroke `Color(nsColor: .separatorColor)`.

### Rows in a card

- Rows sit in `VStack(spacing: 0)` with a `Divider()` between rows, none before the first.
- Each row is padded 16 horizontal × 10 vertical.
- Every row ends with `.hoverHighlight()` after its padding: on pointer hover the whole row fills
  `Color.primary.opacity(0.05)`, edge to edge inside the card, no animation. Pointer feedback only:
  it also applies in read-only state, never uses the accent color, never means selection.
- Long lists: put the row stack in a `ScrollView`, and apply `.settingsCard()` to the `ScrollView`.

### `SettingRow`

In `SettingRow.swift`, internal, reusable as is.

```
HStack(spacing: 12)
  VStack(alignment: .leading, spacing: 2)
    title                      default font
    detail                     .callout, .secondary
  Spacer()
  control                      Button, Toggle(.switch, labelsHidden), etc.
.padding(.horizontal, 16) .padding(.vertical, 10) .hoverHighlight()
```

## 5. Components

### ProblemBanner (`SettingsWindow.swift`, internal)

Shown at the top of a pane while `config.json` is broken.

- `VStack(alignment: .leading, spacing: 6)`, full width, padding 12.
- Background `RoundedRectangle(cornerRadius: 8)` filled red at 10% opacity.
- Header: `Label` with red `exclamationmark.triangle.fill`, `.headline`.
- Detail: `.callout.monospaced()`.
- Note: `.callout`, `.secondary`.
- Buttons: Open Config…, Reload Config (push buttons).

### ComboField (`SettingsWindow.swift`, private)

The clickable shortcut field.

- Plain button, text frame width 130, 4pt vertical padding.
- Background `RoundedRectangle(cornerRadius: 6)` filled `windowBackgroundColor`.
- Stroke: `separatorColor` 1pt; accent 2pt while recording.
- Text: accent "Type shortcut…" while recording, `.secondary` "None" when unbound, else `.primary`.

### Slot notes

Under a `ComboField`, `VStack(alignment: .trailing, spacing: 2)`, text `.caption`.

- Duplicate shortcut: orange text, plus an orange `exclamationmark.triangle` before the field.
- Couldn't register / invalid recording: red text.
- While recording: `.secondary` "Esc to cancel · ⌫ to clear".

### Info icon + InfoBubble (`InfoTip.swift`)

- Icon: plain button, `info.circle`, `.secondary`; `.primary` while its tip shows. Sits 6pt after
  the row title.
- Shows on hover or keyboard focus, only while the window is key. Esc dismisses.
- Bubble: `.callout`, width 280, padding 10 × 8, `RoundedRectangle(cornerRadius: 6)`.
  Fill `controlBackgroundColor` (light) / `windowBackgroundColor` (dark), `separatorColor` stroke,
  shadow black 0.2 opacity, radius 6, y 3.
- Placed 5pt below the icon, left-aligned to it; flips above if it doesn't fit. Not hit-testable,
  hidden from accessibility (the icon carries the text as its accessibility value).
- Fill, stroke, radius and shadow come from `.bubbleSurface()`, shared with the copied notice (section 9).
- Enable on a container with `.presentsInfoTips(from: model)`.

### "Reloaded" confirmation (`GeneralPane.swift`)

- `HStack(spacing: 4)`: green `checkmark`, `.secondary` "Reloaded".
- Shown before the Reload Config button; clears after 2 seconds.

### Buttons

| Button | Style |
|---|---|
| Row actions (Open Config…, Reload Config) | Default push button |
| Reset (per row) | `.plain`; accent when the row differs from defaults, `.secondary` + disabled when it matches |
| "Use default ⌃⌥⌘…" | `.link`, only on unbound rows that have defaults |
| Remove / add shortcut | `.plain`, `.secondary`, `xmark.circle.fill` / `plus.circle`, in a 40pt column, with `.help` tooltips |
| Reset All to Defaults… | Push button in the action bar, destructive confirmation |
| Toggle | `.toggleStyle(.switch)`, `.labelsHidden()` |
| Number + stepper | `TextField` width 56, trailing-aligned, then `Stepper`, both `.labelsHidden()`, then a `.secondary` unit label |

Spacing inside a Keybindings row: `HStack(alignment: .top, spacing: 12)`; title and Reset get
`.padding(.top, 3)` to line up with the first field; stacked fields use spacing 6.

## 6. Theme and color semantics

SYZR's theme system is the macOS appearance: no custom theme, palette or app-level appearance
override. Light/dark comes from System Settings → Appearance, and `Color.accentColor` follows the
user's accent color. Semantic `NSColor`s resolve per appearance on their own; the one explicit
branch is `bubbleSurface()`, which reads `@Environment(\.colorScheme)` to pick its fill. A new pane
needs no theme code: use the colors below and check both appearances.

| Meaning | Color |
|---|---|
| Error, broken config | `.red` (banner fill at 0.1 opacity) |
| Duplicate shortcut warning | `.orange` |
| Active, recording, changed from default | `Color.accentColor` |
| Muted, unbound, hints, subtitles | `.secondary` |
| Success | `.green` (checkmark only) |
| Card surface | `controlBackgroundColor` |
| Field surface, dark-mode bubble | `windowBackgroundColor` |
| Strokes | `separatorColor` |

No literal colors: the dark tile in the About pane is part of the app icon image.

## 7. About pane (`AboutPane.swift`)

- Centered `VStack(spacing: 8)` filling the pane; no padding, no card.
- App icon: `NSApp.applicationIconImage` in a 64 × 64 frame. The visible tile is about 52pt because the
  icon includes its transparent margin. No background, corner radius or shadow. Hidden from
  accessibility. Unbundled debug builds show the generic macOS icon.
- Icon sources: `icon/*.svg`, redrawn by hand at 16 and 32 px. After editing one, run `mise run icons`
  to rebuild `icon/AppIcon.icns`, which `scripts/bundle.sh` copies into the app.
- "SYZR": `.title`, bold.
- Version: `.secondary`, selectable; "Version X (build)" from the bundle, else "Development build".
- Blurb: centered text, width 240, 8pt extra top padding.
- Links: `HStack(spacing: 6)`, 4pt extra top padding: "Report an Issue", a `.secondary` "·" hidden from
  accessibility, then the support email. Both are plain `Link`s in the default font and link color.

## 8. Adding a pane — checklist

Example: a "Modes" pane.

1. Add a `SettingsSection` case with `title` and an SF Symbol `symbolName`.
2. Add its case to `SettingsView.selectedPane`.
3. Create `ModesPane.swift`:
   - Leading `VStack` spacing 16, `.padding(20)`, `Spacer()` at the end (or an action bar).
   - `.headline` title, `.secondary` subtitle in a spacing-2 stack.
   - Show `ProblemBanner` at the top if the pane edits `config.json`.
   - Rows (16 × 10, `Divider` between) inside `.settingsCard()`.
   - Pane-wide actions in a bottom action bar (`Divider` + 20 × 12 trailing `HStack`).
4. Use the colors in section 6 only for their meaning.

### Do

- Reuse `settingsCard()`, `ProblemBanner`, `SettingRow`.
- Use system semantic colors and standard controls; they pick up glass and dark mode for free.
- Corner radii: 8 for cards and banners, 6 for small fields and bubbles.
- Check light and dark, and the macOS 13–15 look, before review.

### Don't

- Put fills, materials or `glassEffect` over the sidebar or titlebar.
- Hard-code RGB colors or add new corner radii.
- Add a second sidebar style, a toolbar, or make the window resizable.
- Use `.link` buttons for anything but "apply a suggestion" actions.

## 9. Copied notice (`CopiedNotice.swift`)

Floating "Copied to clipboard!" bubble, shown after Share SYZR copies its message.

- `HStack(spacing: 4)`: green `checkmark`, text in `.primary`, both `.callout`. Padding 10 × 8, `.bubbleSurface()`.
- Centered under the menu bar item, 5pt below the menu bar, at least 8pt from the screen's side edges.
  Full screen or auto-hidden menu bar: same spot, it stays when the menu bar slides away.
- Visible for 2 seconds; sharing again restarts the time, notices never stack.
- Fades in and out over 0.15 seconds; no fade with Reduce Motion.
- Borderless non-activating `NSPanel` at status bar level: click-through, never takes focus, shows on
  every Space and while the app is hidden.
- VoiceOver announces the text.
