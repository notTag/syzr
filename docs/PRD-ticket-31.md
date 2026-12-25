# PRD: Check for Updates (Ticket #31)

Branch: `t31-add-a-check` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t31`
Status after PRD: → Design (menu item and one settings row), then Development

PRD needed: yes. The change adds the first dependency and touches the app, signing, release and hosting.
Design needed: yes, small (section 6).

## 1. What we're building

In-app updates through Sparkle 2, copying the pattern in `~/Code/Projects/Space-tag-app`:

- "Check for Updates…" in the menu bar menu, directly above "Settings…"
- "Automatically check for updates" toggle in Settings > General, on by default
- A silent check at launch while that toggle is on
- A signed update feed (`appcast.xml`) on the existing Cloudflare Worker, built by the publish script

## 2. Who it's for

- People running SYZR, who should get fixes without watching GitHub
- The maintainer, who needs a release flow that can't ship an update installed apps will reject

## 3. Problem it solves

SYZR never tells anyone a new version exists. Users have to visit GitHub Releases or the download
site, compare versions, and replace the app by hand. Most will stay on the version they first installed.

## 4. How it should work

### Menu item

| Situation | Result |
|---|---|
| Click, newer version exists | Sparkle's standard window offers it; Install replaces and relaunches SYZR |
| Click, already current | Sparkle's "up to date" message |
| Click, offline or feed broken | Sparkle's standard error; SYZR keeps running |
| `canCheckForUpdates` is false | Item is visible but disabled |

### Automatic checks

- On launch, if the toggle is on, check in the background. Show nothing when there is no update or the check fails.
- If an update is found at launch, Sparkle's window comes to the front. This is Sparkle's own behavior
  for menu bar apps just after launch; "silent" means silent when there is nothing to offer.
- Sparkle then repeats the check on its default 24-hour schedule. Updates found by those later checks may open behind other windows.
- No first-run permission prompt, because `SUEnableAutomaticChecks` is set in Info.plist.
- Turning the toggle off stops automatic checks and survives relaunch. The menu item still works.

### Settings row

- Uses the existing `SettingRow`. Title: "Automatically check for updates".
- Reads and writes Sparkle's `automaticallyChecksForUpdates`, which Sparkle already persists. No second
  UserDefaults key and nothing in `config.json`.
- Hidden outside an app bundle (`mise run run`), like the Launch at Login row.

### Existing users

v1.1.0 has no Sparkle, so it can't update itself. Those users download the first Sparkle release by hand;
its release notes should say so. Updates work from that release onward.

## 5. Implementation notes (Development)

### App

- `Package.swift`: Sparkle `from: "2.11.0"` on the `Syzr` target only, plus the rpath `@executable_path/../Frameworks`.
  `SyzrCore` stays dependency-free. Commit `Package.resolved`.
- `Sources/Syzr/AppUpdater.swift`: same shape as Space-tag's. One difference: log a failed `start()`
  with the existing `Logger` pattern instead of dropping the error.
- `main.swift` creates it once, injects it into `StatusMenu` and the settings model, and calls
  `startAndCheckSilently()` at the end of `applicationDidFinishLaunching`.
- `StatusMenu`: AppKit auto-enables items that have a target and action, so setting `isEnabled` alone
  won't stick. Use `validateMenuItem(_:)` and leave the other items enabled.

### `scripts/bundle.sh`

- Add `SUFeedURL`, `SUPublicEDKey` and `SUEnableAutomaticChecks` to the generated Info.plist.
- Copy `Sparkle.framework` with `ditto` (it contains symlinks) and remove both `XPCServices` paths.
- Sign `Autoupdate`, `Updater.app`, the framework, then the app. Both the Developer ID and ad-hoc paths need this.
- Verify with `codesign --verify --deep --strict`. Confirm the framework has both architectures with `lipo -archs`.
- For testing, accept `SYZR_BUILD_NUMBER` and `SYZR_FEED_URL` overrides. `release.sh` must ignore both.

### Signing key

- Use a separate SYZR key: pass `--account syzr` to `generate_keys` **and** `generate_appcast`. Without it, both use
  Sparkle's default keychain account, the one Space-tag's scripts use, and the two apps would share a key.
- Commit only the public key. The private key lives in the login keychain, with a backup in a password manager.
- **Maintainer step:** allow the keychain prompt and store the backup before the first Sparkle release.
  Losing the key strands installed copies.

### `scripts/publish-cf.sh`

- Run `generate_appcast` over `build/downloads` after the zips are downloaded, with:
  - `--maximum-versions 0`: the default keeps 3 versions and moves older zips to `old_updates/`, which
    would break their existing download URLs
  - `--maximum-deltas 0`: deltas are out of scope, and the default creates up to 5
  - `--download-url-prefix` set to the Worker's base URL
- Check that the **newest** item has `sparkle:edSignature`. A check for the string anywhere isn't enough:
  v1.1.0 has no public key, so its entry stays unsigned, and an older signed entry could hide a newer unsigned one.
- Run every check before `wrangler deploy`, so a failure leaves the live feed alone.
- The tool lives in `.build/artifacts/sparkle/Sparkle/bin/`; run `swift package resolve` first for fresh checkouts.
- Publishing will fail until the first Sparkle release exists on GitHub. That is expected.

### Release guard

- New `scripts/require-newer-build.sh`, called by `release.sh` before it builds, so a bad release stops
  before notarization and before `release-bump.sh` creates the GitHub release.
- Compare `git rev-list --count HEAD` with the highest `sparkle:version` in the live feed.
- 404 counts as "nothing published yet" and passes. Any other fetch failure, or a 200 with no readable version, fails.

### Feed URL

- `https://syzr.<workers-subdomain>.workers.dev/appcast.xml`. Development reads the real host from the deployed Worker.
- Define the base URL once and have the scripts share it.
- The host becomes public in the repo and in every shipped app. If it ever moves, the old URL must keep
  serving the feed for installed copies.

### Docs

- `docs/RELEASING.md`: key creation, backup, restore; the new publish step; the guard; the new variables
- `feature-map.md`: menu item, toggle, feed and guard
- `DESIGN.md`: only if Design changes a rule

## 6. Design needed

- Menu: confirm the item sits directly above "Settings…" in the same group, with no shortcut
- General pane: where the row goes (suggested: in the Launch at Login card, under a divider) and its detail
  text (suggested: "Checks when SYZR starts, then once a day.")
- Confirm the pane still fits the fixed 776 × 620 window with one more row, including when the config error banner shows
- Sparkle's own windows stay standard

## 7. Acceptance criteria

App
- [ ] "Check for Updates…" is directly above "Settings…" and shows Sparkle's standard UI
- [ ] It is disabled while `canCheckForUpdates` is false; other items are unaffected
- [ ] The toggle is on by default on a fresh install, persists, and controls the launch check
- [ ] Launch shows nothing when there is no update or no network
- [ ] `mise run run` still launches, with the item disabled and the row hidden

Bundle
- [ ] Info.plist has the three `SU*` keys; `Sparkle.framework` is embedded without XPCServices
- [ ] Developer ID build passes deep strict verification, notarization and `spctl`; ad-hoc build launches

Release
- [ ] `appcast.xml` is served by the Worker, and its newest item is signed and points to a working zip URL
- [ ] Every previously published zip URL and `/latest` still work; no delta files are published
- [ ] Publish stops before deploying if the newest item is unsigned
- [ ] The guard fails on an equal or lower build number and passes on 404
- [ ] `docs/RELEASING.md` covers key creation, backup and restore

End to end
- [ ] A Developer ID build with a lower `CFBundleVersion` offers the newer release, installs it and relaunches
- [ ] The Accessibility grant survives that update
- [ ] `scripts/test.sh` passes

Before merge, run the end-to-end check against a test feed. Repeat it against the live feed after the first
Sparkle release, since no signed release exists until then.

## 8. Out of scope

- DMG distribution
- Moving hosting off the Worker or GitHub Releases
- Delta updates, beta or prerelease channels
- CI release automation
- Automatic download and install without asking, custom update windows, notifications for later checks

## 9. Assumptions (full auto)

- SYZR gets its own signing key instead of sharing Space-tag's
- The feed stays on the `workers.dev` host rather than a new custom domain
- Sparkle's default 24-hour interval is fine

## 10. Open questions

None blocking.
