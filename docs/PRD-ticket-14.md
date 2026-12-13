# PRD: Info icons in the Settings shortcut list (Ticket #14)

Branch: `t14-add-info-icons` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t14`
Status after PRD: → Design (it has UI, see §9), then Development
Builds on: `docs/PRD-ticket-12.md` (Settings window)

## 1. What we're building

A small muted ⓘ after each action name in the Settings shortcut list. Hovering over it, or moving
keyboard focus to it, opens a small bubble that says in plain language what the action does.

It is a SwiftUI rebuild of `InfoTip` from the Project Tracker app
(`~/Code/Projects/ProjectTracker/electron-app/src/components/InfoTip.vue`).

## 2. Who it's for

- New users who open Settings to find out what SYZR can do.
- Existing users who meet an action they haven't used, or forget how two of them differ (Grow and
  Extend left, for example).
- Keyboard and VoiceOver users, who need the same explanation without a mouse.

## 3. Problem it solves

The list shows names only. It doesn't say that most actions depend on the current mode percentage,
or that Move left narrows a window that is already at the left edge. Today the only way to learn
this is to press the shortcut and watch.

## 4. How it works

### 4.1 The icon
- One per row, right after the action name, on the same line. Rows keep their current height.
- `info.circle` SF Symbol in the secondary color. No new dependency or image asset.
- Clicking it does nothing.

### 4.2 Opening and closing
- Opens on pointer hover or keyboard focus. Closes when neither applies.
- Esc closes an open bubble, whether hover or focus opened it. It stays closed until the pointer or
  focus leaves and comes back. Esc does not close the Settings window.
- Only one bubble is visible at a time. If one icon has focus and the pointer is on another, the
  hovered one wins.
- The bubble closes when the Settings window closes or stops being the key window.

### 4.3 The bubble
- Below the icon, left aligned with it, at most 280 pt wide, text wraps.
- Never cut off. The list scrolls, so a bubble drawn inside it would be clipped on the last rows.
  If there is no room below, it may open above.
- Uses system colors so it follows light and dark mode.
- Plain text only: no links or buttons.

### 4.4 While a shortcut is being recorded
- Hovering an icon still shows its bubble and does not stop the recording.
- Esc goes to the recorder first and cancels the recording, as it does now.
- Clicking an icon stops the recording, because a click anywhere outside the field already does
  that (#12 §6.3). The icon adds no behavior of its own.

### 4.5 When config.json is broken
Icons work as usual. Only the shortcut fields, their buttons and Reset are disabled.

### 4.6 VoiceOver
- The icon's label names the action, e.g. "About Grow".
- The explanation is readable from the icon without opening the bubble. Expose it as the
  accessibility value, not only as a hint, because users can turn hints off.

## 5. The text

Checked against `Layout.swift`, `Displays.swift`, `StatusMenu.swift` and `FocusedWindow.swift`.
Design may tighten the wording but must keep the facts.

| Action | Text |
|---|---|
| Cycle mode | Switches to the next mode, then back to the first. The mode is the percentage in the menu bar. It sets how far the Grow, Shrink and Extend shortcuts change a window each time. |
| Grow | Makes the window wider by the current mode percentage of the screen width. It widens on both sides, but an edge touching the side of the screen stays put. |
| Shrink | Makes the window narrower by the current mode percentage of the screen width, down to a minimum width. It narrows on both sides, but an edge touching the side of the screen stays put. |
| Move left | Moves the window left by its own width, stopping at the edge of the screen. If it is already at the left edge, it gets narrower by one mode step instead. |
| Move right | Moves the window right by its own width, stopping at the edge of the screen. If it is already at the right edge, it gets narrower by one mode step instead. |
| Extend left | Moves only the left edge outward, by the current mode percentage of the screen width. The right edge stays put. Stops at the edge of the screen. |
| Extend up | Moves only the top edge up, by the current mode percentage of the screen height. The bottom edge stays put. Stops at the top of the usable screen. |
| Extend down | Moves only the bottom edge down, by the current mode percentage of the screen height. The top edge stays put. Stops at the bottom of the usable screen. |
| Fullscreen (`fill`) | Makes the window cover the whole usable screen. The menu bar and Dock stay visible, and no separate Space is created. |
| Full height | Makes the window as tall as the usable screen. Its width and left-to-right position stay the same. |
| Center | Centers the window at 52% of the screen width and full height. |
| Display next | Sends the window to the next display, going left to right and then back to the first. It keeps its relative size and position. Does nothing with one display. |
| Display previous | Sends the window to the previous display, going right to left and then around to the last. It keeps its relative size and position. Does nothing with one display. |
| Restore | Puts the window back to the size and position it had before SYZR first changed it. Does nothing if SYZR hasn't changed it since the last restore. |

For #16, when both tickets have merged:

| Action | Text |
|---|---|
| Extend right | Moves only the right edge outward, by the current mode percentage of the screen width. The left edge stays put. Stops at the edge of the screen. |

The text is fixed. It says "the current mode percentage" and does not insert the live number.

## 6. Technical notes

- **Text lives in `SyzrCore`**, next to `HotKeyAction.label` in `ConfigEditing.swift`, as a
  `switch` over every case with **no `default`**. A new action without text then fails the build.
- **`.disabled(model.isReadOnly)` covers the whole list today**, so an icon inside a row would be
  disabled too and couldn't take focus. Apply it to the row's shortcut controls and Reset instead.
- **The bubble must not become the key window.** `SettingsWindow.windowDidResignKey` stops
  recording, and `windowDidBecomeKey` reloads the config, which also stops it. SwiftUI `.popover`
  is the first thing to try, because it isn't clipped by the scroll view, but check this case.
  `[~60% confidence that a text-only popover leaves the Settings window key; needs a quick spike]`
  If it takes key status, use a non-activating child panel or draw the bubble above the scroll view.
- **`.help()` alone is not enough.** It gives a hover tooltip but doesn't open on keyboard focus.
- **Esc:** `SettingsWindow` already has a local key monitor (`intercept`). Extend that one rather
  than adding a second, so the recorder clearly gets Esc first.
- **Keyboard focus on macOS 13:** the icon has to be reachable with Tab. On some macOS versions
  non-text controls only take Tab focus when "Keyboard navigation" is on in System Settings.
  Following that setting is fine.
- One SwiftUI view taking the action's name and text is enough. Nothing else needs it yet.

### Other tickets on the same code (checked 2026-12-12)

| Ticket | State | Effect here |
|---|---|---|
| #18 Fullscreen label | Merged; this branch is behind it | Merge `origin/main` before starting. The row now reads "Fullscreen"; the case is still `fill`. |
| #15 Settings sidebar | PR #17 open | Moves the list into `KeybindingsPane` and clips it to a rounded card (`settingsCard()`), another reason not to draw the bubble inside the list. The same `.disabled` line moves. |
| #16 Extend right | PR #13 open | Adds `extendRight`. Whichever merges second gets a build error until the §5 text is added. |
| #17 Group Extend rows | PR #15 open | Only reorders `HotKeyAction` cases. No effect on the text. |

## 7. Acceptance criteria

1. Every action row in Settings has an info icon right after its name.
2. Hover or keyboard focus opens the bubble with that action's text. It closes when both have left.
3. Esc closes an open bubble and leaves the Settings window open.
4. Clicking an icon does not open, pin or change anything.
5. The bubble is fully visible for the first and last rows, at any scroll position, at most 280 pt
   wide.
6. Each text matches §5, or a Design revision that keeps the same facts.
7. An action without text fails the build.
8. Each icon can be reached by keyboard. VoiceOver reads the action name and the explanation.
9. With a broken config.json, icons still work by mouse and keyboard, and the shortcut controls
   stay disabled.
10. Hovering an icon during recording does not stop it, and the next shortcut pressed is saved.
    Using an icon never starts a recording.
11. Readable in light and dark mode.
12. Existing tests pass. Action names, shortcuts and window behavior are unchanged.

## 8. Verification

Automated (`Tests/SyzrCoreTests/ConfigEditingTests.swift`, run with `scripts/test.sh`):
- Every `HotKeyAction` has non-empty text, and no two are the same.
- The Center text contains the percentage from `Layout.centerWidthFraction`, so the two can't drift
  apart.

Manual, in the running app:
- Hover, Tab, Esc and click on the first and last rows, in light and dark mode.
- Start recording, hover over an icon, then press a shortcut: it is saved.
- Break `config.json`, then check icons by mouse and keyboard.
- VoiceOver on one row.

Also add the icons to the Settings section of `feature-map.md`.

## 9. Design pass

Needed: this adds a visible control and a bubble. Design owns the icon's size, spacing and hover
look, the bubble's styling and any opening delay, and the final wording of §5. The behavior in §4
is fixed.

Reference: `~/Code/Projects/ProjectTracker/electron-app/docs/pr-screenshots/t182-agent-prompt-tip.png`

## 10. Out of scope

- Changing what any action does, its name or its default shortcut
- Regrouping rows (#17) or adding Extend right (#16)
- Icons in the menu bar menu, or anywhere outside the shortcut list
- Replacing the existing `.help()` tooltips on `+` and `×`
- Changes to the Project Tracker app

## 11. Open questions

None.
