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
| `SYZR_ARCHS` | Space-separated architectures (default: this Mac's; `release.sh` uses `arm64 x86_64`) |

To test payments locally, put `SYZR_SUPPORT_URL=<stripe-sandbox-link>` in `.env` at the root of the checkout
and run `scripts/bundle.sh`. Git ignores `.env`, and `release.sh` passes its own link, so `.env` is not read for releases.

`CFBundleVersion` is the commit count (`git rev-list --count HEAD`).

Check the signature with `codesign -d -r- build/SYZR.app`. It should show
`anchor apple generic and certificate leaf[subject.OU] = <team-id>`, not `cdhash`.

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

## Release

```sh
scripts/release.sh --dry-run 1.1.0   # bundle and check the signature only
scripts/release.sh 1.1.0
```

On a clean tree at a pushed commit, with a version not yet tagged on origin, `release.sh` bundles a universal app with `SYZR_VERSION`,
refuses builds without a Developer ID signature, notarizes (`notarytool submit --wait`), staples, checks the app with `spctl`
and writes `build/SYZR-<version>.zip`. If notarization is rejected it prints the notary log and exits non-zero.

It does not publish. It prints the command to run after you check the build:

```sh
gh release create v1.1.0 build/SYZR-1.1.0.zip --target <commit> --title "SYZR 1.1.0" --notes "SYZR is free. If it helps you, you can pay what you want to support it: [Support SYZR](https://buy.stripe.com/00w7sL4pReJD4O207mgjC00)" --generate-notes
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

`scripts/publish-cf.sh` downloads every GitHub release zip into `build/downloads`, points
`/latest` at the newest one, and runs `npx wrangler deploy`. GitHub Releases stay the source of truth:
each deploy replaces all assets, so a version deleted on GitHub disappears from Cloudflare too.

Downloads: `https://download.syzr.site/SYZR-<version>.zip` and `https://download.syzr.site/latest`
(Workers Custom Domain set in `wrangler.jsonc`; the marketing site links `/latest`).
Needs `npx wrangler login` once. Each file must stay under the 25 MiB static asset limit.
