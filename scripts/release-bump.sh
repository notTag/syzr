#!/bin/sh
set -eu

fail() {
  echo "error: $1" >&2
  exit 1
}

part="${1:-}"
case "$part" in
  major | minor | patch) ;;
  *) fail "usage: scripts/release-bump.sh <major|minor|patch>" ;;
esac

cd "$(dirname "$0")/.."
git fetch --quiet --tags origin

# No tag yet means the shipped app is 1.0 (bundle.sh's default CFBundleShortVersionString).
latest_tag="$(git tag --list 'v[0-9]*' --sort=-v:refname | head -n 1)"
current_version="${latest_tag#v}"
current_version="${current_version:-1.0.0}"

major="$(echo "$current_version" | cut -d. -f1)"
minor="$(echo "$current_version" | cut -d. -f2)"
patch="$(echo "$current_version" | cut -d. -f3)"

case "$part" in
  major) next_version="$((major + 1)).0.0" ;;
  minor) next_version="$major.$((minor + 1)).0" ;;
  patch) next_version="$major.$minor.$((${patch:-0} + 1))" ;;
esac

echo "Releasing $current_version -> $next_version"
scripts/release.sh "$next_version"

commit="$(git rev-parse HEAD)"
# Read from release.sh so the live link stays in the three files docs/RELEASING.md lists.
support_link="$(sed -n 's/^support_link="\(.*\)"$/\1/p' scripts/release.sh)"
[ -n "$support_link" ] || fail "could not read support_link from scripts/release.sh"
support_notes="SYZR is free. If it helps you, you can pay what you want to support it: [Support SYZR]($support_link)"

gh release create "v$next_version" "build/SYZR-$next_version.zip" "build/SYZR-$next_version.dmg" \
  --target "$commit" \
  --title "SYZR $next_version" \
  --notes "$support_notes" \
  --generate-notes

git fetch --quiet --tags origin
echo "Published v$next_version. Mirror it to Cloudflare with: mise run publish"
