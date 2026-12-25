# PRD — Four-finger trackpad swipes (Ticket #32)

> **Changed 2026-12-24 (user decision, after a check on a real trackpad): swipes use three fingers, not four.**
> macOS can move its Spaces swipe to four fingers only, which frees three fingers and keeps both gestures.
> Read "four fingers" below as three, and "fifth finger" as fourth. In §5, the note tells users to set the
> macOS gesture to four fingers instead of Off. Four-finger swipes now do nothing in SYZR.
>
> **Added 2026-12-25 (user request): swipe up = Fullscreen (`fill`), swipe down = Center, no modifiers.**
> This replaces the rule that vertical travel cancels a gesture. The note also covers Mission Control and App Exposé.

Branch: `t32-four-finger-touch` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t32`
Status after PRD: → Design (new Settings pane, see §8)

## 1. What we're building

Horizontal four-finger trackpad swipes that trigger four existing window actions, plus a
"Touchpad bindings" pane in Settings that lists them and turns them on or off.

| Gesture | Modifiers held | Action |
|---|---|---|
| Swipe left | none | `moveLeft` |
| Swipe right | none | `moveRight` |
| Swipe left | exactly ⌃⌥⌘ | `extendLeft` |
| Swipe right | exactly ⌃⌥⌘ | `extendRight` |

Swipes are a new trigger only. The window math in `Layout.swift` does not change.

## 2. Who it's for

SYZR users on a MacBook or Magic Trackpad who want to place windows without reaching for a
three-modifier shortcut.

## 3. Problem it solves

Every SYZR action needs a ⌃⌥⌘ chord today. Move is one of the most repeated actions, and the hand is
often already on the trackpad.

## 4. Requirements

### 4.1 Gesture recognition (new file in `Sources/SyzrCore`)

Pure logic with no framework calls, so it can be tested with made-up touch frames. It takes the
touching fingers (identifier and normalized position) for each frame and reports a left or right swipe.

- Tracking starts when exactly four fingers are touching. Their positions at that moment are the baseline.
- A swipe is recognized when the average horizontal travel passes a threshold, horizontal travel
  clearly exceeds vertical travel, and all four fingers moved the same way (this rejects pinches).
- It fires as soon as the threshold is passed, without waiting for the fingers to lift.
- After firing, nothing else fires until every finger has lifted. Holding or reversing does nothing.
- A fifth finger, or mostly vertical travel past the threshold, cancels the gesture until every
  finger has lifted.
- Dropping below four fingers before the threshold cancels tracking. Returning to four starts a new baseline.
- Direction is the physical finger direction. The "Natural scrolling" setting has no effect.
- Thresholds are named constants. Starting point: 10% of trackpad width, and horizontal travel at
  least twice vertical. Development tunes them on a real trackpad.

### 4.2 Gesture-to-action mapping (`SyzrCore`)

- One function takes a direction and the held modifiers and returns `HotKeyAction?`, per the table in §1.
- Any other modifier set (for example ⌘ alone, or ⌃⌥⌘⇧) returns nil and nothing happens.
- Only ⌃ ⌥ ⌘ ⇧ count. Caps Lock and Fn are ignored, as in the existing `carbonModifiers`.

### 4.3 Reading the trackpad (new file in `Sources/Syzr`)

- Read raw touches from the private `MultitouchSupport.framework`. No public API reports these
  gestures system-wide.
- Load it at runtime with `dlopen`/`dlsym`, not by linking. If Apple removes or changes it, SYZR still
  launches, logs an error, and hotkeys keep working.
- Listen to the built-in trackpad and external Magic Trackpads. A Magic Mouse must not trigger actions.
- Keep working after sleep/wake and after a trackpad connects or disconnects, without a relaunch.
- Touch callbacks arrive off the main thread. Copy the touch data inside the callback, and run
  actions on the main thread.
- With the toggle off, stop listening to the devices altogether.

### 4.4 Running the action (`Sources/Syzr/main.swift`)

- Read `NSEvent.modifierFlags` when the swipe is recognized, map it, then call the existing
  `handler(for:)`. Swipes then share the hotkeys' step size (active mode), focused window lookup,
  `slideInside` correction and saved Restore frame.
- One swipe runs one action. The hotkey repeat (#27) does not apply.
- No Accessibility grant → nothing happens, because `FocusedWindow.current()` already returns nil.
- While a shortcut is being recorded, recognized swipes are dropped. Use the existing
  `setHotKeysSuspended` hook. A swipe made during recording must not fire once recording ends.
- Swipes do not depend on the hotkey bindings: they still work if the user unbinds or rebinds Move or Extend.

### 4.5 Config (`Config.swift`, `ConfigEditing.swift`)

- New optional top-level key `"touchpadSwipes"`, a boolean. Missing → `true`. No migration.
- Anything but `true` or `false` (including `1` and `"true"`) → `touchpadSwipes: must be true or false`,
  handled like every other config error.
- Follow the `centerWidth` pattern (#26): add it to `topLevelKeys`, `defaultJSON` and `serialized()`;
  add `withTouchpadSwipes(_:)`; carry it through `replacingCombos`, `resettingBindings` and `withCenterWidth`.
- Takes effect on save or Reload Config, without a relaunch.

### 4.6 Settings pane (new `TouchpadPane.swift`)

- New `SettingsSection` titled "Touchpad bindings", between Keybindings and About.
- Follows `DESIGN.md` §8: `ProblemBanner` first, title and subtitle, then cards. `SettingRow` becomes
  internal and moves to its own file, as `DESIGN.md` §4 asks.
- Contents:
  1. On/off toggle for four-finger swipes, saved to `config.json`, with `saveError` shown on failure.
     Disabled while the config is broken.
  2. The four gestures and their actions, using `HotKeyAction.label`. Read-only, dimmed when the toggle is off.
  3. The macOS conflict note (§5).
- If the framework could not be loaded, the pane says swipes are unavailable on this version of macOS.
- Rows have VoiceOver labels that read the gesture, modifiers and action in words.

### 4.7 Docs

- `feature-map.md`: a section for touchpad swipes, the new config key and the new pane.
- `DESIGN.md` §2: add the section to the sidebar table and diagram.

## 5. Conflict with the macOS Spaces swipe

macOS uses horizontal three- or four-finger swipes for "Swipe between full-screen applications"
(System Settings > Trackpad > More Gestures). SYZR cannot stop that gesture, so both would happen.

**This changes an assumption in the ticket.** The ticket suggests setting the gesture to three fingers.
Users report that four-finger swipes still switch Spaces with that setting:
[Apple Community 1](https://discussions.apple.com/thread/255197704),
[Apple Community 2](https://discussions.apple.com/thread/5471328?page=4).
[~85% confidence that this still holds on current macOS. Development checks it on a real trackpad.]

- The note therefore tells users to turn the gesture **Off**, and mentions that ⌃← and ⌃→ can still
  switch Spaces.
- Proposed copy: "macOS also uses this swipe to switch Spaces. To stop both from happening, set
  “Swipe between full-screen applications” to Off in System Settings > Trackpad > More Gestures."
- If the check shows that three fingers does free up the four-finger swipe, the note offers both choices.
- The note is always visible. SYZR does not read or change the system setting.

## 6. Acceptance criteria

1. Free window: a four-finger swipe moves it left or right by its own width, stopping at the screen edge.
2. Left-justified and swiping left: only the right side shrinks, by the mode step. Right-justified and
   swiping right: only the left side shrinks, by the mode step.
3. ⌃⌥⌘ + swipe right grows the right side by the mode step. ⌃⌥⌘ + swipe left grows the left side. The
   opposite edge stays put.
4. No swipe takes the window past the visible screen area.
5. Each result matches the hotkey for the same action from the same starting frame.
6. One swipe runs one action, however long the fingers stay down.
7. Two-, three- and five-finger swipes, vertical swipes, pinches and other modifier sets do nothing in SYZR.
8. The pane shows the toggle (on by default), the four gestures and the conflict note.
9. Turning the toggle off stops swipes at once. The choice survives a relaunch and a shortcut reset.
10. A config without the key behaves as on. An invalid value shows the config error banner.
11. Swipes do nothing while a shortcut is being recorded, and work again afterwards.
12. Swipes do nothing without Accessibility. The existing Grant Accessibility flow is unchanged.
13. Swipes still work after sleep/wake and after reconnecting a Magic Trackpad.
14. A Developer ID build with hardened runtime reads swipes and passes notarization.
15. `feature-map.md` and `DESIGN.md` are updated, and `scripts/test.sh` passes.

## 7. Tests and checks

Automated (`Tests/SyzrCoreTests`):
- Mapping: both directions with no modifiers and with ⌃⌥⌘; ⌘ alone and ⌃⌥⌘⇧ return nil.
- Recognizer: left and right fire once; holding and reversing do not fire again; a new swipe after
  lifting does; three fingers, five fingers, vertical, pinch and travel below the threshold do not fire.
- Config: missing key → true; both values parse; `1`, `"true"` and `null` are rejected; the value
  survives serializing and every config edit.

By hand, on a real trackpad: criteria 1–7 and 11–13, plus the §5 check.

Checked while writing this PRD, on macOS 27.3: the framework loads through `dlopen` from an unsigned
script, the device list, callback, start and stop functions are present, and the trackpad is listed.
Not checked: receiving touches, hardened runtime, and notarization.

**Do criterion 14 first.** [~75% confidence that no extra entitlement is needed.] If it fails, stop
and raise it before building the rest.

## 8. Design

Needs Design under the board rule: this adds a Settings pane. Decide:
- How a gesture row looks (symbol, text or both) and how ⌃⌥⌘ is shown.
- Card grouping: toggle, gestures and note.
- Style of the conflict note. It is advice, not an error, so not red. Decide whether it gets a button
  that opens Trackpad settings.
- Sidebar SF Symbol, available on macOS 13.
- The toggle-off, broken-config and swipes-unavailable states.

## 9. Out of scope

- Three-finger, vertical, pinch and tap gestures; Magic Mouse gestures
- Rebinding gestures or their modifiers
- Sensitivity settings
- Blocking, reading or changing the macOS Spaces swipe
- Changes to the move and extend math

## 10. Risks

- Private framework: Apple can change it in any macOS update. Runtime loading limits the damage to swipes.
- On by default: a user who keeps the Spaces swipe gets both effects on a four-finger swipe after
  updating. The ticket asks for this default; the note and the toggle are the remedy.

## 11. Open questions

None.
