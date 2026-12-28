# SYZR Feature Map

## Menu bar item
- Title shows active mode (`5%`) — `Sources/Syzr/StatusMenu.swift`
- Configured mode list with checkmark, persisted in UserDefaults `mode` — `Sources/Syzr/StatusMenu.swift`, `Sources/SyzrCore/ModeList.swift`
- Grant Accessibility… entry while untrusted — `Sources/Syzr/StatusMenu.swift`
- "Config error — using …" entry while config.json is broken, opens the file — `Sources/Syzr/StatusMenu.swift`, `Sources/Syzr/main.swift`
- Check for Updates… opens Sparkle's standard update window; disabled while a check runs and outside an app bundle — #31 — `Sources/Syzr/AppUpdater.swift`, `Sources/Syzr/StatusMenu.swift`
- Settings… (⌘,) — `Sources/Syzr/StatusMenu.swift`
- Support SYZR… opens the live Stripe pay-what-you-want page ($10 suggested, $3 minimum, USD, one-time) in the browser; optional, unlocks nothing — #19, live link #20 — `Sources/Syzr/StatusMenu.swift`
- Share SYZR copies a fixed recommendation to the clipboard, then shows "Copied to clipboard!" under the menu bar item for 2 seconds; no tracking, no network — #34 — `Sources/Syzr/StatusMenu.swift`, `Sources/Syzr/CopiedNotice.swift`
- Quit SYZR — `Sources/Syzr/StatusMenu.swift`

## Global hotkeys — #1, rebindable #3
- Registration + reload — `Sources/Syzr/HotKeys.swift`, `Sources/Syzr/main.swift`
- Defaults (⌃⌥⌘): 0 cycle mode, = grow (only binding, ⇧= dropped #23), - shrink, ← → move, ⇧← extend left #11, ⇧→ extend right #16, F fullscreen (label only, config key stays `fill`) #18 — `HotKeyAction.label` in `Sources/SyzrCore/ConfigEditing.swift`, H full height, C center column (Center width setting, default 52%, full height) #9 #26, ↑ extend up #7 — `Sources/SyzrCore/Config.swift`
- ⌃⌥⌘↓ extend down: top fixed, bottom grows one mode step of screen height, stops at the Dock — #8 — `Sources/SyzrCore/Layout.swift`, `Sources/SyzrCore/Config.swift`
- Send to next / previous display (⌃⌥⌘] / ⌃⌥⌘[), left → right with wrap, keeps relative frame — #4 — `Sources/SyzrCore/Displays.swift`, `Sources/Syzr/FocusedWindow.swift`
- Window math — `Sources/SyzrCore/Layout.swift`
- Horizontal actions slide the window back on screen when the app picks its own width (char-cell terminals, min widths); shift only, Extend Up/Down + Full Height untouched — #29 — `WindowAction.isHorizontal`, `WindowPlacement.slideInside` in `Sources/Syzr/FocusedWindow.swift`
- Held move / grow / shrink / extend hotkeys repeat every `repeatInterval` seconds (UserDefaults, default 0.2, 0.05–2.0, step 0.05); other actions fire once per press — #27 — `Sources/Syzr/HotKeys.swift`, `Sources/SyzrCore/KeyRepeat.swift`
- Focused window read/write via Accessibility — `Sources/Syzr/FocusedWindow.swift`
- Apps with `AXEnhancedUserInterface` on (seen on Ghostty) animate and drop resizes; SYZR turns it off for the move, then back on — #40 — `FocusedWindow.withoutWindowAnimation`
- Screen resolution + AX/AppKit coordinate flip — `Sources/SyzrCore/Displays.swift`

## Trackpad swipes — #32
- Three-finger swipe (four-finger support removed, #40) left / right → move left / right; up → fullscreen; down → center; left / right with exactly the Extend modifiers (default ⌃⌥⌘, recorded in the Touchpad bindings pane, #33) held → extend left / right; other modifiers do nothing — `Sources/SyzrCore/TouchpadGesture.swift`
- Recognizer: one swipe per touch, fires at 10% of the width or 15% of the height, cancels on a fourth finger — `Sources/SyzrCore/SwipeRecognizer.swift`
- Raw touches from the private MultitouchSupport framework, loaded at runtime; Magic Mouse excluded — `Sources/Syzr/MultitouchLibrary.swift`
- Restarts after wake and trackpad connect/disconnect; stops listening when off — `Sources/Syzr/TrackpadSwipeMonitor.swift`
- Runs the hotkey handlers, ignored while recording a shortcut or while macOS three-finger drag is on — `Sources/Syzr/main.swift`

## Config file — #3
- `~/Library/Application Support/SYZR/config.json`, written with defaults on first launch — `Sources/Syzr/ConfigFile.swift`
- Parse + validate modes and bindings — `Sources/SyzrCore/Config.swift`, `Sources/SyzrCore/KeyCombo.swift`
- Fresh install: every default binding active on first launch, no Settings visit needed — #22 — `Sources/Syzr/ConfigFile.swift`, `Sources/SyzrCore/Config.swift`
- `touchpadSwipes` (true/false, missing = true) turns trackpad swipes on or off — #32 — `Sources/SyzrCore/Config.swift`
- `touchpadModifiers` (e.g. `"ctrl+option+cmd"`, missing = ⌃⌥⌘, non-empty) — #33 — `Sources/SyzrCore/Config.swift`
- Retired `touchpadFingers` key: any saved value is ignored, dropped on the next save — #40 — `Config.retiredKeys` in `Sources/SyzrCore/Config.swift`
- Extend modifiers recorded from `flagsChanged`: largest set held wins on release, Esc cancels, ⌫ resets — #33 — `Sources/Syzr/SettingsWindow.swift`, `Sources/Syzr/TouchpadPane.swift`
- Duplicate combos: first in action order wins — `Sources/SyzrCore/Config.swift`
- Missing action → its default combos, in memory only; `"action": []` = unbound; default clashing with an explicit binding dropped — #13 — `Config.parseBindings` in `Sources/SyzrCore/Config.swift`
- Settings save keeps defaulted actions missing, writes cleared ones as `[]` — #13 — `Config.defaultedActions`, `Sources/SyzrCore/ConfigEditing.swift`

## Build and release — #5
- Bundle + Developer ID signing, ad-hoc fallback — `scripts/bundle.sh`
- `mise run bundle` also packages the app as `build/SYZR.dmg` with an Applications link; Developer ID signed, not notarized — #35 — `scripts/dmg.sh`, `mise.toml`
- App icon `icon/AppIcon.icns`, rebuilt from `icon/*.svg` with `mise run icons`, copied in by `scripts/bundle.sh` — #43 — `scripts/icons.sh`
- `.env` `SYZR_SUPPORT_URL` points local bundles at the Stripe sandbox; releases ignore it — #19 — `scripts/bundle.sh`
- Notarized, stapled universal release zip; refuses a placeholder or test support link; ships the live link — #20 — `scripts/release.sh`
- Notarized, stapled `SYZR-<version>.dmg` next to each release zip — #38 — `scripts/release-dmg.sh`, `scripts/notarize.sh`
- Notary setup + release steps — `docs/RELEASING.md`
- `scripts/test-update-feed.sh` checks the empty-feed and release-guard rules — #36
- `mise run release:major|minor|patch`: bump from the latest `v*` tag (1.0.0 when none), notarize, publish the GitHub release + tag — `scripts/release-bump.sh`, `mise.toml`
- Support link above the generated release notes — #19 — `scripts/release.sh`, `docs/RELEASING.md`
- Cloudflare download mirror: every GitHub release zip and DMG on the `syzr` Worker; `/latest` redirects to the newest DMG; publish stops if the newest release has none — #38 — `scripts/publish-cf.sh`, `wrangler.jsonc`
- `scripts/test-publish.sh` checks the missing-DMG guard, redirect, assets and zip-only feed — #38
- Signed Sparkle update feed `appcast.xml` next to the zips; publish stops if the newest item is unsigned; empty feed until a release includes Sparkle — #31, #36 — `scripts/generate-feed.sh`, feed URL + public key in `scripts/update-feed.sh`
- Release stops unless its build number is newer than the live feed's; passes on a 404 or empty feed — #31, #36 — `scripts/require-newer-build.sh`

## Restore original frame — #10
- ⌃⌥⌘↩ (`restore`, `enter` = `return` alias) puts the focused window back to its frame from before SYZR first touched it — `Sources/Syzr/FocusedWindow.swift`, `Sources/Syzr/main.swift`
- In-memory store, one frame per window, first save wins, taken on restore, closed windows pruned — `Sources/SyzrCore/OriginalFrames.swift`, held by `WindowMover`
- Saved display gone → frame clamped onto the window's current screen — `Displays.fit` in `Sources/SyzrCore/Displays.swift`
- Existing config.json files without `restore` get its default ⌃⌥⌘↩ in memory (missing action = default, `[]` = off, per #13/#22) — `Config.parseBindings` in `Sources/SyzrCore/Config.swift`

## Settings window — #12, sidebar #15
- Visual design (layout, glass, cards, components, colors): `DESIGN.md` — #25
- Rows in a card (General + Keybindings) highlight on pointer hover, `hoverHighlight()` — #28 — `Sources/Syzr/SettingsWindow.swift`, `Sources/Syzr/GeneralPane.swift`
- Sidebar: General, Keybindings, Touchpad bindings, About; opens on Keybindings, then keeps the last section until quit — `Sources/Syzr/SettingsWindow.swift`
- General: Open Config…, Reload Config with a "Reloaded" confirmation, config error banner — `Sources/Syzr/GeneralPane.swift`
- General: Shortcut repeat interval field + stepper, applies on next press — #27 — `Sources/Syzr/GeneralPane.swift`
- General: Launch at Login toggle, state from `SMAppService.mainApp.status`, re-read when the window becomes key, hidden outside an app bundle — #2 — `Sources/Syzr/LoginItem.swift`, `Sources/Syzr/GeneralPane.swift`
- General: Automatically check for updates toggle (on by default, stored by Sparkle), checks at launch then daily, hidden outside an app bundle — #31 — `Sources/Syzr/AppUpdater.swift`, `Sources/Syzr/GeneralPane.swift`
- General: Center width (10–100%, field + stepper, saved as `centerWidth` in config.json, used by ⌃⌥⌘C) — #26 — `Sources/Syzr/GeneralPane.swift`, `Sources/SyzrCore/Layout.swift`
- About: app icon (#43), version from the app bundle (`Development build` outside one), description, Report an Issue link (new GitHub issue prefilled with SYZR and macOS versions), support email link — #41 — `Sources/Syzr/AboutPane.swift`
- Touchpad bindings: laid out like Keybindings — the six gestures in read-only shortcut fields with info tips, modifier legend, macOS gesture conflict note, bottom bar with the on/off toggle and Open Trackpad Settings… — #32 — `Sources/Syzr/TouchpadPane.swift`
- Keybindings: every action's shortcuts — `Sources/Syzr/SettingsWindow.swift`
- Rows follow `HotKeyAction` case order, Extend actions together — #17 — `Sources/SyzrCore/Config.swift`
- Record, add, remove, reset shortcuts; SYZR hotkeys suspended while recording, switching section cancels — `Sources/Syzr/SettingsWindow.swift`
- Info icon after each action name; hover or keyboard focus explains the action, Esc closes (#14) — `Sources/Syzr/InfoTip.swift`, `Sources/SyzrCore/InfoTipState.swift`, text in `Sources/SyzrCore/Resources/ActionExplanations.json` (#21)
- Labels, duplicate notes, config serializer — `Sources/SyzrCore/ConfigEditing.swift`
- Shortcut symbols and canonical text — `Sources/SyzrCore/KeyCombo.swift`
- Modifier legend (⌃ Control, ⌥ Option, ⇧ Shift, ⌘ Command) under the shortcuts card — #24 — `Sources/Syzr/SettingsWindow.swift`
- Atomic save to `config.json`, then reload; read-only while the file is broken — `Sources/Syzr/ConfigFile.swift`, `Sources/Syzr/main.swift`

## Dev tooling — #6
- `mise tasks` lists build, test, bundle, run, clean — `mise.toml`
- First use per checkout/worktree: `mise trust`
- Worktrees under `.worktrees/` without their own `mise.toml` fall back to the main checkout's, and tasks run there: merge main first
- `mise run clean` fails on extra args instead of deleting them; chain with `mise run clean && mise run test`
- `mise run test -- --filter ConfigTests` passes args through to `scripts/test.sh`
- `scripts/test.sh`, `scripts/bundle.sh`, `scripts/dmg.sh` stay the source of truth; mise only wraps them
- `mise run run` launches the raw debug binary, so Accessibility is granted to the terminal, not SYZR.app