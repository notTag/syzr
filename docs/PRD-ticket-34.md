# PRD: "Share SYZR" menu item (Ticket #34)

Branch: `t34-add-a-referral` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t34`
Status after PRD: → Design (the "Copied to clipboard!" notice is new UI), then Development

## 1. What we're building

A "Share SYZR" item in the menu bar menu. Clicking it copies a ready-to-paste recommendation to the
clipboard, then briefly shows "Copied to clipboard!".

It is one fixed message for everyone. "Referral" here means word of mouth: no codes, tracking,
rewards or network calls.

## 2. Who it's for

- SYZR users who want to recommend it to a friend or coworker
- Indirectly, the person who receives the message and needs to find SYZR

## 3. Problem it solves

SYZR has no way to pass it on: a user has to remember the site address and write their own pitch.
This makes it one click and a paste, in whatever app they already talk to people in.

## 4. How it should work

### Menu item

- Title: `Share SYZR`. No ellipsis (it acts right away), no keyboard shortcut.
- Position: directly below "Support SYZR…", above "Quit SYZR", no new separator.
- Tooltip: `Copy a note about SYZR to share with a friend`
- Always enabled, including without Accessibility permission or with a broken config.

### Copy

- Replaces the contents of `NSPasteboard.general` with this plain string, exactly, straight
  apostrophe, no trailing newline:

  `I have been using syzr for my mac window management and it's awesome. Try it out: syzr.site`

### Confirmation

- Text: `Copied to clipboard!`
- Appears after the menu closes, stays about 2 seconds (same as the "Reloaded" confirmation in
  Settings), then goes away on its own.
- Shown only if the copy succeeded. On failure, log it and never claim success.
- Clicking Share SYZR again while it is showing restarts the 2 seconds; notices never stack.
- Never takes focus or activates SYZR: the user's app stays frontmost with its cursor in place, so
  ⌘V works immediately and SYZR's hotkeys still act on the user's window.
- Doesn't block clicks on what is underneath.
- Appears on the display whose menu bar was used.
- VoiceOver announces the text.

### Implementation sketch (Development)

- `Sources/Syzr/StatusMenu.swift`: in `refresh()`, one `menuItem("Share SYZR", #selector(...))` call
  after Support SYZR…, plus an `@objc` action and a constant for the message.
- Copy: `clearContents()`, then `setString(_:forType: .string)`, which returns whether it worked.
- Notice, if Design keeps the floating form: a borderless `NSPanel` with `.nonactivatingPanel`,
  `ignoresMouseEvents = true`, shown with `orderFrontRegardless()`, positioned from the status item
  button's window. One small new file; nothing in the repo does this today.
- VoiceOver: post an `.announcementRequested` accessibility notification.
- Update the "Menu bar item" section of `feature-map.md`.

### Verification

- `scripts/test.sh` passes. No new unit test: this is AppKit wiring with no logic to isolate.
- Run the app, click Share SYZR, compare `pbpaste` with the message above.
- Paste into another app straight after clicking, without clicking back into it.
- Check the notice in light and dark mode, and with a full-screen app. Attach a screenshot to the PR.

## 5. Acceptance criteria

- [ ] "Share SYZR" sits between "Support SYZR…" and "Quit SYZR", with the tooltip above
- [ ] Clicking it replaces the clipboard with the exact message, as plain text
- [ ] "Copied to clipboard!" is visible after the menu closes and disappears after about 2 seconds
- [ ] The notice doesn't take focus, block clicks, or stack on repeated clicks
- [ ] The notice only shows when the copy succeeded, and VoiceOver announces it
- [ ] No network call, URL opening, per-user code or tracking
- [ ] `feature-map.md` lists the item; `DESIGN.md` describes the notice
- [ ] `scripts/test.sh` passes

## 6. Design needed

Yes, small, and only for the confirmation notice. The menu item is a plain system `NSMenuItem`.

- Form. Recommended: a small floating notice just below the SYZR menu bar item. Swapping the menu bar
  title to "Copied to clipboard!" is less code, but the longer title pushes neighbouring icons around
  and macOS can hide an item that no longer fits, for example beside the notch.
- Look: fill, corner radius, padding, optional green checkmark like "Reloaded". Use the system colors
  and existing radii in `DESIGN.md`; must work in light and dark mode.
- Placement when the menu bar is hidden (full-screen apps, auto-hide).
- Appear and disappear: none or a quick fade; respect Reduce Motion.

`DESIGN.md` covers only the Settings window today, so add a short section for this notice.

## 7. Release dependency

`syzr.site` must be live before a release includes this item. Checked 2026-12-27: the domain has no
DNS address record, so the shared link opens nothing; only `download.syzr.site` works. The site is
built in the separate `syzr-website` project, whose tickets are in its deploy lane. This doesn't
block design, development or merge. Check that `https://syzr.site` loads before running
`mise run release:*`.

## 8. Out of scope

- Referral tracking, rewards, per-user codes
- macOS share sheet (`NSSharingServicePicker`)
- Opening any URL
- Deploying `syzr.site`; changes to the download site or Worker
- Reusing the notice elsewhere, editable message text, translations

## 9. Assumptions (full auto)

- About 2 seconds on screen, matching the existing "Reloaded" confirmation
- The previous clipboard contents are not restored

## 10. Open questions

None.
