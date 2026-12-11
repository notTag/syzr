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

## Restore original frame — #10
- ⌃⌥⌘↩ (`restore`, `enter` = `return` alias) puts the focused window back to its frame from before SYZR first touched it — `Sources/Syzr/FocusedWindow.swift`, `Sources/Syzr/main.swift`
- In-memory store, one frame per window, first save wins, taken on restore, closed windows pruned — `Sources/SyzrCore/OriginalFrames.swift`, held by `WindowMover`
- Saved display gone → frame clamped onto the window's current screen — `Layout.clamp` in `Sources/SyzrCore/Layout.swift`
- Existing config.json files get no restore hotkey until `"restore": ["ctrl+option+cmd+return"]` is added (missing action = unbound, per #3)
