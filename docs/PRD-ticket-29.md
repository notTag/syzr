# PRD: Extend Right pushes window past the right screen edge (Ticket #29)

Branch: `t29-bug-resizing-the` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t29`
Status after PRD: → Development (no UI/UX component, no Design pass)

## 1. What we're building

A bug fix. Extend Right (⌃⌥⌘⇧→, `WindowAction.extendRight`) can leave the window's right edge
past the right edge of the display. After the fix, no horizontal SYZR action leaves a window
hanging off the left or right side of its display, even when the app refuses the exact width it
was asked for.

## 2. Who it's for

Anyone using SYZR's keyboard resizing, especially with apps that pick their own width: terminals
(Ghostty, Terminal, iTerm) that size to whole character cells, and apps with a minimum width.
These are the windows people resize most with the keyboard.

## 3. Problem

The layout math is not the bug. `Layout.extendRight` (`Sources/SyzrCore/Layout.swift:82`) clamps
the new right edge to `screen.maxX`, so the target frame is always on screen.

The bug is in the step after the move. `WindowMover.perform` (`Sources/Syzr/FocusedWindow.swift:77`)
sends the target frame through Accessibility, then reads back what the app actually did for only
three actions:

| Action      | Check after the move                   | Result if the app widens the window  |
|-------------|----------------------------------------|--------------------------------------|
| Center      | `recenterIfWidthRefused`               | re-centered, stays on screen         |
| Extend Up   | `restoreBottomIfHeightRefused`         | bottom re-anchored                   |
| Extend Left | `restoreRightEdgeIfWidthRefused`       | right edge re-anchored               |
| Extend Right| none                                   | left edge fixed, extra width spills past `screen.maxX` |
| Grow / Move Right / Fill | none                      | same spill when the target touches the right edge |

A terminal snapping up to the next whole column, or an app with a minimum width, comes out a few
to tens of points wider than the target. The left edge stays put, so the right edge ends up off
screen.

Also, Extend Left's own fix-up can push the *left* edge past `screen.minX` when the app overshoots
(re-anchored right edge minus a wider width). The same guard covers that.

[~80% confidence: not yet reproduced live. A developer should confirm with a Ghostty or Terminal
window extended right until it reaches the edge, before and after the fix.]

## 4. How it should work

### Behavior
- After any horizontal action, if the window's actual frame extends past the left or right edge of
  its display's visible frame, slide it back inside. Shift only; never resize.
- A window that hits the right edge ends flush with `visibleFrame.maxX`; at the left edge, flush
  with `visibleFrame.minX`.
- Windows that accept the exact target width: no change in results (the slide is a no-op when
  the window is already on screen).
- Multi-monitor: uses the visible frame of the window's own display (`placement.visibleFrame`,
  the same `screen` `perform` already computes).

### Implementation (shortest path, reuse only)
- Reuse `WindowPlacement.slideInside(_:)` (`FocusedWindow.swift:212`). It reads the actual AX
  frame, runs `Displays.fit`, and sets the origin only if it changed. Send to Display already uses
  it for the same "app picked its own size" problem.
- Call it once at the end of `WindowMover.perform`, after the per-action fix-ups, for horizontal
  actions only. Skip `extendUp`, `extendDown` and `fullHeight`: their `Layout` paths don't fit the
  window horizontally first, so a slide there would newly pull a window the user deliberately
  parked partly off screen. That keeps those three actions exactly as they are today.
- `Displays.fit` also fits vertically. For the horizontal actions that's a no-op unless the window
  was already off screen vertically, which is acceptable.
- Order matters: the guard runs after `restoreRightEdgeIfWidthRefused` / `recenterIfWidthRefused`
  so it corrects their result, not the other way around.
- No new pure layout logic is expected, so no new `SyzrCoreTests` are needed. `Displays.fit` is
  existing tested code. If the developer adds any pure helper (e.g. a list of horizontal actions
  in `SyzrCore`), add a unit test for it.

### Acceptance criteria
1. Extend Right never leaves any part of the window past the right edge of the display's visible
   frame, even when the app picks a different width (character-cell grid, minimum width).
2. When Extend Right reaches the screen edge and the app overshoots, the right edge ends flush with
   the display's right edge (shifted left, not shrunk).
3. Grow, Move Right and Extend Left keep their current results for windows that accept the exact
   width. Extend Left still never overshoots the left edge.
4. Extend Up, Extend Down and Full Height behave exactly as before.
5. Works on every display of a multi-monitor setup.
6. `swift build` and `swift test` pass.

### Manual verification
- Ghostty or Terminal: Extend Right repeatedly until it reaches the edge → right edge flush, nothing
  off screen.
- Same window on a second display.
- Finder or Safari (accepts exact widths): Extend Right, Grow, Move Right, Extend Left → same frames
  as on `main`.

## 5. Out of scope
- Vertical overshoot (Extend Up/Down past the menu bar or Dock): separate ticket if seen.
- Step sizes, `Layout.minWidth`, justified-edge tolerance.
- Moving windows across displays (Send to Display already slides back on screen).

## 6. Assumptions (full auto)
- "Resizing the window to the right" = Extend Right. Grow, Move Right and Fill share the cause and
  get the same single guard.
- A shift is better than a shrink when the app refuses the width: the app chose that width, so
  fighting it would loop.

## 7. Open questions
None blocking.
