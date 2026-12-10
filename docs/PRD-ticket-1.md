# PRD — SYZR v1: menu bar window sizer (Ticket #1)

Branch: `t1-create-the-initial` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t1`
Status after PRD: → Development (no design pass needed, see §8)

## 1. What we're building

SYZR is a native macOS menu bar app that resizes and moves the focused window with global
keyboard shortcuts. A **mode** (1 / 2 / 5 / 10 / 25 %) sets the step size, as a percentage
of the screen's usable width, that grow/shrink shortcuts add or remove. The menu bar title
always shows the active mode (e.g. `5%`).

## 2. Who it's for

Keyboard-first macOS users (developers, writers, anyone with a big monitor) who want
fine-grained, repeatable window widths without dragging edges and without a full tiling
window manager.

## 3. Problem it solves

- Dragging window edges is slow and imprecise; macOS has no "make this a bit wider" command.
- Existing tools snap to fixed layouts (halves, thirds); SYZR gives incremental control with
  a user-picked step size, and respects left/right-justified windows so they stay put
  against the screen edge while resizing.

## 4. Tech constraints

- Swift + AppKit, macOS 13+. No third-party dependencies.
- Menu bar only: `LSUIElement = YES` (no Dock icon, no main window).
- Window control: Accessibility API (`AXUIElement`, `kAXPositionAttribute`, `kAXSizeAttribute`).
- Hotkeys: Carbon `RegisterEventHotKey` + `InstallEventHandler`.
- Persistence: `UserDefaults` (single key `mode`, stores the percent int).
- Project layout (recommended, keeps it buildable/testable from the CLI):
  - SwiftPM package: `SyzrCore` library (pure geometry + mode model, no AppKit UI) +
    `Syzr` executable (AppKit, AX, hotkeys) + `SyzrCoreTests`.
  - `scripts/bundle.sh`: `swift build -c release`, assembles `SYZR.app` with `Info.plist`
    (`LSUIElement`, bundle id `com.syzr.app`), ad-hoc `codesign -s -`.
  - The app must run as a bundle: Accessibility permission attaches to the bundle identity;
    a bare binary run from a terminal would attach to the terminal instead.
  - Known dev annoyance: ad-hoc re-signing can invalidate the granted permission after a
    rebuild; re-toggle SYZR in System Settings → Privacy & Security → Accessibility.

## 5. How it works

### 5.1 Menu bar item
- Title: current mode, e.g. `5%`.
- Menu items, in order:
  1. `1%`, `2%`, `5%`, `10%`, `25%` — active one has a checkmark; selecting sets mode.
  2. `Grant Accessibility…` — shown only while `AXIsProcessTrusted()` is false; opens
     `x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility`.
  3. separator, `Quit SYZR` (⌘Q).
- Mode persists in `UserDefaults`; missing/invalid stored value → default `5%`.
- On launch, if not trusted: call `AXIsProcessTrustedWithOptions` with prompt = true once.
  Re-check trust each time the menu opens (`menuWillOpen`) to hide the entry once granted.

### 5.2 Shortcuts (all `ctrl+option+cmd` = ⌃⌥⌘)

| Keys | Key code | Action |
|---|---|---|
| ⌃⌥⌘0 | `kVK_ANSI_0` | Cycle mode 1→2→5→10→25→1; title updates immediately |
| ⌃⌥⌘= (also ⌃⌥⌘⇧=, i.e. `+`) | `kVK_ANSI_Equal` | Grow width |
| ⌃⌥⌘- | `kVK_ANSI_Minus` | Shrink width |
| ⌃⌥⌘→ | `kVK_RightArrow` | Move right |
| ⌃⌥⌘← | `kVK_LeftArrow` | Move left |
| ⌃⌥⌘F | `kVK_ANSI_F` | Fill visibleFrame |
| ⌃⌥⌘H | `kVK_ANSI_H` | Full height |

- "Shift optional" for grow = register the `=` hotkey twice (with and without shift).
- Registration failure (combo taken by another app): log via `os_log`, keep running.
- Window-action hotkeys with no AX trust, no focused window, or AX error: silent no-op
  (log only). Mode cycling works regardless of trust.

### 5.3 Target window and screen
- Focused window: `NSWorkspace.shared.frontmostApplication` → `AXUIElementCreateApplication(pid)`
  → `kAXFocusedWindowAttribute`.
- Screen: the `NSScreen` whose frame contains the window's center; fallback = screen with
  largest intersection, then `NSScreen.main`. Use that screen's `visibleFrame` (excludes
  menu bar + Dock) as `V`.
- **Coordinate conversion (must get right):** AX uses top-left origin global coords; AppKit
  uses bottom-left. With `H0 = NSScreen.screens[0].frame.height`:
  `axY = H0 - (appKitY + height)` and the reverse. Do all geometry in one space (AppKit),
  convert at the AX boundary. Write position before size, then size, then position again
  (some apps clamp size against the old position).

### 5.4 Geometry rules (pure functions in `SyzrCore`)
Inputs: window frame `W`, usable frame `V`, `step = round(V.width * mode / 100)`,
`minWidth = 200` pt. All results rounded to whole points.

Definitions:
- `leftJustified` = `|W.minX - V.minX| <= 2`
- `rightJustified` = `|W.maxX - V.maxX| <= 2`
- Before any action, normalize: clamp `W.width` to `V.width` and slide `W` horizontally
  so it lies inside `V`.

**Grow (`+`)** — new width `w' = min(W.width + step, V.width)`
- left-justified (incl. both-justified): keep `minX = V.minX`, extend right.
- right-justified only: keep `maxX = V.maxX`, extend left.
- free: extend `(w' - W.width)/2` each side; if one side hits `V`'s edge, pin that edge and
  put the remainder on the other side.

**Shrink (`-`)** — new width `w' = max(W.width - step, minWidth)`; if `W.width <= minWidth` no-op.
- left-justified (incl. both-justified, i.e. full-width): keep `minX`, shrink from right.
- right-justified only: keep `maxX`, shrink from left.
- free: remove `(W.width - w')/2` from each side (center preserved).

**Move right (→)**
- right-justified: shrink from the left by `step` (keep `maxX = V.maxX`, floor `minWidth`).
- else if `W.maxX + W.width > V.maxX`: right-justify (`minX = V.maxX - W.width`).
- else: `minX += W.width`.

**Move left (←)** — mirror image:
- left-justified: shrink from the right by `step` (keep `minX = V.minX`, floor `minWidth`).
- else if `W.minX - W.width < V.minX`: left-justify (`minX = V.minX`).
- else: `minX -= W.width`.

**Fill (F)** — `W = V` (not native fullscreen).

**Full height (H)** — `y = V.minY`, `height = V.height`; x and width unchanged.

Vertical position/height are untouched by every action except F and H.

Apps that enforce their own min/max size may refuse the exact frame; SYZR does not retry
or fight it.

## 6. Acceptance criteria

- [ ] App launches with no Dock icon; menu bar shows persisted mode (default `5%`).
- [ ] Selecting a mode in the menu updates the checkmark + title and survives relaunch.
- [ ] Without Accessibility trust: system prompt on launch + `Grant Accessibility…` entry
      that opens the right Settings pane; entry disappears once granted.
- [ ] All 7 hotkeys work from any frontmost app, incl. ⌃⌥⌘⇧= for grow.
- [ ] Unit tests (`swift test`) cover every rule in §5.4: free / left / right / both-justified
      for grow and shrink; clamp at `V.width`; clamp at `minWidth`; move-right/left normal,
      overflow-justify, and already-justified-shrink cases; the 2 pt tolerance; a non-zero
      `V.origin` (secondary display / Dock on left); normalization of an off-screen window.
- [ ] Manual check on a real window for each shortcut, on a single display and on a
      secondary display (window stays on its own screen).

## 7. Out of scope (v1)

Native fullscreen Spaces, cross-display moves, vertical resize/move beyond H, custom hotkeys
or mode values, snapping/tiling layouts/per-app rules, sandboxing/notarization/auto-update,
launch at login, an app icon or custom menu bar glyph.

## 8. Design decision

No Design lane. The only UI is a standard system `NSStatusItem` + `NSMenu` whose text and
items are fully specified above; there are no layouts, visuals or flows for a designer to
decide.

## 9. Decisions taken on the ticket's assumptions (all accepted as defaults)

- Justified tolerance 2 pt; step is % of usable screen width, not window width.
- Height = ⌃⌥⌘H (⌘⌥H is the system "Hide Others").
- Fill = visibleFrame, not native fullscreen.
- Screen = one containing window center; no cross-screen moves.
- Modes fixed at 1/2/5/10/25.
- Added by this PRD: `minWidth = 200` pt; full-width window counts as left-justified;
  default mode 5%; failures are silent no-ops with logging.
