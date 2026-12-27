# PRD: Normalize SYZR icons (Ticket #43)

Branch: `t43-normalize-syzr-icons` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t43`
Next lane: Design (the ticket has visible UI changes), once the open question in section 7 is answered

PRD needed: yes, short. Two repos change (`syzr` app + `syzr-website`).
Design needed: yes, small. The mark is final; Design settles the tile padding and the 16/32 px versions.

## 1. What we're building

One SYZR icon everywhere: the mark in the website header (`syzr-website/src/assets/logos/syzr-logo-01-solid.svg`),
a white window with three dots and corner brackets, on the dark `#1d1d1f` rounded tile the header puts behind it.
That is the icon in the ticket's attached screenshot.

**Who it's for:** people who find SYZR on the website, then install it and look for it in Finder, the DMG window
or System Settings → Accessibility.

**Problem it solves:** the site header, browser tab, app bundle and About pane each show something different, and the
app itself has a blank icon. People can't tell that the app they downloaded is the product they saw, and a blank icon
looks broken when macOS asks them to grant Accessibility access.

## 2. Where it shows up today (verified)

| Surface | Today | Source |
|---|---|---|
| Website header | target mark on `#1d1d1f` tile | `syzr-website/src/pages/HomePage.vue:16` |
| Website favicon (+ footer, privacy, report, install visual reuse it) | old blue/purple gradient "S" mark | `syzr-website/public/favicon.svg`, `favicon.png` (32×32), `apple-touch-icon.png` (180×180) |
| App icon (Finder, DMG, Get Info, System Settings) | none: generic app icon | `scripts/bundle.sh` writes no `CFBundleIconFile`, repo has no `.icns` |
| Finder small icon (list/sidebar) | same generic icon | comes from the same `.icns` (16/32 px reps) |
| About pane (Settings → About) | SF Symbols `macwindow` + arrows on a blue tile | `Sources/Syzr/AboutPane.swift:6-15` |

## 3. Requirements

1. **App icon**: add `AppIcon.icns` built from the target mark, with all reps 16, 32, 128, 256, 512 at @1x and @2x
   (16 through 1024 px). Tile = macOS rounded-square, `#1d1d1f` fill, mark centered with the header's padding ratio
   (mark is 28 of 40 px tall, about 70%). The mark's viewBox is 246×218, so pad it to a square; don't stretch it.
   Follow the macOS icon grid: about 824 px of tile on a transparent 1024 px canvas.
   `bundle.sh` copies it to `Contents/Resources/` and adds `CFBundleIconFile` = `AppIcon` to Info.plist.
2. **Finder small icon**: satisfied by the 16/32 px reps of (1). Check they stay legible at 16 px;
   if the three dots or brackets smear, hand-tune the 16/32 px reps (thicker strokes) rather than shipping a blur.
3. **About pane**: replace the SF Symbols composition with the app icon (`NSApp.applicationIconImage`
   or the bundled image), shown at 64×64 like today. No blue tile. Unbundled debug builds (`mise run run`) have no
   bundle icon and will show the generic one; that is acceptable. Update `DESIGN.md` sections 6 and 7, which describe
   the blue glyph tile.
4. **Website favicon** (`syzr-website` repo): regenerate `favicon.svg` (mark on `#1d1d1f` tile so it reads on light
   and dark tabs), `favicon.png` 32×32, and `apple-touch-icon.png` 180×180 from the same source.
   Footer, privacy and report images pick it up automatically since they reference `/favicon.svg`.
   `src/components/InstallVisual.vue:17-19,52-54` already wraps `/favicon.svg` in its own `#1d1d1f` tile: drop that
   wrapper's tile and padding so the icon isn't a tile inside a tile. Update the favicon table in the website's
   `DESIGN.md:267-269`, which names `brand/syzr-logo.svg` as the source.
5. **Single source**: keep the source SVG in one place per repo and generate the PNG/ICNS sizes with a script
   (`sips`/`iconutil`, both built into macOS; `sips` renders this SVG to PNG with alpha, checked), so a future logo
   change is one regenerate. Commit the generated files; `bundle.sh` only copies the `.icns`.

## 4. Acceptance checks

- `mise run bundle`, open `build/SYZR.app` in Finder: icon view, list view (16 px) and Get Info show the new icon, sharp.
- `iconutil -c iconset AppIcon.icns` lists all 10 reps.
- Settings → About shows the new icon in light and dark mode.
- Website: browser tab favicon in light and dark, at 1× and 2×; iOS "Add to Home Screen" uses the 180 px icon.
- DMG window (`scripts/dmg.sh`) shows the app with the new icon.
- `codesign --verify --deep --strict` still passes (`bundle.sh` runs it).
- Website install visual shows a single tile at both sizes.
- No Dock check: SYZR is a menu bar app (`LSUIElement`), so it has no Dock icon.

## 5. Out of scope

- Menu bar item: it shows the step percentage as text, not an icon. Unchanged.
- `og.png` social card and `brand/syzr-logo*.{svg,png}` still use the gradient mark. Follow-up ticket if wanted.
- Re-designing the mark itself.

## 6. Delivery

Two PRs: one in `syzr` (icns, bundle.sh, AboutPane), one in `syzr-website` (favicon set).
Neither blocks the other.

## 7. Open question

1. Tickets #37 and #39 also add `AppIcon.icns` and `CFBundleIconFile` in `bundle.sh`, from different artwork: #37 wants
   an original icon starting from the blue About tile, #39 uses the gradient "S" (`brand/syzr-logo.svg`), which it
   mistakes for the header mark. Should #43 own the app icon, with #37 and #39 closed as duplicates?
   Recommended: yes. #43 has the attached image and covers everything both need.
