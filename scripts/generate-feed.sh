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
feed="$archives/appcast.xml"

info_plist="$(mktemp)"
trap 'rm -f "$info_plist"' EXIT

extract_info_plist() {
  unzip -p "$1" SYZR.app/Contents/Info.plist > "$info_plist" \
    && plutil -lint -s "$info_plist"
}

has_update_key() {
  plutil -extract SUPublicEDKey raw -o - "$info_plist" >/dev/null 2>&1
}

write_empty_feed() {
  cat > "$feed" <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0">
  <channel>
    <title>SYZR</title>
  </channel>
</rss>
XML
}

any_release_can_update=false
for release_zip in "$archives"/*.zip; do
  [ -f "$release_zip" ] || fail "no release zips in $archives"
  extract_info_plist "$release_zip" || fail "could not read Info.plist in $release_zip"
  if has_update_key; then
    any_release_can_update=true
  fi
done

if ! $any_release_can_update; then
  write_empty_feed
  echo "No release includes Sparkle yet; wrote an empty update feed"
  exit 0
fi

swift package --package-path "$project" resolve
"$project/.build/artifacts/sparkle/Sparkle/bin/generate_appcast" \
  --account "$update_key_account" \
  --maximum-versions 0 \
  --maximum-deltas 0 \
  --download-url-prefix "${SYZR_DOWNLOAD_SITE:-$download_site}/" \
  "$archives"

newest_build="$(newest_build_in_feed "$feed")"
[ -n "$newest_build" ] || fail "no build number found in $feed"

feed_version="$(feed_item_value "$feed" "$newest_build" "*[local-name()='shortVersionString']")"
[ "$feed_version" = "$newest_version" ] \
  || fail "newest feed item is $feed_version (build $newest_build), expected $newest_version"

signature="$(feed_item_value "$feed" "$newest_build" "*[local-name()='enclosure']/@*[local-name()='edSignature']")"
[ -n "$signature" ] \
  || fail "SYZR $feed_version (build $newest_build) has no sparkle:edSignature; see docs/RELEASING.md"

echo "Update feed offers SYZR $feed_version (build $newest_build), signed"
