# PRD — `mise run bundle` creates a .dmg (Ticket #35)

Branch: `t35-update-the-mise` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t35`
Status after PRD: → Development (build tooling, no UI, see §8)

## 1. What we're building

`mise run bundle` packages the app it builds into `build/SYZR.dmg`. The disk image holds `SYZR.app`
and a link to `/Applications`, so installing is one drag. `build/SYZR.app` is still produced.

## 2. Who it's for

- The developer, who runs `mise run bundle` and wants one file to pass on
- The person who receives that file and installs SYZR from it

## 3. Problem it solves

A `.app` is a folder: it has to be zipped before it can be sent, and nothing tells the recipient to
move it to Applications. A DMG is a single file with the install step built in.

## 4. How it works

### 4.1 New `scripts/dmg.sh`

POSIX `sh` with `set -eu`, starting from the repo root like the other scripts.

1. Fail with a clear message if `build/SYZR.app` is missing
2. Create a staging directory with `mktemp -d` and remove it with a `trap` on exit
3. Copy the app in with `ditto`, which preserves the signature and framework symlinks, then
   `ln -s /Applications <stage>/Applications`
4. `hdiutil create -volname SYZR -srcfolder <stage> -format UDZO -ov build/SYZR.dmg`
5. Sign the DMG when the app has a Developer ID signature (§4.2)
6. Print `build/SYZR.dmg` as the last line

### 4.2 Signing

`bundle.sh` does not export the identity it picked, and `SYZR_SIGN_IDENTITY` can override the default.
Read the identity from the built app instead of repeating the lookup:

- `codesign -dvv build/SYZR.app` prints an `Authority=Developer ID Application: …` line, the same
  line `release.sh` checks. Pass that name to `codesign --force --timestamp --sign`
- No such line (ad hoc or another certificate type): leave the DMG unsigned and still exit 0
- A signing failure fails the task. Don't fall back to an unsigned DMG

If two valid certificates share that name, `codesign` reports it as ambiguous and the task fails.
That is acceptable; removing the old certificate fixes it.

### 4.3 mise task

In `mise.toml`, `[tasks.bundle]` runs `scripts/bundle.sh`, then `scripts/dmg.sh`, stopping if the
first fails. The description names `build/SYZR.dmg`.

`scripts/bundle.sh` and `scripts/release.sh` do not change. `release.sh` calls `bundle.sh` directly,
so releases never build a DMG.

### 4.4 Docs

- `feature-map.md`: add the DMG, `scripts/dmg.sh`, near the bundle line. Line 83 lists the scripts
  that mise wraps; add `scripts/dmg.sh` there
- `docs/RELEASING.md`: say that `mise run bundle` also creates `build/SYZR.dmg`, and list the limits
  in §5. Its `scripts/bundle.sh && open build/SYZR.app` instructions stay correct

## 5. Known limits

These follow from the ticket's scope. Document them, don't solve them here.

- **Gatekeeper:** the DMG is not notarized. macOS blocks a downloaded copy on another Mac until the
  user allows it in System Settings → Privacy & Security. The notarized release zip has no such step
- **Architecture:** `bundle.sh` builds for the current Mac only. For both, run
  `SYZR_ARCHS="arm64 x86_64" mise run bundle`
- **Support link:** `bundle.sh` reads `SYZR_SUPPORT_URL` from `.env`, which can point at the Stripe
  sandbox. A DMG built that way carries the sandbox link

## 6. Out of scope

- Release artifacts: the notarized zip, Sparkle appcast and Cloudflare mirror stay on the zip
- Notarizing or stapling the DMG
- DMG styling: background image, icon layout, window size
- A version number in the DMG file name

## 7. Acceptance criteria and verification

There is no Swift change, so these are checked by running the commands.

1. `mise run bundle` exits 0, its last line is `build/SYZR.dmg`, and `build/SYZR.app` still exists
2. `hdiutil verify build/SYZR.dmg` passes
3. The mounted DMG shows `SYZR.app` and an `Applications` link to `/Applications`. A copy of the app
   passes `codesign --verify --deep --strict` and launches
4. With a Developer ID identity, `codesign --verify build/SYZR.dmg` passes
5. `SYZR_SIGN_IDENTITY=- mise run bundle` exits 0 and leaves an unsigned DMG (`codesign --verify`
   reports "not signed at all")
6. A second `mise run bundle` succeeds and overwrites the DMG
7. No staging directory is left behind, on success or failure
8. `git diff main -- scripts/bundle.sh scripts/release.sh` is empty, and
   `scripts/release.sh --dry-run <version>` creates no DMG

Checked while writing this PRD, with a dummy app: the `hdiutil create` command above works, overwrites
an existing DMG, passes `hdiutil verify`, and mounts with both items. Signing was not tried.

## 8. Lane decision

No app window, control or copy changes, and DMG styling is out of scope. There is nothing to design,
so the ticket goes straight to Development.

## 9. Open questions

None.
