# SYZR Feature Map

## Menu bar item
- Title shows active mode (`5%`) — `Sources/Syzr/StatusMenu.swift`
- Mode list 1/2/5/10/25 with checkmark, persisted in UserDefaults `mode` — `Sources/Syzr/StatusMenu.swift`, `Sources/SyzrCore/Mode.swift`
- Grant Accessibility… entry while untrusted — `Sources/Syzr/StatusMenu.swift`
- Quit SYZR — `Sources/Syzr/StatusMenu.swift`

## Global hotkeys (⌃⌥⌘) — #1
- Registration — `Sources/Syzr/HotKeys.swift`, `Sources/Syzr/main.swift`
- 0 cycle mode — `Sources/SyzrCore/Mode.swift`
- = / + grow, - shrink, ← → move, F fill, H full height — `Sources/SyzrCore/Layout.swift`
- Focused window read/write via Accessibility — `Sources/Syzr/FocusedWindow.swift`
- Screen resolution + AX/AppKit coordinate flip — `Sources/SyzrCore/Displays.swift`
