# PRD: Remove four-finger swipes (Ticket #40)

Branch: `t40-say-four-finger`

> **Changed 2026-12-27 (user decision, after a check on a real trackpad): four-finger support is removed.**
> The ticket started as a copy change to the Touchpad note. That copy is gone along with the feature.

## 1. What we're building

SYZR swipes always use three fingers. The finger count picker, the setting and the four-finger note are removed.

## 2. Problem

With macOS gestures on "Three Fingers" and SYZR on four, a four-finger swipe changes the Space. The window only
moves when the swipe is slow and the Space animation is still running.

macOS causes this. On "Three Fingers" it also turns on its four-finger swipes: both
`TrackpadThreeFingerHorizSwipeGesture` and `TrackpadFourFingerHorizSwipeGesture` are `2`, and the vertical keys match.
On "Four Fingers" the three-finger keys are `0`, so three-finger swipes in SYZR have a macOS setting that leaves them free.

## 3. How it should work

- Settings > Touchpad bindings has no "Swipe with" picker; the bottom toggle reads "Three-finger swipes"
- The note always shows the three-finger text, unchanged
- A fourth finger cancels the swipe until all fingers lift

### Saved settings

- `touchpadFingers` in an existing `config.json` is accepted and ignored, whatever its value
- Someone who had picked four fingers gets three-finger swipes, on or off as before, with the same Extend modifiers
- The key is dropped the next time Settings saves
- Without this, the config parser would reject the file as having an unknown key, and SYZR would fall back to defaults

### Swipe up and down on Ghostty

- Found in the re-test: Fullscreen and Center did not resize Ghostty windows
- Cause: Ghostty had the `AXEnhancedUserInterface` accessibility flag on, so macOS animated the change. The move that
  follows the resize cancelled it, and SYZR read the old width and re-centered for it
- SYZR turns the flag off while it moves or resizes a window, then restores it
- Keyboard shortcuts use the same code, so they get the same fix

## 4. Acceptance criteria

- No four-finger option in Settings, and four-finger swipes do nothing in SYZR
- A config with `"touchpadFingers": 3` or `4` loads with no error banner
- Three-finger swipes still work in all four directions, plus Extend left and right
- Swipe up and down resize a Ghostty window on the first swipe
- Checked on a real trackpad

## 5. Out of scope

- Blocking the macOS gestures (event tap on private gesture events)
- Reading the macOS gesture settings and warning automatically

## 6. Related

- #32 touchpad swipes
- #33 touchpad bindings customization, which added the finger count
