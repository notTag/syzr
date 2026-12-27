#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

workspace="$(mktemp -d)"
server_pid=""
clean_up() {
  [ -z "$server_pid" ] || kill "$server_pid" 2>/dev/null || true
  rm -rf "$workspace"
}
trap clean_up EXIT

expect_pass() {
  description="$1"
  shift
  "$@" >/dev/null 2>&1 || { echo "FAIL: $description should pass" >&2; exit 1; }
}

expect_failure() {
  description="$1"
  shift
  ! "$@" >/dev/null 2>&1 || { echo "FAIL: $description should fail" >&2; exit 1; }
}

mkdir -p "$workspace/keyless" "$workspace/no-zips" "$workspace/unreadable" "$workspace/SYZR.app/Contents"
plutil -create xml1 "$workspace/SYZR.app/Contents/Info.plist"
ditto -c -k --keepParent "$workspace/SYZR.app" "$workspace/keyless/SYZR-1.1.0.zip"
echo "not a zip" > "$workspace/unreadable/SYZR-1.1.0.zip"

expect_pass "a folder of releases without Sparkle" scripts/generate-feed.sh "$workspace/keyless" 1.1.0
expect_failure "a folder without zips" scripts/generate-feed.sh "$workspace/no-zips" 1.1.0
expect_failure "an unreadable zip" scripts/generate-feed.sh "$workspace/unreadable" 1.1.0

served="$workspace/keyless"
echo "<html><body>Not a feed</body></html>" > "$served/page.xml"
echo "<rss><channel><item><title>No build</title></item></channel></rss>" > "$served/no-build.xml"

port="${SYZR_TEST_PORT:-8767}"
python3 -m http.server "$port" --bind 127.0.0.1 --directory "$served" >/dev/null 2>&1 &
server_pid=$!
site="http://127.0.0.1:$port"
curl --silent --retry 10 --retry-connrefused --retry-delay 1 --output /dev/null "$site/appcast.xml"

expect_pass "a release over an empty feed" scripts/require-newer-build.sh "$site/appcast.xml"
expect_pass "a release over a missing feed" scripts/require-newer-build.sh "$site/missing.xml"
expect_failure "a release over an HTML page" scripts/require-newer-build.sh "$site/page.xml"
expect_failure "a release over items without a build number" scripts/require-newer-build.sh "$site/no-build.xml"

echo "Update feed scripts passed"
