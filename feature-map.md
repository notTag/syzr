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
- Send to next / previous display (⌃⌥⌘] / ⌃⌥⌘[), left → right with wrap, keeps relative frame — #4 — `Sources/SyzrCore/Displays.swift`, `Sources/Syzr/FocusedWindow.swift`
- Window math — `Sources/SyzrCore/Layout.swift`
- Focused window read/write via Accessibility — `Sources/Syzr/FocusedWindow.swift`
- Screen resolution + AX/AppKit coordinate flip — `Sources/SyzrCore/Displays.swift`

## Config file — #3
- `~/Library/Application Support/SYZR/config.json`, written with defaults on first launch — `Sources/Syzr/ConfigFile.swift`
- Parse + validate modes and bindings — `Sources/SyzrCore/Config.swift`, `Sources/SyzrCore/KeyCombo.swift`
- Duplicate combos: first in action order wins — `Sources/SyzrCore/Config.swift`
