# PRD: Normalize SYZR icons (Ticket #43)

Branch: `t43-normalize-syzr-icons` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t43`
Next lane: Design (the ticket has visible UI changes)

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

## 7. Decisions

- Artwork (user, 2026-12-27): the app icon follows the image attached to #43, not #37's new design or #39's gradient "S".
- Overlap: #37 and #39 also plan `AppIcon.icns` and `CFBundleIconFile` in `bundle.sh`. Whether they get closed is being
  asked separately and doesn't block this ticket. Before starting, check `main`: if either has merged, reuse its
  `bundle.sh` wiring and replace the artwork.

## 8. Design (2026-12-27)

Final vectors: `icon/` in this repo (app icon), `public/favicon.svg` and `brand/` in `syzr-website` (web icons). Use these files, not SVG copied out of Stitch. Screens are attached to the
ticket as Design 1 to 3, from Stitch project `6363095307655171820`:

| Attachment | Shows | Stitch screen |
|---|---|---|
| Design 1 | Icon spec sheet: master, sizes, web icons | `5e2bdc08a3354dffa767ffdbc2efe331` |
| Design 2 | About pane, light and dark | `c5a9845efc574f7ca9a178389b64d5fc` |
| Design 3 | Finder, DMG, System Settings, browser tabs, install visual | `447e6d6e50dc4182b40b0de701d422b2` |

| Vector | Produces |
|---|---|
| `app-icon-master.svg` | every `.icns` rep of 64 px and up |
| `app-icon-32.svg` | the 32 px reps: `icon_32x32`, `icon_16x16@2x` |
| `app-icon-16.svg` | the 16 px rep: `icon_16x16` |
| `favicon.svg` | website `favicon.svg`, as is |
| `favicon-32.svg` | website `favicon.png`, 32 × 32 |
| `apple-touch-icon.svg` | website `apple-touch-icon.png`, 180 × 180 |

- **Tile**: 824 × 824 at (100, 100) on a transparent 1024 canvas, radius 185, `#1d1d1f`. Mark is 70% of the tile's
  height, centered.
- **Rim**: 8 px inside the tile edge, white at 14%. `#1d1d1f` is almost the same as dark-mode window backgrounds, so
  without it the tile disappears in the dark About pane. The 16 and 32 px drawings have no rim: it would only blur them.
- **Small sizes**: scaling the master to 16 px smears the dots and brackets, so 16 and 32 px are redrawn on whole pixels.
- **`favicon.svg`**: holds both drawings and switches to the 16 px one at 32 px wide and below, with a media query.
  Checked in Chrome only; check Safari and Firefox during development.
- **`apple-touch-icon`**: square corners and no transparency, because iOS rounds the corners itself.
- **About pane**: 64 × 64 frame. The visible tile is about 52 px because the app icon includes its transparent margin.
  No background, corner radius or shadow in SwiftUI; keep `.accessibilityHidden(true)`. Text and spacing don't change.
- **Install visual**: `/favicon.svg` fills the old wrapper's size (`size-16`, and `size-5` in the Accessibility row),
  with no background or padding.

Open questions: none.
