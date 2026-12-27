# PRD: App error when retrieving update info (Ticket #36)

Branch: `t36-bug-app-error` · Worktree: `/Users/nicktag/Code/Projects/syzr/.worktrees/t36`
Status after PRD: → Development

PRD needed: yes. It is a small change, but it touches the checks that keep a bad update from reaching installed apps.
Design needed: no. Sparkle's standard windows stay as they are and no SYZR screen changes.

## 1. What we're building

A valid, empty update feed that `mise run publish` can deploy before the first Sparkle release exists,
so "Check for Updates…" says "You're up to date!" instead of showing an error.

## 2. Who it's for

- Anyone running a build that includes Sparkle. Today that is only local builds from `mise run bundle`;
  the shipped v1.1.0 has no updater.
- The maintainer, who can't publish anything to Cloudflare until this is fixed.

## 3. Problem it solves

`https://download.syzr.site/appcast.xml` returns 404, and Sparkle reports that as an update error.
The feed was never deployed: `generate-feed.sh` requires the newest release to be signed, the only release
(v1.1.0) predates Sparkle and can't be signed, so `publish-cf.sh` stops before `wrangler deploy`.

## 4. How it should work

### Publishing (`scripts/generate-feed.sh`)

| Zips in `build/downloads` | Result |
|---|---|
| None has `SUPublicEDKey` in its Info.plist | Write an empty `appcast.xml`, say so, exit 0 |
| Any has `SUPublicEDKey`, newest release is signed | Unchanged: signed feed |
| Any has `SUPublicEDKey`, newest release is unsigned | Unchanged: fail before deploying |
| No zips, or an Info.plist can't be read | Fail |

### Checking for updates

| Live feed | Result |
|---|---|
| Empty | "You're up to date!"; the launch check shows nothing |
| Has a newer signed build | Sparkle offers it |
| Unreachable or broken | Sparkle's standard error, as today |

### Releasing (`scripts/require-newer-build.sh`)

| Live feed | Result |
|---|---|
| 404 | Pass, as today |
| 200, a valid feed with no items | Pass: nothing published yet |
| 200, items but no readable build number | Fail, as today |
| 200, not a feed (HTML, broken XML) | Fail, as today |

## 5. Corrections to the ticket

These replace the matching lines in the ticket's Fix section.

1. **Decide by `SUPublicEDKey`, not by signature.** The ticket says to write the empty feed when no release carries a
   signature. If the first Sparkle release came out unsigned, no release would carry one, and publishing would
   succeed with an empty feed, hiding the mistake. The public key is in the app itself: v1.1.0 doesn't have it, and
   `bundle.sh` writes it into every build since #31.
2. **`require-newer-build.sh` must change too.** It isn't in the ticket's file list. It exits 1 on an empty feed
   ("no build number found"), and `release.sh` calls it before building, so deploying the empty feed alone would
   block the v1.2.0 release that is the real fix.

## 6. Implementation notes (Development)

- `scripts/generate-feed.sh`: do the check before `swift package resolve` and `generate_appcast`. The empty case needs
  neither, nor the signing key. Read the plist with `unzip -p <zip> SYZR.app/Contents/Info.plist` and `plutil`.
  Release zips also contain `._Info.plist` entries, so use the exact path.
- Empty feed: `<rss version="2.0">` with one `<channel>` containing a `<title>` and no `<item>`.
- `scripts/require-newer-build.sh`: treat the feed as empty only when it parses, has `/rss/channel`, and has zero
  items. Keep every other failure.
- `scripts/publish-cf.sh`, `scripts/update-feed.sh`, `AppUpdater.swift`: no change expected.
- `docs/RELEASING.md`: replace "Until the first release that includes Sparkle is on GitHub, publishing stops there…" with
  the empty-feed behavior, and add the empty feed next to "A 404 passes".
- `feature-map.md`: update the update feed line.

### Rollout

1. Merge to `main`.
2. Run `mise run publish` from `main`. This deploys to production and needs a `wrangler` login. Deploy after the merge,
   so the live feed is never empty while `main` still has the old release guard.
3. Check the live items in section 7.

The first Sparkle release (v1.2.0) then replaces the empty feed through the normal release steps.

## 7. Acceptance criteria

Before merge (local folder and local server)
- [x] With only the v1.1.0 zip, `generate-feed.sh` exits 0 and writes a feed that parses and has no items
- [x] With a zip that has `SUPublicEDKey` as the newest release but no signature, it exits non-zero
- [x] With a signed newest release, the feed is the same as before this change
- [x] `require-newer-build.sh` passes on an empty feed and on 404
- [x] `require-newer-build.sh` fails on an HTML page returned with 200, on items without a build number, and on an equal or higher published build
- [x] A bundle built with `SYZR_FEED_URL` pointing at the local empty feed shows "You're up to date!", and its launch check shows nothing and logs no appcast error
- [x] `docs/RELEASING.md` and `feature-map.md` match the new behavior
- [x] `scripts/test.sh` passes

After `mise run publish`
- [ ] `https://download.syzr.site/appcast.xml` returns 200 with a valid feed
- [ ] `/latest` and `/SYZR-1.1.0.zip` still work
- [ ] "Check for Updates…" on a normal local bundle no longer shows the error

## 8. Out of scope

- Publishing v1.2.0
- Changing the feed host or URL
- Custom error text or windows
- Offering v1.1.0 in the feed

## 9. Verified on 2026-12-27

- Live: `/appcast.xml` returns 404; `/latest` redirects to `/SYZR-1.1.0.zip`
- The v1.1.0 zip (build 179) has no `SUPublicEDKey`
- `require-newer-build.sh` exits 1 against a locally served empty feed
- Sparkle 2.11.1 source: "You're up to date!" is the message when "the feed doesn't contain any updates". Not yet seen
  in a running SYZR build; section 7 covers that.

## 10. Open questions

None.
