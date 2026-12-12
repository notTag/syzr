# PRD: Launch at login (Ticket #2)

Branch: `t2-launch-at-login` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t2`
Status after PRD: → Development (no design pass needed, see §9)
Builds on: `docs/PRD-ticket-1.md` §7 (deferred from v1), `docs/PRD-ticket-3.md` (current menu layout)

## 1. What we're building

A **"Launch at Login"** checkbox item in SYZR's status-bar menu. When it's checked, macOS starts
SYZR every time the user logs in. Clicking the item toggles it. The checkmark always shows what
the system has actually registered, not a flag SYZR stores for itself.

Implementation: `SMAppService.mainApp` (ServiceManagement, macOS 13+, which matches the package's
`.macOS(.v13)` floor). No helper app, no LaunchAgent plist, no new config key.

## 2. Who it's for

Existing SYZR users who keep it running all day. Today they have to relaunch it by hand after every
reboot or logout, and if they forget, their resize hotkeys silently do nothing until they notice.

## 3. Problem it solves

- SYZR is an `LSUIElement` menu-bar app (`.accessory` policy) with no Dock icon. Nothing reminds the
  user that it isn't running, so a forgotten relaunch shows up as "my hotkeys are broken."
- Right now the only fix is adding `SYZR.app` to System Settings › General › Login Items by hand.
  Most users won't know to do this, and there's nothing in the app that points them there.

## 4. How it works

### 4.1 Menu placement

```
5% / 10% / … (modes)
[Grant Accessibility…]
──────────
[Config error — …]
Open Config…
Reload Config
Launch at Login        ✓   ← new
──────────
Quit SYZR
```

The new item goes right after "Reload Config" in the same section, above the separator before Quit.

### 4.2 State (read on every menu open)

`StatusMenu.refresh()` already runs from `menuWillOpen`. It reads `SMAppService.mainApp.status`
each time:

| `status`            | Item state | Click action |
|---------------------|------------|--------------|
| `.enabled`          | ✓ checked  | `unregister()` |
| `.notRegistered`    | unchecked  | `register()` |
| `.requiresApproval` | unchecked  | `SMAppService.openSystemSettingsLoginItems()` |
| `.notFound`         | unchecked  | `register()` (if it fails, the error is logged per §4.4) |

Because state is read every time the menu opens, changes the user makes in System Settings › Login
Items show up the next time they open the menu. No UserDefaults flag, so nothing can drift out of
sync.

### 4.3 Toggle flow

- **Enable:** call `try SMAppService.mainApp.register()`. If it succeeds and `status` is now
  `.requiresApproval`, call `SMAppService.openSystemSettingsLoginItems()` so the user can approve.
  The item stays unchecked until they do.
- **Disable:** call `try SMAppService.mainApp.unregister()`. The running instance keeps running and
  only future logins are affected.
- After either call, `refresh()` runs so the menu reflects the new system state.

### 4.4 Errors

- If `register()` or `unregister()` throws, log it with the existing `os.Logger` pattern
  (subsystem `com.syzr.app`, new category `loginItem`, `privacy: .public` on the error text).
- No alert, no extra menu row. The checkmark comes from `status`, so it's correct even after a
  failure: if registration failed, the item shows unchecked.

### 4.5 Not running from an app bundle

When SYZR runs via `swift run` or as a bare binary, there's no bundle for the system to register.
Check `Bundle.main.bundleURL.pathExtension == "app"`. If it isn't an app bundle, **leave the item
out of the menu**. No ServiceManagement calls are made, so nothing can crash.

### 4.6 What happens at login

macOS launches `SYZR.app` normally: `applicationDidFinishLaunching` runs, the status item appears,
and hotkeys register. No window opens and SYZR shows no prompt of its own. The existing
Accessibility prompt only shows if trust is missing, same as a manual launch.

### 4.7 Defaults

Off. SYZR never calls `register()` unless the user clicks the item. There's no first-run prompt
and no auto-enable.

## 5. Acceptance criteria

1. The menu shows "Launch at Login" between "Reload Config" and the Quit section when running from
   `build/SYZR.app`.
2. Checked if and only if `SMAppService.mainApp.status == .enabled`, re-read on every menu open.
3. Turn it on, log out and back in: SYZR starts, the menu-bar item appears, hotkeys work, no window
   or prompt from SYZR.
4. Turn it off: SYZR is gone from Login Items and doesn't start at the next login. The running
   instance isn't affected.
5. Removing SYZR in System Settings › Login Items shows as unchecked the next time the menu opens.
6. `requiresApproval`: the item is unchecked, and clicking it opens Login Items settings.
7. A register/unregister failure is logged (`log stream --predicate 'subsystem == "com.syzr.app"'`)
   and the checkmark still matches the system.
8. `swift run`: the item is hidden, and the app runs without crashing.
9. A fresh install isn't a login item until the user clicks.

## 6. Implementation notes

- All changes are in the `Syzr` target, in `Sources/Syzr/StatusMenu.swift`: `import ServiceManagement`,
  one menu item added in `refresh()`, and one `@objc toggleLaunchAtLogin` action. A separate
  `LoginItem.swift` wrapper is optional and only worth it if `StatusMenu` gets hard to read. No
  protocol or abstraction layer, since there's only one implementation.
- No changes to `SyzrCore`, `ConfigFile`, the config JSON schema, or `scripts/bundle.sh`.
- Tests: none to add. All the logic is OS state behind AppKit/ServiceManagement, and `SyzrCore`
  doesn't change. Verify manually (§7).

## 7. Manual verification (on a `scripts/bundle.sh` build)

1. `scripts/bundle.sh`, then move or open `build/SYZR.app` (see risk R1 on location).
2. Open the menu: the item is unchecked. Click it, and it's checked; SYZR is listed in System
   Settings › General › Login Items.
3. Log out and log in: SYZR is running, the menu-bar title shows, and a resize hotkey works.
4. Click the item again: it's unchecked, SYZR is gone from Login Items, and it's still running.
5. Turn it back on, remove SYZR in System Settings, then reopen the menu: it's unchecked.
6. `swift run Syzr`: the item isn't in the menu.
7. Rebuild with `scripts/bundle.sh` while the item is on, then check the status (see R2).

## 8. Out of scope

- Launch-hidden or delayed-start options
- A helper/launcher app, legacy `SMLoginItemSetEnabled`, or a LaunchAgent plist
- Notarization or Developer ID signing
- Auto-enable on first launch, or an onboarding prompt
- A config.json key (this is OS state, not a user setting)

## 9. Design needed?

No. It's one standard `NSMenuItem` with `.state` on/off, using the same plain-text pattern as the
existing items ("Open Config…", "Reload Config"). There are no new visuals, windows, or copy beyond
the label. Ticket #3 added three similar items and went straight to Development.

## 10. Risks

- **R1, bundle location:** registration points at the app's path when it's registered. Registering
  from `build/SYZR.app` inside the repo works, but a `bundle.sh` run deletes and recreates that path
  (`rm -rf "$app"`), so the login item can end up pointing at a rebuilt or missing bundle.
  Acceptable for a dev build. Note what you see in step 7.
- **R2, ad-hoc signature:** each `bundle.sh` run re-signs ad hoc, which changes the code identity.
  The login item may drop to `requiresApproval` or `notFound` after a rebuild
  [~70% confidence, needs the manual check in step 7]. §4.2 already handles both states, so this
  doesn't block anything. Record the result in the PR.
- **R3, status after register:** on some macOS versions `status` can lag just after `register()`
  returns [~75% confidence]. Reading it again in `refresh()` on the next menu open fixes the display.
  No polling needed.
