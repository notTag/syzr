# PRD — Touchpad bindings customization (Ticket #33)

> **Changed 2026-12-27 (user decision, #40): four-finger swipes are removed.** The finger count picker and
> `touchpadFingers` below no longer exist; swipes always use three fingers. See `docs/PRD-ticket-40.md`.

Branch: `t33-touchpad-bindings-customization` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t33`
Status after PRD: → Design (new visible UI in the Touchpad bindings pane, see §8)

## 1. What we're building

Two settings in the Touchpad bindings pane:

1. **Finger count**: swipes use three fingers (today) or four.
2. **Extend modifiers**: the modifier set held for Extend left / Extend right swipes (today hard-coded ⌃⌥⌘), recorded like a keybinding.

Both persist in `config.json`. Swipe directions and their actions stay fixed.

## 2. Who it's for

SYZR users whose macOS gestures already use three fingers (Mission Control, Spaces, three-finger drag) and who would rather move SYZR to four, and users whose hands or other apps make ⌃⌥⌘ awkward to hold while swiping.

## 3. Problem it solves

#32 shipped three fingers because macOS Spaces defaults to four on many setups. That trades one conflict for another: users with three-finger drag on get no swipes at all, and users who keep Mission Control / Spaces on three fingers get both actions at once. A finger-count choice lets each user pick the free count. The fixed ⌃⌥⌘ chord is the only Extend option today, and some users can't comfortably hold three modifiers and swipe.

## 4. Requirements

### 4.1 Recognizer (`Sources/SyzrCore/SwipeRecognizer.swift`)

- `static let fingerCount = 3` becomes an instance `let fingerCount`, set by `init(fingerCount: Int = 3)`. Every `Self.fingerCount` use becomes `fingerCount`. No other logic change: more fingers than the count → wait for lift; fewer → idle.
- Thresholds (`minimumHorizontalTravel`, `minimumVerticalTravel`, `axisDominance`) unchanged.

### 4.2 Gesture table (`Sources/SyzrCore/TouchpadGesture.swift`)

- Remove `private static let extendModifiers` and `static let all`. Add `public static let defaultExtendModifiers = controlKey | optionKey | cmdKey`.
- `public static func all(extendModifiers: Int) -> [TouchpadGesture]`: same six rows, same order, Extend rows carry the given modifiers. Plain rows keep `modifiers: 0`.
- `action(for:modifiers:)` gains `extendModifiers:` and looks up in `all(extendModifiers:)`. Held modifiers must match exactly, as today.
- `spokenDescription` takes the finger count: `spokenDescription(fingers: Int)` → "Swipe left with four fingers", "… while holding Control and Shift". Word for the count: `3 → "three"`, `4 → "four"` (one small helper shared with the pane, e.g. `TouchpadGesture.fingerWord(_:)`).

### 4.3 Modifier text (`Sources/SyzrCore/KeyCombo.swift`)

- Extract the modifier loop in `KeyCombo.parse` into `static func parseModifiers(_ names: some Sequence<String>) throws -> Int` (uses `modifierMasks`, same "unknown modifier" error). `parse` calls it.
- Add `static func canonicalText(forModifiers:) -> String` using `canonicalModifierOrder` (`ctrl+option+cmd+shift` order). `canonicalText` on a combo reuses it.
- Make `symbols(forModifiers:)` / `spokenNames(forModifiers:)` reachable from the `Syzr` target if the pane needs them (today they're internal to SyzrCore; `TouchpadGesture.symbols` already covers the rows).

### 4.4 Config (`Config.swift`, `ConfigEditing.swift`)

- New fields on `Config`: `touchpadFingers: Int`, `touchpadModifiers: Int` (Carbon mask, like `KeyCombo.modifiers`).
- Defaults: `defaultTouchpadFingers = 3`, `defaultTouchpadModifiers = TouchpadGesture.defaultExtendModifiers`. Add both keys to `topLevelKeys` and to `defaultJSON` (`"touchpadFingers": 3`, `"touchpadModifiers": "ctrl+option+cmd"`), after `touchpadSwipes`.
- Parse:
  - `touchpadFingers`: `exactInteger` in `[3, 4]`, else `ConfigError("must be 3 or 4").at("touchpadFingers")`.
  - `touchpadModifiers`: a string split on `+` (trim, lowercase, empty token = error, same as `KeyCombo.parse`), parsed with `parseModifiers`. Any alias in `modifierMasks` is accepted (`alt`, `opt`, `control`, `command`). Not a string → "must be a string like \"ctrl+option+cmd\"". Empty set → "needs at least one modifier". Errors prefixed `touchpadModifiers`.
  - Missing key → default. Any error → existing config problem banner (no new UI).
- Serialize both keys on every save, after `touchpadSwipes`: `"touchpadFingers": 4,` and `"touchpadModifiers": "ctrl+shift",` (canonical text). Note: canonical spelling is `option`, not `alt` (matches `bindings`); the ticket's `ctrl+alt+cmd` example still parses.
- The memberwise `init` in `ConfigEditing.swift` gains both fields with defaults. Every `with…` / `replacingCombos` / `resettingBindings` passes them through. Add `withTouchpadFingers(_:)` and `withTouchpadModifiers(_:)`.
- `resettingBindings()` ("Reset all" on Keybindings) leaves both touchpad settings alone.

### 4.5 Monitor + wiring (`TrackpadSwipeMonitor.swift`, `main.swift`)

- `TrackpadSwipeMonitor.fingerCount: Int = 3`. On change, replace every recognizer in `recognizers` with `SwipeRecognizer(fingerCount:)` (no device restart needed). `startListening` builds recognizers with the current count.
- `main.swift`, both places that set `trackpadSwipes.isEnabled` (`connectTrackpadSwipes` and the reload path): also set `trackpadSwipes.fingerCount = activeConfig.touchpadFingers`.
- `perform(direction)`:
  - three-finger-drag guard applies only when `activeConfig.touchpadFingers == 3`
  - lookup passes `extendModifiers: activeConfig.touchpadModifiers`
- Config edits already reload through `settings.save` → `reloadConfig()`, so the next swipe uses the new values.

### 4.6 Modifier recording (`SettingsWindow.swift`)

A modifier-only variant of the existing recorder; same states, same look.

- Model: add `@Published private(set) var isRecordingSwipeModifiers = false`, with `startRecordingSwipeModifiers()` / stop sharing the hotkey suspension in `startRecording` / `stopRecording` (suspend when the first recording starts, resume when none is active). Starting one recording stops the other. `stopRecording()` (called on section change, window resign, close, mouse click) also stops this one.
- Event monitor: add `.flagsChanged` to the `addLocalMonitorForEvents` mask. In `intercept`, while recording swipe modifiers:
  - `.flagsChanged`: track the largest set of ⌃ ⌥ ⌘ ⇧ held at once since recording started (replace only when the new set has more modifiers). When held flags drop to empty and a set was seen, commit it: `applyToLatestConfig { $0.withTouchpadModifiers(set) }`, stop recording. Return `nil` (consume).
  - `.keyDown` plain Esc → stop, no change. Plain Delete → reset to `defaultExtendModifiers`, stop. Any other key → `recordingProblem = "Modifiers only"`, keep recording (same as an unsupported key in the keybinding recorder). Consume.
  - `.leftMouseDown` → stop recording, pass the event through (existing behavior).
  - `.flagsChanged` when not recording → pass through untouched.
- Empty set is never committed (a press/release with nothing held can't happen via flagsChanged, but guard it). Caps Lock / Fn are ignored: `carbonModifiers` only maps ⌃ ⌥ ⌘ ⇧.

### 4.7 Pane (`TouchpadPane.swift`)

- Rows: `ForEach(TouchpadGesture.all(extendModifiers: model.config.touchpadModifiers))`.
- Extend rows' `ComboField` becomes live: `isRecording: model.isRecordingSwipeModifiers`, `startRecording: model.startRecordingSwipeModifiers`, hit testing on. Both Extend rows share one value, so both show "Type shortcut…" while recording and both update on commit. Placeholder text while recording: "Hold modifiers…" (the existing "Type shortcut…" invites a key). Plain rows stay read-only as today.
- Recording problem ("Modifiers only") shows under the Extend rows the way `recordingNotes` shows under a keybinding row; Esc/Delete hint the same as the keybinding recorder's notes.
- Finger-count control: a row above the card, `Picker("Swipe with", selection:)` with `.segmented` style, options "Three fingers" / "Four fingers", bound to `config.touchpadFingers`, writes via `model.setTouchpadFingers`. Disabled under the same rule as the toggle (`isReadOnly || !swipesAreAvailable`). Stays enabled while swipes are toggled off, like the rows' editing.
- Accessibility labels use `spokenDescription(fingers: config.touchpadFingers)`.
- Bottom toggle label: "Three-finger swipes" / "Four-finger swipes".
- `SpacesSwipeNote` takes the count:
  - three: "…set “Swipe between spaces” (…), “Mission Control” and “App Exposé” to four fingers or Off… Swipes are ignored while three-finger drag is on."
  - four: same sentence with "three fingers or Off"; drop the three-finger-drag sentence.
- Edits while recording / read-only follow existing rules: read-only (config problem) blocks starting a recording, as `startRecording` does.

### 4.8 Docs

- `feature-map.md`: update the touchpad lines (finger count, configurable Extend modifiers, three-finger-drag guard only in three mode), add the two config keys under the config section.
- `DESIGN.md`: only if it lists the touchpad pane's controls; mention the finger-count picker.

## 5. Acceptance criteria

1. Pane shows a Three fingers / Four fingers choice; default three. Existing configs without the keys behave exactly as before.
2. Four selected: four-finger swipes run Move left/right, Fullscreen, Center, Extend; three-finger swipes do nothing; a fifth finger cancels until all fingers lift.
3. Three-finger-drag guard applies only in three-finger mode; four-finger swipes work with three-finger drag on.
4. Clicking either Extend field starts recording (same look as Keybindings, Esc cancels). Holding a modifier set and releasing all keys sets it; the largest set held at once wins.
5. Any non-empty set of ⌃ ⌥ ⌘ ⇧ is accepted; empty never commits; Delete resets to ⌃⌥⌘; other keys show "Modifiers only" and keep recording.
6. Both Extend rows show the new modifiers immediately; the next swipe uses them; the old set no longer extends.
7. Plain swipes stay modifier-free.
8. Hotkeys and swipes are suspended while recording.
9. `config.json` gets `touchpadFingers` (3/4) and `touchpadModifiers` (canonical text) on save. Missing → defaults. Invalid (`5`, `"3"`, `""`, `"hyper"`, `"ctrl+"`, `42`) → config problem banner with the key in the message.
10. Toggle label and row spoken descriptions name the chosen count.
11. Conflict note names the other count; three-finger-drag sentence only in three mode.

## 6. Tests and checks (`Tests/SyzrCoreTests/TouchpadTests.swift`, config tests)

- Recognizer, `fingerCount: 4`: four-finger left/right/up/down swipes fire; three fingers never fire; five fingers mid-swipe → nil until an empty frame, then a fresh four-finger swipe fires.
- Recognizer default stays three (existing tests keep passing with `SwipeRecognizer()`).
- Gesture lookup: with `extendModifiers: controlKey | shiftKey`, left + ⌃⇧ → `extendLeft`; left + ⌃⌥⌘ → nil; left + 0 → `moveLeft`.
- `spokenDescription(fingers: 4)` strings; update the two existing expectations to the new API.
- Config: missing keys → 3 and ⌃⌥⌘; `"touchpadFingers": 4` parses; invalid values above throw with the key path; `"alt+CTRL"` parses to ⌃⌥; round-trip `withTouchpadFingers(4).withTouchpadModifiers(⌃⇧).serialized()` → parse → equal, and the text contains `"touchpadModifiers": "ctrl+shift"`.
- `resettingBindings()` keeps both touchpad values.
- Manual (real trackpad): four-finger swipes with Spaces set to three fingers; three-finger drag on + four mode; record ⌃⇧ and Extend with it; Esc and Delete while recording; edit config by hand to an invalid value → banner.
- `swift build` and `swift test` clean.

## 7. Edge cases

- Changing the finger count mid-gesture: recognizers are replaced, so the in-flight gesture is dropped. Fine.
- Recording, then the window loses focus → recording stops, nothing saved (existing `windowDidResignKey`).
- Recording ⌃⌥⌘⇧ (same modifiers as the default Extend hotkeys) is fine: swipes never send keys, so nothing clashes.

## 8. Design

Needs a Design pass before development: the Touchpad bindings pane gains visible UI. Design should settle:

- Finger-count control: segmented `Picker` "Swipe with: Three fingers / Four fingers" (proposed), its placement (proposed: between header text and the card, pane's 12pt stack spacing), and disabled look.
- Extend rows' live recording state: "Hold modifiers…" placeholder, both Extend rows recording together, where the "Modifiers only" problem and Esc/Delete hints sit.
- Editable vs read-only rows: how the Extend `ComboField`s read as clickable while plain rows stay fixed.
- `SpacesSwipeNote` copy for three vs four fingers; bottom toggle label "Three-finger swipes" / "Four-finger swipes".
- Pane height: if the fixed window height overflows, the pane already scrolls (#32).

Constraints: `DESIGN.md` system colors, fonts and spacing; reuse `ComboField` and the Keybindings recorder look, no new UI pattern. Development follows the Design lane's output where it differs from §4.7.

## 9. Out of scope

Rebinding swipe actions; modifiers on plain swipes; more than one modifier set; counts other than three/four or per-gesture counts; thresholds/sensitivity; pinch, rotate, tap, diagonal; changing macOS trackpad settings.

## 10. Risks

- Four fingers + three-finger drag: as the fourth finger lands, macOS may already have started a three-finger drag. Swipe still fires, but a stray drag could move whatever is under the cursor. Check on a real trackpad; if it bites, the note should say so instead of dropping the guard. [~70% confidence it's harmless — needs a real trackpad check]
- Four-finger macOS gestures (Launchpad pinch, Spaces on four) fire alongside SYZR in four mode; the note covers Spaces/Mission Control/App Exposé only.
- `flagsChanged` is delivered to the local monitor only while the Settings window is key; recording already requires that.

## 11. Open questions

None. Decisions taken:
- Canonical config spelling is `ctrl+option+cmd` (matches `bindings`); `alt` accepted on read.
- Picker stays editable while swipes are toggled off.
- Recording placeholder "Hold modifiers…" instead of "Type shortcut…".
