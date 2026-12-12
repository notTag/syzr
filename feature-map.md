# SYZR Feature Map

## Menu bar item
- Title shows active mode (`5%`) — `Sources/Syzr/StatusMenu.swift`
- Configured mode list with checkmark, persisted in UserDefaults `mode` — `Sources/Syzr/StatusMenu.swift`, `Sources/SyzrCore/ModeList.swift`
- Grant Accessibility… entry while untrusted — `Sources/Syzr/StatusMenu.swift`
- Open Config…, Reload Config, "Config error — using …" entry — `Sources/Syzr/StatusMenu.swift`, `Sources/Syzr/main.swift`
- Quit SYZR — `Sources/Syzr/StatusMenu.swift`

## Global hotkeys — #1, rebindable #3
- Registration + reload — `Sources/Syzr/HotKeys.swift`, `Sources/Syzr/main.swift`
- Defaults (⌃⌥⌘): 0 cycle mode, = / + grow, - shrink, ← → move, F fill, H full height — `Sources/SyzrCore/Config.swift`
- Window math — `Sources/SyzrCore/Layout.swift`
- Focused window read/write via Accessibility — `Sources/Syzr/FocusedWindow.swift`
- Screen resolution + AX/AppKit coordinate flip — `Sources/SyzrCore/Displays.swift`

## Config file — #3
- `~/Library/Application Support/SYZR/config.json`, written with defaults on first launch — `Sources/Syzr/ConfigFile.swift`
- Parse + validate modes and bindings — `Sources/SyzrCore/Config.swift`, `Sources/SyzrCore/KeyCombo.swift`
- Duplicate combos: first in action order wins — `Sources/SyzrCore/Config.swift`

## Build and release — #5
- Bundle + Developer ID signing, ad-hoc fallback — `scripts/bundle.sh`
- Notarized, stapled universal release zip — `scripts/release.sh`
- Notary setup + release steps — `docs/RELEASING.md`
