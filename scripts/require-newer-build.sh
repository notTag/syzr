#!/bin/sh
set -eu

fail() {
  echo "error: $1" >&2
  exit 1
}

cd "$(dirname "$0")/.."
. scripts/update-feed.sh

feed_url="${1:-$update_feed_url}"
build_number="$(git rev-list --count HEAD)"

feed="$(mktemp)"
trap 'rm -f "$feed"' EXIT
http_status="$(curl --silent --show-error --location --max-time 30 --output "$feed" --write-out '%{http_code}' "$feed_url")" \
  || fail "could not fetch $feed_url to compare build numbers"

case "$http_status" in
  200) ;;
  404)
    echo "No update feed published yet; build $build_number is the first"
    exit 0
    ;;
  *) fail "$feed_url returned HTTP $http_status" ;;
esac

is_empty_feed() {
  has_channel_without_items="boolean(/rss/channel) and not(//*[local-name()='item'])"
  [ "$(xmllint --xpath "$has_channel_without_items" "$1" 2>/dev/null)" = "true" ]
}

if is_empty_feed "$feed"; then
  echo "Update feed has no releases yet; build $build_number is the first"
  exit 0
fi

published_build="$(newest_build_in_feed "$feed")"
[ -n "$published_build" ] || fail "no build number found in $feed_url"
[ "$build_number" -gt "$published_build" ] \
  || fail "build $build_number is not newer than published build $published_build; installed apps would ignore it"

echo "Build $build_number is newer than published build $published_build"
