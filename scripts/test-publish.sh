#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

workspace="$(mktemp -d)"
trap 'rm -rf "$workspace"' EXIT

fail() {
  echo "FAIL: $1" >&2
  exit 1
}

fake_commands="$workspace/bin"
release_assets="$workspace/releases"
deploy_marker="$workspace/deployed"
site="$workspace/project/build/downloads"
mkdir -p "$fake_commands" "$release_assets/v1.1.0" "$release_assets/v1.2.0" \
  "$workspace/project" "$workspace/SYZR.app/Contents"
cp -R scripts "$workspace/project/scripts"

plutil -create xml1 "$workspace/SYZR.app/Contents/Info.plist"
ditto -c -k --keepParent "$workspace/SYZR.app" "$release_assets/v1.1.0/SYZR-1.1.0.zip"
cp "$release_assets/v1.1.0/SYZR-1.1.0.zip" "$release_assets/v1.2.0/SYZR-1.2.0.zip"

cat > "$fake_commands/gh" <<FAKE
#!/bin/sh
case "\$2" in
  list) printf 'v1.2.0\nv1.1.0\n' ;;
  view) echo v1.2.0 ;;
  download)
    for destination in "\$@"; do :; done
    cp "$release_assets/\$3"/* "\$destination"
    ;;
esac
FAKE
cat > "$fake_commands/npx" <<FAKE
#!/bin/sh
touch "$deploy_marker"
FAKE
chmod +x "$fake_commands/gh" "$fake_commands/npx"

publish() {
  PATH="$fake_commands:$PATH" "$workspace/project/scripts/publish-cf.sh" >"$workspace/log" 2>&1
}

! publish || fail "publishing a newest release without a DMG should fail"
grep -q 'has no SYZR-1.2.0.dmg' "$workspace/log" || fail "the missing DMG should be named"
[ ! -e "$deploy_marker" ] || fail "a release without a DMG should not be deployed"

echo "disk image" > "$release_assets/v1.2.0/SYZR-1.2.0.dmg"
publish || fail "publishing a newest release with a DMG should pass"
[ -e "$deploy_marker" ] || fail "a release with a DMG should be deployed"
[ "$(cat "$site/_redirects")" = "/latest /SYZR-1.2.0.dmg 302" ] || fail "/latest should redirect to the newest DMG"
for asset in SYZR-1.1.0.zip SYZR-1.2.0.zip SYZR-1.2.0.dmg appcast.xml; do
  [ -f "$site/$asset" ] || fail "$asset should be published"
done
! grep -q '\.dmg' "$site/appcast.xml" || fail "the update feed should not list a DMG"

echo "Publish script passed"
