#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

site="build/downloads"
rm -rf "$site"
mkdir -p "$site"

feed_archives="$(mktemp -d)"
trap 'rm -rf "$feed_archives"' EXIT

# Every deploy replaces all assets, so mirror every GitHub release, not only the newest.
release_tags="$(gh release list --json tagName --jq '.[].tagName')"
[ -n "$release_tags" ] || { echo "error: no GitHub releases to publish" >&2; exit 1; }

for tag in $release_tags; do
  gh release download "$tag" --pattern 'SYZR-*.zip' --pattern 'SYZR-*.dmg' --dir "$site"
done

latest_tag="$(gh release view --json tagName --jq .tagName)"
latest_version="${latest_tag#v}"
latest_dmg="SYZR-$latest_version.dmg"
[ -f "$site/$latest_dmg" ] \
  || { echo "error: release $latest_tag has no $latest_dmg; see docs/RELEASING.md" >&2; exit 1; }
echo "/latest /$latest_dmg 302" > "$site/_redirects"

unset SYZR_DOWNLOAD_SITE
cp "$site"/*.zip "$feed_archives"
scripts/generate-feed.sh "$feed_archives" "$latest_version"
cp "$feed_archives/appcast.xml" "$site"

npx --yes wrangler deploy  # ponytail: bunx breaks wrangler deploy (unenv not found)
