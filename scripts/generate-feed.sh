#!/bin/sh
set -eu

fail() {
  echo "error: $1" >&2
  exit 1
}

[ $# -eq 2 ] || fail "usage: scripts/generate-feed.sh <folder-of-zips> <newest-version>"
archives="$1"
newest_version="$2"

project="$(dirname "$0")/.."
. "$project/scripts/update-feed.sh"

swift package --package-path "$project" resolve
"$project/.build/artifacts/sparkle/Sparkle/bin/generate_appcast" \
  --account "$update_key_account" \
  --maximum-versions 0 \
  --maximum-deltas 0 \
  --download-url-prefix "${SYZR_DOWNLOAD_SITE:-$download_site}/" \
  "$archives"

feed="$archives/appcast.xml"
newest_build="$(newest_build_in_feed "$feed")"
[ -n "$newest_build" ] || fail "no build number found in $feed"

feed_version="$(feed_item_value "$feed" "$newest_build" "*[local-name()='shortVersionString']")"
[ "$feed_version" = "$newest_version" ] \
  || fail "newest feed item is $feed_version (build $newest_build), expected $newest_version"

signature="$(feed_item_value "$feed" "$newest_build" "*[local-name()='enclosure']/@*[local-name()='edSignature']")"
[ -n "$signature" ] \
  || fail "SYZR $feed_version (build $newest_build) has no sparkle:edSignature; see docs/RELEASING.md"

echo "Update feed offers SYZR $feed_version (build $newest_build), signed"
