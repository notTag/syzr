# PRD: Say four-finger swipes only work with the macOS four-finger swipes off (Ticket #40)

Branch: `t40-say-four-finger` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t40`
Status after PRD: → Development

PRD needed: yes, but a short one. The change is copy-only; this pins down the exact strings.
Design needed: no. It changes the text of an existing caption (`SpacesSwipeNote`). Layout, font, icon and placement stay the same.

## 1. What we're building

A fix to the info note under Settings > Touchpad. When four fingers is picked, the note
must say that SYZR's four-finger swipes only work when the macOS four-finger gestures are **Off**.
It must not suggest moving the macOS gestures to three fingers as a fix.

## 2. Who it's for

People who turn on touchpad swipes in SYZR, pick four fingers, and follow the note to set up macOS.

## 3. Problem

Today, with four fingers picked, the note says to set the macOS gestures "to three fingers or Off".
Setting them to three fingers does not make SYZR's four-finger swipes work. People follow the advice,
swipes still fail, and they decide the feature is broken.

## 4. How it should work

`SpacesSwipeNote.advice` (`Sources/Syzr/TouchpadPane.swift`) returns different text per finger count.

Three fingers picked (same as today):

> macOS may also use three-finger swipes. To stop both from happening, set “Swipe between spaces”
> (“Swipe between full-screen applications” on older versions), “Mission Control” and “App Exposé”
> to four fingers or Off in System Settings > Trackpad > More Gestures. Swipes are ignored while
> three-finger drag is on.

Four fingers picked (new):

> Four-finger swipes only work when the macOS four-finger swipes are Off. In System Settings >
> Trackpad > More Gestures, set “Swipe between spaces” (“Swipe between full-screen applications”
> on older versions), “Mission Control” and “App Exposé” to Off.

## 5. Implementation notes

- Only `SpacesSwipeNote.advice` changes. Its single caller is `TouchpadPane.swift:64`. No tests reference the copy
- Split on `fingerCount`: the 3-finger branch keeps the current string plus the three-finger-drag sentence; the 4-finger branch uses the new string
- With the 3-finger string written out, `otherFingerWord` and the `fingerWord(fingerCount)` interpolation are no longer needed; drop them
- No changes to logic, settings keys, swipe detection or layout

## 6. Acceptance criteria

- Four fingers picked: the note says four-finger swipes only work with the macOS swipes Off, and names “Swipe between spaces” (with the older name), “Mission Control” and “App Exposé”
- Four fingers picked: the note does not mention "three fingers"
- Three fingers picked: the note still offers four fingers or Off, plus the three-finger-drag sentence
- Checked on a real trackpad with both finger counts

## 7. Test plan

- `swift build`, run SYZR, open Settings > Touchpad
- Pick 3 fingers: note matches the three-finger text above
- Pick 4 fingers: note matches the four-finger text above; no "three fingers"
- Real trackpad, four fingers in SYZR:
	- macOS gestures set to Off → SYZR four-finger swipes fire
	- macOS gestures set to three fingers → confirm SYZR four-finger swipes are unreliable (this is the claim the new copy makes; if they actually work, flag it on the PR instead of shipping the copy)
- Long text still wraps in the card at the pane's minimum width

## 8. Out of scope

- Reading the macOS gesture settings and warning automatically
- Any change to swipe handling (#32)

## 9. Related

- #32 four-finger touchpad swipes
- #33 touchpad bindings customization (`docs/PRD-ticket-33.md`, introduced the 3/4-finger copy)

## 10. Open questions

None.
