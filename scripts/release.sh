#!/bin/sh
set -eu

fail() {
  echo "error: $1" >&2
  exit 1
}

dry_run=false
if [ "${1:-}" = "--dry-run" ]; then
  dry_run=true
  shift
fi

[ $# -eq 1 ] || fail "usage: scripts/release.sh [--dry-run] <version>  (e.g. 1.1.0)"
version="$1"
echo "$version" | grep -Eqx '[0-9]+(\.[0-9]+){0,2}' || fail "version must look like 1.1.0, got '$version'"

cd "$(dirname "$0")/.."
commit="$(git rev-parse HEAD)"
support_link="https://buy.stripe.com/00w7sL4pReJD4O207mgjC00"
if ! $dry_run; then
  case "$support_link" in
    *REPLACE_WITH_LIVE_LINK* | */test_*) fail "support_link is not a live Stripe Payment Link; see docs/RELEASING.md" ;;
  esac
  [ -z "$(git status --porcelain)" ] || fail "working tree is dirty; commit or stash first"
  [ -n "$(git branch --remotes --contains "$commit")" ] || fail "commit $commit is not pushed; push it first"
  existing_tag="$(git ls-remote --tags origin "refs/tags/v$version")"
  [ -z "$existing_tag" ] || fail "tag v$version already exists on origin; pick a new version"
  scripts/require-newer-build.sh
fi

unset SYZR_BUILD_NUMBER SYZR_FEED_URL
SYZR_SUPPORT_URL="$support_link" SYZR_VERSION="$version" SYZR_ARCHS="arm64 x86_64" scripts/bundle.sh

app="build/SYZR.app"
upload_zip="build/SYZR-$version-notarize.zip"
release_zip="build/SYZR-$version.zip"
profile="${SYZR_NOTARY_PROFILE:-syzr-notary}"

codesign -dvv "$app" 2>&1 | grep -q '^Authority=Developer ID Application' \
  || fail "$app is not signed with a Developer ID Application identity"

if $dry_run; then
  codesign -d -r- "$app"
  echo "Dry run: signed with Developer ID; skipping notarization, stapling and packaging"
  exit 0
fi

rm -f "$upload_zip" "$release_zip"
ditto -c -k --keepParent "$app" "$upload_zip"

submission="$(xcrun notarytool submit "$upload_zip" --keychain-profile "$profile" --wait 2>&1)" || true
echo "$submission"
rm -f "$upload_zip"

if ! echo "$submission" | grep -q 'status: Accepted'; then
  submission_id="$(echo "$submission" | awk '/^ *id:/ { print $2; exit }')"
  [ -n "$submission_id" ] \
    || fail "notarytool submit failed (is the '$profile' keychain profile stored? see docs/RELEASING.md)"
  xcrun notarytool log "$submission_id" --keychain-profile "$profile" || true
  fail "notarization was not accepted"
fi

xcrun stapler staple "$app"
xcrun stapler validate "$app"

spctl --assess --type execute -vv "$app" 2>&1 | tee /dev/stderr \
  | grep -q 'source=Notarized Developer ID' \
  || fail "Gatekeeper does not accept $app as Notarized Developer ID"

ditto -c -k --keepParent "$app" "$release_zip"

support_notes="SYZR is free. If it helps you, you can pay what you want to support it: [Support SYZR]($support_link)"

echo
echo "Release artifact: $release_zip"
echo "Publish with:"
echo "  gh release create v$version $release_zip --target $commit --title \"SYZR $version\" --notes \"$support_notes\" --generate-notes"
