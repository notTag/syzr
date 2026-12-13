# SYZR Feature Map

## Menu bar item
- Title shows active mode (`5%`) — `Sources/Syzr/StatusMenu.swift`
- Configured mode list with checkmark, persisted in UserDefaults `mode` — `Sources/Syzr/StatusMenu.swift`, `Sources/SyzrCore/ModeList.swift`
- Grant Accessibility… entry while untrusted — `Sources/Syzr/StatusMenu.swift`
- Open Config…, Reload Config, "Config error — using …" entry — `Sources/Syzr/StatusMenu.swift`, `Sources/Syzr/main.swift`
- Launch at Login checkbox, state from `SMAppService.mainApp.status`, hidden outside an app bundle — #2 — `Sources/Syzr/StatusMenu.swift`
- Support SYZR… opens the Stripe pay-what-you-want page in the browser; optional, unlocks nothing — #19 — `Sources/Syzr/StatusMenu.swift`
- Quit SYZR — `Sources/Syzr/StatusMenu.swift`

## Global hotkeys — #1, rebindable #3
- Registration + reload — `Sources/Syzr/HotKeys.swift`, `Sources/Syzr/main.swift`
- Defaults (⌃⌥⌘): 0 cycle mode, = / + grow, - shrink, ← → move, ⇧← extend left #11, F fullscreen (label only, config key stays `fill`) #18 — `HotKeyAction.label` in `Sources/SyzrCore/ConfigEditing.swift`, H full height, C center column (52% width, full height) #9, ↑ extend up #7 — `Sources/SyzrCore/Config.swift`
- ⌃⌥⌘↓ extend down: top fixed, bottom grows one mode step of screen height, stops at the Dock (ticket #8)
- Send to next / previous display (⌃⌥⌘] / ⌃⌥⌘[), left → right with wrap, keeps relative frame — #4 — `Sources/SyzrCore/Displays.swift`, `Sources/Syzr/FocusedWindow.swift`
- Window math — `Sources/SyzrCore/Layout.swift`
- Focused window read/write via Accessibility — `Sources/Syzr/FocusedWindow.swift`
- Screen resolution + AX/AppKit coordinate flip — `Sources/SyzrCore/Displays.swift`

## Config file — #3
- `~/Library/Application Support/SYZR/config.json`, written with defaults on first launch — `Sources/Syzr/ConfigFile.swift`
- Parse + validate modes and bindings — `Sources/SyzrCore/Config.swift`, `Sources/SyzrCore/KeyCombo.swift`
- Duplicate combos: first in action order wins — `Sources/SyzrCore/Config.swift`

## Build and release — #5
- Bundle + Developer ID signing, ad-hoc fallback — `scripts/bundle.sh`
- `.env` `SYZR_SUPPORT_URL` points local bundles at the Stripe sandbox; releases ignore it — #19 — `scripts/bundle.sh`
- Notarized, stapled universal release zip; refuses a placeholder or test support link — `scripts/release.sh`
- Notary setup + release steps — `docs/RELEASING.md`
- Support link above the generated release notes — #19 — `scripts/release.sh`, `docs/RELEASING.md`
- Cloudflare download mirror: every GitHub release zip on the `syzr` Worker, `/latest` redirect — `scripts/publish-cf.sh`, `wrangler.jsonc`

## Restore original frame — #10
- ⌃⌥⌘↩ (`restore`, `enter` = `return` alias) puts the focused window back to its frame from before SYZR first touched it — `Sources/Syzr/FocusedWindow.swift`, `Sources/Syzr/main.swift`
- In-memory store, one frame per window, first save wins, taken on restore, closed windows pruned — `Sources/SyzrCore/OriginalFrames.swift`, held by `WindowMover`
- Saved display gone → frame clamped onto the window's current screen — `Displays.fit` in `Sources/SyzrCore/Displays.swift`
- Existing config.json files get no restore hotkey until `"restore": ["ctrl+option+cmd+return"]` is added (missing action = unbound, per #3)

## Settings window — #12
- Settings… (⌘,) opens one window listing every action's shortcuts — `Sources/Syzr/SettingsWindow.swift`, `Sources/Syzr/StatusMenu.swift`
- Rows follow `HotKeyAction` case order, Extend actions together — #17 — `Sources/SyzrCore/Config.swift`
- Record, add, remove, reset shortcuts; SYZR hotkeys suspended while recording — `Sources/Syzr/SettingsWindow.swift`
- Labels, duplicate notes, config serializer — `Sources/SyzrCore/ConfigEditing.swift`
- Shortcut symbols and canonical text — `Sources/SyzrCore/KeyCombo.swift`
- Atomic save to `config.json`, then reload; read-only while the file is broken — `Sources/Syzr/ConfigFile.swift`, `Sources/Syzr/main.swift`

## Dev tooling — #6
- `mise tasks` lists build, test, bundle, run, clean — `mise.toml`
- First use per checkout/worktree: `mise trust`
- Worktrees under `.worktrees/` without their own `mise.toml` fall back to the main checkout's, and tasks run there: merge main first
- `mise run clean` fails on extra args instead of deleting them; chain with `mise run clean && mise run test`
- `mise run test -- --filter ConfigTests` passes args through to `scripts/test.sh`
- `scripts/test.sh`, `scripts/bundle.sh` stay the source of truth; mise only wraps them
- `mise run run` launches the raw debug binary, so Accessibility is granted to the terminal, not SYZR.app