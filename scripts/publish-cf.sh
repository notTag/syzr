#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

site="build/downloads"
rm -rf "$site"
mkdir -p "$site"

# Every deploy replaces all assets, so mirror every GitHub release, not only the newest.
release_tags="$(gh release list --json tagName --jq '.[].tagName')"
[ -n "$release_tags" ] || { echo "error: no GitHub releases to publish" >&2; exit 1; }

for tag in $release_tags; do
  gh release download "$tag" --pattern 'SYZR-*.zip' --dir "$site"
done

latest_tag="$(gh release view --json tagName --jq .tagName)"
latest_version="${latest_tag#v}"
echo "/latest /SYZR-$latest_version.zip 302" > "$site/_redirects"

unset SYZR_DOWNLOAD_SITE
scripts/generate-feed.sh "$site" "$latest_version"

npx --yes wrangler deploy  # ponytail: bunx breaks wrangler deploy (unenv not found)
