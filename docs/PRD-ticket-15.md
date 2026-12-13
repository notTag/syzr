# PRD: Settings sidebar, with menu items moved into Settings (Ticket #15)

Branch: `t15-move-osx-menu` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t15`
Status after PRD: → Design (it has UI, see §10), then Development
Builds on: `docs/PRD-ticket-2.md` (Launch at Login), `docs/PRD-ticket-12.md` (Settings window)

## 1. What we're building

The Settings window gets a **sidebar with three sections**: General, Keybindings and About.

- **General** takes over Open Config…, Reload Config and Launch at Login from the menu bar menu.
- **Keybindings** is today's shortcuts list, unchanged in behavior.
- **About** shows the version and a one-sentence description of the app.

The three moved items are removed from the menu bar menu.

## 2. Who it's for

- **Everyday users**, who open the menu to switch mode and should not have to scan past setup items.
- **New users**, who look for "Launch at Login" in Settings, where most Mac apps keep it.
- **People who edit `config.json` by hand**, who need Open, Reload and the error text in one place.
- **Anyone reporting a bug**, who needs to find the version number.

## 3. Problem it solves

- The menu mixes everyday actions with items used once or rarely.
- Settings shows only shortcuts, so other settings have nowhere to go.
- The app does not show its version anywhere.

## 4. Decisions

| Question | Decision | Why |
|---|---|---|
| Sidebar order | General, Keybindings, About | Usual macOS order. |
| Which section opens? | Keybindings on the first open after launch. After that, the last section used, until SYZR quits. Not saved to disk. | Keybindings is what the window shows today. The window object already lives until quit, so this needs no storage. |
| Can the sidebar be collapsed? | No | Three fixed items. Hiding them would hide the only navigation. |
| "Config error" menu item | Stays, still opens `config.json` | It is the only sign of a broken file while Settings is closed. |
| Keybindings footer | Drops Open Config…, keeps Reset All to Defaults… | Open Config… is now in General. |
| Broken-config banner | Shown in General **and** Keybindings, with its buttons | General must show the error; Keybindings must explain why it is read-only. |
| Version text | `Version <CFBundleShortVersionString> (<CFBundleVersion>)`; outside a bundle, `Development build` | The build number tells apart local builds, which all default to 1.0. |
| About text | "SYZR moves and resizes the focused window with keyboard shortcuts, in steps you choose, from the menu bar." | Draft from the ticket. Design may polish the wording. |

## 5. Tech constraints

- Swift, macOS 13+, SwiftPM, no third-party dependencies.
- Stay with SwiftUI hosted in the existing `NSWindow` (`Sources/Syzr/SettingsWindow.swift`).
- A plain `HStack` with a sidebar-style `List` is enough. `NavigationSplitView` adds a collapse
  button, and the API to remove it (`.toolbar(removing: .sidebarToggle)`) needs macOS 14.
- `config.json` format and `SyzrCore` do not change.

## 6. How it works

### 6.1 Window and sidebar
- Selecting a section swaps the content on the right. Arrow keys work in the sidebar.
- The window keeps one size for all sections, so it does not jump when switching. The Keybindings
  content keeps at least its current 560 pt width, so the window gets wider by the sidebar's width.
- The window saves its frame under the name `SettingsWindow`. Existing users have a frame saved at
  the old, narrower size. Development must check that the new window is not clipped by it; if it
  is, change the autosave name.

### 6.2 General
- **Open Config…** calls `ConfigFile.open()`, as the menu item does.
- **Reload Config** calls `SettingsModel.reload`, which already runs the app's `reloadConfig()`.
  Modes, hotkeys, the menu and the Settings window all update.
- If the file is broken, the banner appears in General with the error text. It goes away after
  the next successful reload.
- The window already reloads the config each time it becomes key. Fixing the file in an editor and
  clicking back into Settings is enough to apply it. Keep that.
- **Launch at Login** is a toggle. `SMAppService.mainApp.status` is the only source of truth;
  nothing is stored.

| Situation | Result |
|---|---|
| Status is `.enabled` | Toggle is on |
| Any other status | Toggle is off |
| User turns it on | `register()`, then re-read the status |
| User turns it off | `unregister()`, then re-read the status |
| Status is `.requiresApproval` after a click | Toggle stays off, Login Items settings open |
| `register()` or `unregister()` throws | Logged to `com.syzr.app` / `loginItem`; toggle shows the re-read status |
| Window becomes key | Status is re-read |
| Not running from an `.app` bundle | Toggle is hidden |

Move the existing logic from `StatusMenu.toggleLaunchAtLogin()` rather than rewriting it.

### 6.3 Keybindings
- Same rows, notes, recording, reset and read-only behavior as today.
- Changing section by any route (mouse, keyboard, accessibility) calls
  `SettingsModel.stopRecording()`, which turns the hotkeys back on. The mouse-down monitor already
  covers clicks, but the section change itself must also do it.

### 6.4 About
- Shows the app name, version and description. No links, credits or update check.
- The version is read from `Bundle.main`. A missing key gives the fallback text, never a crash.

### 6.5 Menu bar menu after the change
1. Mode list
2. Grant Accessibility… (only while untrusted)
3. Separator
4. "Config error — …" (only while `config.json` is broken)
5. Settings… (⌘,)
6. Separator
7. Quit SYZR (⌘Q)

Remove what this leaves unused in `StatusMenu`: the `reloadConfig` closure, the login item logger,
`runsAsAppBundle` and the `ServiceManagement` import.

## 7. Acceptance criteria

1. Settings has a sidebar with General, Keybindings and About, in that order. The selected
   section's content is on the right.
2. The first open after launch shows Keybindings. Closing and reopening keeps the last section.
3. Everything in Keybindings works as before: record, add, remove, reset one, reset all, duplicate
   and failed-registration notes, read-only while `config.json` is broken.
4. Switching section while recording cancels the recording, and SYZR's hotkeys work again.
5. Open Config… in General opens `config.json` in the default editor.
6. Reload Config in General applies a valid file right away, including modes in the menu. With a
   broken file, the error text is visible in General.
7. Launch at Login follows the table in §6.2. A change made in System Settings shows up when the
   Settings window becomes active again.
8. About shows the bundle's version and the description. Under `swift run` it shows
   `Development build`, does not crash, and General has no Launch at Login toggle.
9. The menu contains only the items in §6.5.
10. `feature-map.md` matches the new locations.

## 8. Testing

- Existing `SyzrCoreTests` still pass (`scripts/test.sh`). No core logic changes, so no new unit
  tests are required.
- Manual, from a bundle (`scripts/bundle.sh`): criteria 1–7 and 9. For the login item, cover on,
  off, and turned off in System Settings while the Settings window is open.
- Manual, saved frame: open Settings in the old build, then in the new one; nothing is clipped.
- Manual, `swift run`: criterion 8.

## 9. Out of scope

- Editing the mode list in Settings
- New settings beyond the three moved items
- Update checks, links, credits or license text in About
- Changes to the `config.json` format or to which shortcuts exist
- Info icons (#14), Extend Right (#16), grouping the Extend shortcuts (#17), renaming Fill (#18)

#14, #16, #17 and #18 may touch the same shortcuts list. Keep the existing row views in place
where possible, to limit merge conflicts in `Sources/Syzr/SettingsWindow.swift`.

## 10. Design pass needed

Yes. Design owns:
- sidebar width, icons and selected state, and the overall window size,
- the layout of General, including where the error banner sits,
- whether a successful Reload Config shows a confirmation (today it shows nothing),
- the layout of About and the final wording of the description.

The behavior in §4 and §6 is fixed, whatever the layout.

## 11. Open questions

None.
