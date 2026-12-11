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

cd "$(dirname "$0")/.."
$dry_run || [ -z "$(git status --porcelain)" ] || fail "working tree is dirty; commit or stash first"

SYZR_VERSION="$version" scripts/bundle.sh

app="build/SYZR.app"
upload_zip="build/SYZR-$version-notarize.zip"
release_zip="build/SYZR-$version.zip"
profile="${SYZR_NOTARY_PROFILE:-syzr-notary}"

codesign -dv "$app" 2>&1 | grep -q '^TeamIdentifier=not set' \
  && fail "$app is ad-hoc signed; a Developer ID Application identity is required"

rm -f "$upload_zip" "$release_zip"

if $dry_run; then
  codesign -d -r- "$app"
  echo "Dry run: signed with Developer ID; skipping notarization, stapling and packaging"
  exit 0
fi

ditto -c -k --keepParent "$app" "$upload_zip"

submission="$(xcrun notarytool submit "$upload_zip" --keychain-profile "$profile" --wait 2>&1)" || true
echo "$submission"
rm -f "$upload_zip"

if ! echo "$submission" | grep -q 'status: Accepted'; then
  [ -n "$(echo "$submission" | awk '/^ *id:/')" ] \
    || fail "notarytool submit failed (is the '$profile' keychain profile stored? see docs/RELEASING.md)"
  submission_id="$(echo "$submission" | awk '/^ *id:/ { print $2; exit }')"
  xcrun notarytool log "$submission_id" --keychain-profile "$profile" || true
  fail "notarization was not accepted"
fi

xcrun stapler staple "$app"
xcrun stapler validate "$app"
ditto -c -k --keepParent "$app" "$release_zip"

spctl --assess --type execute -vv "$app" 2>&1 | tee /dev/stderr \
  | grep -q 'source=Notarized Developer ID' \
  || fail "Gatekeeper does not accept $app as Notarized Developer ID"

echo
echo "Release artifact: $release_zip"
echo "Publish with:"
echo "  gh release create v$version $release_zip --title \"SYZR $version\" --generate-notes"
