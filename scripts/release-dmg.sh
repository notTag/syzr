#!/bin/sh
set -eu

fail() {
  echo "error: $1" >&2
  exit 1
}

[ $# -eq 1 ] || fail "usage: scripts/release-dmg.sh <version>  (packages build/SYZR.app)"
version="$1"

cd "$(dirname "$0")/.."
. scripts/notarize.sh

app="build/SYZR.app"
release_dmg="build/SYZR-$version.dmg"

app_version="$(plutil -extract CFBundleShortVersionString raw -o - "$app/Contents/Info.plist")" \
  || fail "could not read the version of $app"
[ "$app_version" = "$version" ] || fail "$app is version $app_version, expected $version"
xcrun stapler validate "$app" || fail "$app has no stapled notarization ticket"

rm -f "$release_dmg"
scripts/dmg.sh
mv build/SYZR.dmg "$release_dmg"

notarize "$release_dmg"
xcrun stapler staple "$release_dmg"
xcrun stapler validate "$release_dmg"

spctl --assess --type open --context context:primary-signature -vv "$release_dmg" 2>&1 | tee /dev/stderr \
  | grep -q 'source=Notarized Developer ID' \
  || fail "Gatekeeper does not accept $release_dmg as Notarized Developer ID"
