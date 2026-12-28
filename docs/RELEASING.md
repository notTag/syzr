# Releasing SYZR

## Local builds

```sh
scripts/bundle.sh && open build/SYZR.app
```

`scripts/bundle.sh` signs with the first `Developer ID Application` identity in your keychain,
with hardened runtime and a secure timestamp. A Developer ID signature keeps the same designated
requirement across rebuilds, so the Accessibility grant survives them.

The secure timestamp needs a network connection. Offline, use `SYZR_SIGN_IDENTITY=-`.

| Variable | Effect |
|---|---|
| `SYZR_SIGN_IDENTITY` unset | First `Developer ID Application` identity, else ad-hoc with a warning |
| `SYZR_SIGN_IDENTITY=-` | Ad-hoc signing (the Accessibility grant resets every build) |
| `SYZR_SIGN_IDENTITY=<name or hash>` | That identity |
| `SYZR_SUPPORT_URL` | Page that Support SYZR… opens (default: the live link in `StatusMenu.swift`) |
| `SYZR_VERSION` | `CFBundleShortVersionString` (default `1.0`) |
| `SYZR_BUILD_NUMBER` | `CFBundleVersion` (default: the commit count). For update testing; `release.sh` ignores it |
| `SYZR_FEED_URL` | `SUFeedURL` (default: the live feed in `scripts/update-feed.sh`). For update testing; `release.sh` ignores it |
| `SYZR_ARCHS` | Space-separated architectures (default: this Mac's; `release.sh` uses `arm64 x86_64`) |

To test payments locally, put `SYZR_SUPPORT_URL=<stripe-sandbox-link>` in `.env` at the root of the checkout
and run `scripts/bundle.sh`. Git ignores `.env`, and `release.sh` passes its own link, so `.env` is not read for releases.

`CFBundleVersion` is the commit count (`git rev-list --count HEAD`).

Check the signature with `codesign -d -r- build/SYZR.app`. It should show
`anchor apple generic and certificate leaf[subject.OU] = <team-id>`, not `cdhash`.

### Disk image

`mise run bundle` runs `scripts/bundle.sh`, then `scripts/dmg.sh`, which packages the app and an Applications link
into `build/SYZR.dmg`. The DMG is signed when the app has a Developer ID signature, otherwise left unsigned.
Releases ship their own notarized, stapled `build/SYZR-<version>.dmg` (see Release). Before handing the local
`build/SYZR.dmg` to someone:

- It is not notarized. macOS blocks a downloaded copy until the user allows it in System Settings → Privacy & Security.
- It only runs on this Mac's architecture. For both, use `SYZR_ARCHS="arm64 x86_64" mise run bundle`.
- `SYZR_SUPPORT_URL` in `.env` is built into the app, so remove a Stripe sandbox link first.

## One-time setup

1. Check that a Developer ID identity exists:
   `security find-identity -v -p codesigning`
2. Create an app-specific password at appleid.apple.com, then store notary credentials in the
   keychain (it prompts for the password):
   `xcrun notarytool store-credentials syzr-notary --apple-id <apple-id> --team-id <team-id>`
   Use another profile name by setting `SYZR_NOTARY_PROFILE`.
3. The first launch of a Developer-ID-signed build needs one more Accessibility grant, because the
   designated requirement changed from `cdhash` to team-based. Rebuilds after that keep it.

Never commit the team ID, Apple ID, certificate name or password: the repo is public.

## Update signing key

Installed apps only accept an update signed with the private half of `update_public_key` in
`scripts/update-feed.sh`. The private key lives in the login keychain under the account `syzr`.
Always pass `--account syzr`: without it, Sparkle's tools use the default account that other apps share.

```sh
swift package resolve
sparkle_tools=.build/artifacts/sparkle/Sparkle/bin
```

- Create, once (already done; prints the public key for `scripts/update-feed.sh`):
  `$sparkle_tools/generate_keys --account syzr`
- Print the public key: `$sparkle_tools/generate_keys --account syzr -p`
- Back up **before the first Sparkle release**: export, store the file in a password manager, then delete it:
  `$sparkle_tools/generate_keys --account syzr -x syzr-update-key.txt`
- Restore on another Mac, then delete the file:
  `$sparkle_tools/generate_keys --account syzr -f syzr-update-key.txt`

macOS asks before a Sparkle tool reads the key. Choose Always Allow for `generate_appcast`, or `mise run publish`
waits at that prompt.

Losing the key strands installed copies: they reject every later update and need a manual download.
Never commit the exported file.

## Release

```sh
scripts/release.sh --dry-run 1.1.0   # bundle and check the signature only
scripts/release.sh 1.1.0
```

Before building, `scripts/require-newer-build.sh` compares the commit count with the newest build in the live update
feed and stops the release unless it is higher, because installed apps ignore an equal or lower build. A 404 or a valid
feed with no items passes (nothing published yet); any other failure to read the feed stops the release.

On a clean tree at a pushed commit, with a version not yet tagged on origin, `release.sh` bundles a universal app with `SYZR_VERSION`,
refuses builds without a Developer ID signature, notarizes (`notarytool submit --wait`), staples, checks the app with `spctl`
and writes `build/SYZR-<version>.zip`. It then runs `scripts/release-dmg.sh <version>`, which packages the stapled app as
`build/SYZR-<version>.dmg`, signs, notarizes and staples the DMG, and checks it with `spctl`. That is a second wait for the
notary. If either notarization is rejected it prints the notary log and exits non-zero.

It does not publish. It prints the command to run after you check the build:

```sh
gh release create v1.1.0 build/SYZR-1.1.0.zip build/SYZR-1.1.0.dmg --target <commit> --title "SYZR 1.1.0" --notes "SYZR is free. If it helps you, you can pay what you want to support it: [Support SYZR](https://buy.stripe.com/00w7sL4pReJD4O207mgjC00)" --generate-notes
```

`release.sh` refuses to release while its link is a placeholder or a Stripe test link.

The support text appears above the generated notes. Its Stripe Payment Link must be live, not test mode,
and is written in three files. Change them together:

- `Sources/Syzr/StatusMenu.swift` (Support SYZR… menu item)
- `scripts/release.sh` (printed publish command)
- `docs/RELEASING.md` (the command above)

Released versions keep opening the link they were built with, so keep it active in Stripe.

## Publish to Cloudflare

After `gh release create`, mirror the releases to the `syzr` Worker (static assets only):

```sh
mise run publish
```

`scripts/publish-cf.sh` downloads every GitHub release zip and DMG into `build/downloads`, points
`/latest` at the newest release's DMG, builds the signed update feed from the zips only, and runs `npx wrangler deploy`.
It stops before deploying if the newest release has no DMG. Older releases may be zip-only, like v1.1.0. GitHub Releases stay the source of truth:
each deploy replaces all assets, so a version deleted on GitHub disappears from Cloudflare too.

`scripts/generate-feed.sh` writes `appcast.xml` and stops the publish, leaving the live feed alone,
unless its newest item is the latest release and is signed. While no release has `SUPublicEDKey` in its Info.plist
(v1.1.0 predates Sparkle), it writes a valid feed with no items instead, so Check for Updates… says SYZR is up to date.
Once any release has the key, an unsigned newest release stops the publish.

Downloads: `https://download.syzr.site/SYZR-<version>.dmg`, `https://download.syzr.site/SYZR-<version>.zip` and
`https://download.syzr.site/latest`, which serves the newest DMG
(Workers Custom Domain set in `wrangler.jsonc`; the marketing site links `/latest`).

Update feed: `https://download.syzr.site/appcast.xml`.
Shipped apps keep the feed URL they were built with, so if the host ever moves, keep serving the feed at the old one.
Needs `npx wrangler login` once. Each file must stay under the 25 MiB static asset limit.

## First Sparkle release

v1.1.0 can't update itself. Say in the first Sparkle release's notes that existing users need to download it by hand once.

## Test an update

1. Build an older app: `SYZR_VERSION=1.1.1 SYZR_BUILD_NUMBER=1 scripts/bundle.sh`, then copy `build/SYZR.app` elsewhere.
2. Open the copy. It should offer the live release, install it and relaunch, and Accessibility should stay granted.

Before anything is live, set `SYZR_FEED_URL=http://localhost:8765/appcast.xml` for the older build, put a zip of a newer
build in an empty folder, run `SYZR_DOWNLOAD_SITE=http://localhost:8765 scripts/generate-feed.sh <folder> <version>`,
and serve it with `python3 -m http.server 8765 --directory <folder>`.
