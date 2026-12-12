# PRD — Signed, notarized release (Ticket #5)

Branch: `t5-notarized-release` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t5`
Status after PRD: → Development (no design pass needed, see §9)
Builds on: `docs/PRD-ticket-1.md` §4 and §7 (v1, merged in PR #1)

## 1. What we're building

A build-and-release path for `SYZR.app` that:
- signs the app with a **stable identity** (Developer ID Application, hardened runtime, secure
  timestamp) instead of today's ad-hoc `codesign --sign -`, and
- **notarizes and staples** a release build, producing a zip that opens on any Mac with no
  Gatekeeper "unidentified developer" block.

Deliverables: a signing option in `scripts/bundle.sh`, a new `scripts/release.sh`, and a short
release section in the README (or `docs/RELEASING.md` if no README exists).

## 2. Who it's for

- **The developer (primary).** Today every rebuild drops the Accessibility grant, so SYZR's
  hotkeys silently stop working until it's re-toggled in System Settings.
- **Anyone installing SYZR from a download.** The repo is public; a non-notarized app is blocked
  by Gatekeeper and needs right-click → Open or `xattr` workarounds.

## 3. Problem it solves

- **Lost Accessibility grant.** TCC stores the grant against the app's *designated requirement*.
  An ad-hoc signature's requirement is its `cdhash`, which changes on every build, so each rebuild
  looks like a new app. A Developer ID signature's requirement is
  `identifier "com.syzr.app" and anchor apple generic and certificate leaf[subject.OU] = <TEAM_ID>`,
  which stays the same across rebuilds and versions, so the grant survives.
- **Gatekeeper.** Downloaded apps must be Developer ID signed and notarized to open normally.

## 4. Tech constraints

- macOS 13+, SwiftPM, no third-party dependencies (unchanged from v1).
- Tools: `codesign`, `xcrun notarytool`, `xcrun stapler`, `ditto`. All ship with the Command Line
  Tools already installed (`/Library/Developer/CommandLineTools`); full Xcode is not needed.
- A valid `Developer ID Application` identity exists in the developer's login keychain (verified
  2026-12-11 with `security find-identity -v -p codesigning`).
- **Nothing identifying goes in the repo.** No team ID, certificate name, Apple ID or password.
  The repo is public. Identity and credentials come from the keychain or environment at run time.
- Hardened runtime needs **no entitlements**: the Accessibility API, Carbon `RegisterEventHotKey`
  and `UserDefaults` all work under it. No sandbox (sandboxed apps can't control other apps'
  windows).

## 5. How it works

### 5.1 `scripts/bundle.sh`: choose the signing identity

- New env var `SYZR_SIGN_IDENTITY`:
  - unset → look up the first `Developer ID Application` identity in the keychain
    (`security find-identity -v -p codesigning`). If none, fall back to ad-hoc `-` and print a
    one-line warning that the Accessibility grant will reset on the next build.
  - `-` → ad-hoc. The explicit opt-out, e.g. for a machine without the cert.
  - any other value → passed straight to `codesign --sign`.
- Non-ad-hoc signing uses `codesign --force --options runtime --timestamp --sign "$identity" "$app"`.
  Ad-hoc stays `codesign --force --sign - "$app"` (`--timestamp` needs a real identity).
- New env var `SYZR_VERSION` (default `1.0`) fills `CFBundleShortVersionString`.
  `CFBundleVersion` = `git rev-list --count HEAD` so every build number increases.
- After signing, run `codesign --verify --strict "$app"` and fail the script if it fails.
- Output stays `build/SYZR.app`. Local dev flow is unchanged: `scripts/bundle.sh && open build/SYZR.app`.

### 5.2 `scripts/release.sh <version>`: notarize and package

1. Require `<version>` (e.g. `1.1.0`) and a clean git tree; exit non-zero with usage otherwise.
2. Run `SYZR_VERSION=<version> scripts/bundle.sh`. Fail if the result is ad-hoc signed. Check with
   `codesign -dv` that `TeamIdentifier` is not `not set`.
3. Zip for upload: `ditto -c -k --keepParent build/SYZR.app build/SYZR-<version>-notarize.zip`.
4. Submit: `xcrun notarytool submit <zip> --keychain-profile "${SYZR_NOTARY_PROFILE:-syzr-notary}" --wait`.
   If the status isn't `Accepted`, print `xcrun notarytool log <submission-id> --keychain-profile …`
   output and exit non-zero.
5. Staple: `xcrun stapler staple build/SYZR.app`, then `xcrun stapler validate build/SYZR.app`.
6. Final artifact: `ditto -c -k --keepParent build/SYZR.app build/SYZR-<version>.zip`. Delete the
   `-notarize.zip`.
7. Check: `spctl --assess --type execute -vv build/SYZR.app` must report
   `source=Notarized Developer ID`.
8. Print the artifact path and the publish command (the script does **not** publish):
   `gh release create v<version> build/SYZR-<version>.zip --title "SYZR <version>" --generate-notes`.

Publishing stays a manual step on purpose: it's outward-facing and permanent, so a person should
run it after checking the build.

### 5.3 One-time setup (documented, not scripted)

Add to the README release section:
1. Check that a `Developer ID Application` identity exists: `security find-identity -v -p codesigning`.
2. Create an app-specific password at appleid.apple.com, then store notary credentials once:
   `xcrun notarytool store-credentials syzr-notary --apple-id <apple-id> --team-id <team-id>`
   (prompts for the password; stored in the keychain, never in the repo).
3. The first launch of a Developer-ID-signed build needs one last Accessibility re-grant: the
   requirement changed from `cdhash` to team-based. After that, rebuilds keep the grant.

### 5.4 Accessibility grant: before and after

| Build | Designated requirement | Grant after rebuild |
|---|---|---|
| Ad-hoc (today) | `cdhash H"…"` | Lost |
| Developer ID (this ticket) | `identifier "com.syzr.app" and anchor apple generic and certificate leaf[subject.OU] = <TEAM_ID>` | Kept |

Verify with `codesign -d -r- build/SYZR.app`.

## 6. Acceptance criteria

- [ ] `scripts/bundle.sh` with the Developer ID cert in the keychain and no env vars produces a
      Developer-ID-signed, hardened-runtime app; `codesign -d -r- build/SYZR.app` shows the
      team-based requirement, and `codesign -dv` shows `flags=0x10000(runtime)` and a `Timestamp=`.
- [ ] `SYZR_SIGN_IDENTITY=- scripts/bundle.sh` still produces an ad-hoc build and prints the warning.
- [ ] **Grant survives rebuild:** grant Accessibility once, change a source file, rerun
      `scripts/bundle.sh`, relaunch, and the hotkeys work with no re-grant.
- [ ] Every hotkey and menu action from PRD #1 / #3 still works in the hardened-runtime build.
- [ ] `scripts/release.sh 1.1.0` produces `build/SYZR-1.1.0.zip`; the unzipped app passes
      `xcrun stapler validate` and `spctl --assess` (`source=Notarized Developer ID`).
- [ ] `scripts/release.sh` with a dirty tree, no version arg, an ad-hoc build or a rejected
      notarization exits non-zero with a clear message.
- [ ] `Info.plist` has the given `CFBundleShortVersionString` and a `CFBundleVersion` that increases.
- [ ] No team ID, cert name, Apple ID or password in any committed file (`git grep` the team ID
      before opening the PR).
- [ ] The README/RELEASING section covers §5.3 setup and the §5.2 release command.
- [ ] `scripts/test.sh` still passes (no Swift source changes expected).

## 7. Out of scope

- **Auto-update.** Sparkle would be the first third-party dependency and needs an EdDSA key, an
  appcast feed and hosting. Not worth it until there are users beyond the developer. Revisit as
  its own ticket; a "Check for Updates…" menu item that opens the GitHub Releases page is the cheap
  middle option.
- CI release builds (GitHub Actions with the cert in secrets). Local release only.
- DMG packaging, a Homebrew cask, the Mac App Store (needs a sandbox, which can't work with AX).
- An app icon.

## 8. Risks

- **Notary credentials not stored yet.** `release.sh` fails at step 4 until §5.3 step 2 is done.
  This doesn't block development of `bundle.sh`; it does block the notarization acceptance check.
- **Hardened runtime regressions.** None expected (no JIT, no dylib loading, no Apple Events), but
  the manual hotkey pass in §6 catches any.

## 9. Design decision

No Design lane. The ticket changes build scripts and docs only; there is no UI, menu change or
user flow to design.

## 10. Decisions taken (defaults, no user input needed)

- Auto-update: deferred (see §7).
- Packaging: notarized `.zip` (stapled app inside), not DMG. One `ditto` call, and Gatekeeper
  accepts it.
- Publishing: manual `gh release create` printed by the script, not run by it.
- Version: passed as an argument to `release.sh`; build number from the commit count.
- Default signing: auto-detect Developer ID, so plain `scripts/bundle.sh` gets the persistent
  grant with no extra flags.
