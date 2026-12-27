# PRD: Download link should download the .dmg, not the .zip (Ticket #38)

Branch: `t38-bug-download-link` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t38`
Status after PRD: → Development

PRD needed: yes. Small script changes, but they touch notarization, the GitHub release, and the live download site.
Design needed: no. No SYZR screen and no website change. The DMG layout (app + Applications link) already exists in
`scripts/dmg.sh`.

## 1. What we're building

Every release ships a signed, notarized, stapled `SYZR-<version>.dmg` next to the zip, and
`https://download.syzr.site/latest` redirects to that DMG. v1.2.0 gets a DMG built from its published app.

## 2. Who it's for

- People who click Download on syzr.site. A DMG is the usual Mac install: open it, drag SYZR to Applications.
- The maintainer: one release command still produces everything, and publishing can't point `/latest` at a missing file.

## 3. Problem

- syzr.site links to `DOWNLOAD_URL` = `https://download.syzr.site/latest` (syzr-website, `src/downloadUrl.ts`).
- `/latest` 302s to `/SYZR-1.1.0.zip`. Visitors get a zip, and it's an old version.
- Causes, all in this repo:
	- `scripts/publish-cf.sh` downloads only `SYZR-*.zip` and writes `/latest /SYZR-<v>.zip 302`
	- `scripts/release.sh` never builds a DMG; `scripts/release-bump.sh` uploads only the zip
	- `scripts/dmg.sh` signs the DMG but doesn't notarize it; `docs/RELEASING.md` says releases don't use it
	- `mise run publish` wasn't run after v1.2.0, so `/latest` still points at 1.1.0

## 4. How it should work

### 4.1 Release builds a notarized DMG (`scripts/release.sh`)

After the app is stapled and `spctl` accepts it, and after `build/SYZR-<version>.zip` is made:

1. Run `scripts/dmg.sh` (builds `build/SYZR.dmg` from the stapled `build/SYZR.app` and signs it with the app's
   Developer ID). Move the result to `build/SYZR-<version>.dmg`.
2. `xcrun notarytool submit <dmg> --keychain-profile "$profile" --wait`. Same handling as the app: on rejection,
   print `notarytool log` and fail.
3. `xcrun stapler staple <dmg>` and `xcrun stapler validate <dmg>`.
4. `spctl --assess --type open --context context:primary-signature -vv <dmg>` must say
   `source=Notarized Developer ID`, else fail.

Implementation notes:
- Pull the submit/accept/log logic into one function in `release.sh` and call it for the app zip and the DMG.
  Don't copy it.
- Put steps 1–4 in one small script, e.g. `scripts/release-dmg.sh <version>`, that works from whatever
  `build/SYZR.app` is there. `release.sh` calls it, and the v1.2.0 backfill (4.4) calls it too. If that means the
  notarize function lives in a shared file both scripts source (like `scripts/update-feed.sh`), do that.
- `--dry-run` stays as it is: it exits before notarization, so it builds no DMG.
- Final hint: "Release artifacts:" lists the zip and the DMG, and the printed `gh release create` command includes
  both files.

### 4.2 GitHub release gets both files (`scripts/release-bump.sh`)

`gh release create "v$next_version" "build/SYZR-$next_version.zip" "build/SYZR-$next_version.dmg" ...`

### 4.3 Download site serves the DMG (`scripts/publish-cf.sh`)

- For each release tag, download `SYZR-*.zip` and `SYZR-*.dmg`. v1.1.0 has no DMG; that's allowed for older releases.
	- `gh release download` with a pattern that matches nothing fails, so download the DMG only for releases whose
	  assets list one (`gh release view <tag> --json assets`), or use one call with both `--pattern` flags.
	  Check which one `gh` accepts.
- Before writing `_redirects`, fail with a clear error if `build/downloads/SYZR-<latest>.dmg` is missing. Nothing
  gets deployed, so `/latest` never points at a 404.
- `_redirects`: `/latest /SYZR-<latest>.dmg 302`
- **The update feed must only see zips.** `scripts/generate-feed.sh` runs Sparkle's `generate_appcast` on the
  whole folder, and `generate_appcast` also reads `.dmg` archives. A DMG next to its zip could add a duplicate or a
  DMG item to `appcast.xml`. Run `generate-feed.sh` on a folder that holds only the zips: download the zips, build
  the feed, then download the DMGs into `build/downloads`. Or give `generate-feed.sh` a temp folder of zips and copy
  `appcast.xml` back. Then check that `appcast.xml` has no `.dmg` URL.
- Asset size: v1.2.0 zip is 1.7 MB; a DMG will be about the same, far below the 25 MiB Workers asset limit.

### 4.4 Backfill v1.2.0 (same bits, no new version)

1. Download `SYZR-1.2.0.zip` from the v1.2.0 release into a new empty directory under `build/`.
2. `ditto -x -k` it so the app ends up at `build/SYZR.app`. Check it with `xcrun stapler validate build/SYZR.app` and
   `spctl --assess --type execute -vv build/SYZR.app`, which must say Notarized Developer ID.
3. Run the 4.1 DMG script for version `1.2.0`. It builds, signs, notarizes, staples and checks `build/SYZR-1.2.0.dmg`.
4. `gh release upload v1.2.0 build/SYZR-1.2.0.dmg`. This only adds a file; nothing live changes yet.
5. `mise run publish` with the new `publish-cf.sh`. This changes production: run it from merged `main`, not from the
   feature branch.

v1.1.0 stays zip-only. `/SYZR-1.1.0.zip` keeps working.

### 4.5 Docs

- `docs/RELEASING.md`
	- Disk image section: releases ship a notarized, stapled `SYZR-<version>.dmg`. Remove "Releases don't use it" and
	  the not-notarized warning for release DMGs. `mise run bundle`'s local `build/SYZR.dmg` is still not notarized.
	- Release section: name both files, and the DMG notarization step.
	- Publish section: `publish-cf.sh` mirrors zips and DMGs, `/latest` → newest DMG, fails when the newest release
	  has no DMG, and the feed reads only the zips.
	- Downloads line: add `https://download.syzr.site/SYZR-<version>.dmg`, and say `/latest` serves the DMG.
- `mise.toml` `[tasks.publish]` description: mention zips and DMGs.

## 5. Out of scope

- syzr-website: `DOWNLOAD_URL` stays `https://download.syzr.site/latest`.
- Update feed: Sparkle keeps updating from the zips. `generate-feed.sh` logic doesn't change.
- DMG styling (background image, icon placement).
- A DMG for v1.1.0.

## 6. Acceptance criteria

- Each release made with `mise run release:*` includes a signed, notarized, stapled `SYZR-<version>.dmg`.
- `https://download.syzr.site/latest` redirects to the newest release's DMG.
- Every download link on syzr.site downloads a DMG that opens and installs.
- Zips stay published; `/appcast.xml` is unchanged in content apart from release changes, and lists no DMG.
- `publish-cf.sh` fails without deploying when the newest release has no DMG.
- `DOWNLOAD_URL` stays the same.

## 7. Verification

- `xcrun stapler validate build/SYZR-1.2.0.dmg` passes.
- `spctl --assess --type open --context context:primary-signature -vv build/SYZR-1.2.0.dmg` says
  `source=Notarized Developer ID`.
- Guard check: run `publish-cf.sh`'s download + guard steps against a release list whose newest release has no DMG
  (e.g. before the 4.4 upload, or stop just before `wrangler deploy`). It must fail.
- `build/downloads/appcast.xml` has no `.dmg` URL.
- After publish:
	- `/latest` → 302 to `/SYZR-1.2.0.dmg`, which returns 200
	- `/SYZR-1.2.0.zip`, `/SYZR-1.1.0.zip` and `/appcast.xml` return 200
- In a browser: click Download on syzr.site, open the DMG, drag SYZR to Applications, launch it. The only Gatekeeper
  prompt is the standard "downloaded from the Internet" one.
- `shellcheck` / `sh -n` on the changed scripts. `scripts/test-update-feed.sh` still passes.

## 8. Risks

- Notarizing the DMG adds one more notary wait (usually minutes) to each release.
- `mise run publish` deploys production. Run it only after the 4.4 upload and from merged `main`.
- The notary profile and Developer ID key are in the maintainer's keychain. The backfill and verification have to
  run on that Mac.

## 9. Open questions

None.
