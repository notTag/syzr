#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
. scripts/update-feed.sh

support_url_from_env_file() {
  [ ! -f .env ] || . ./.env
  echo "${SYZR_SUPPORT_URL:-}"
}

app="build/SYZR.app"
support_url="${SYZR_SUPPORT_URL:-$(support_url_from_env_file)}"
architectures="${SYZR_ARCHS:-$(uname -m)}"
version="${SYZR_VERSION:-1.0}"
commit_count="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
build_number="${SYZR_BUILD_NUMBER:-$commit_count}"
feed_url="${SYZR_FEED_URL:-$update_feed_url}"

set --
resource_bundle=""
sparkle_source=""
for architecture in $architectures; do
  triple="$architecture-apple-macosx13.0"
  swift build -c release --product Syzr --triple "$triple"
  binary_directory="$(swift build -c release --triple "$triple" --show-bin-path)"
  set -- "$@" "$binary_directory/Syzr"
  resource_bundle="${resource_bundle:-$binary_directory/Syzr_SyzrCore.bundle}"
  sparkle_source="${sparkle_source:-$binary_directory/Sparkle.framework}"
done

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
cp -R "$resource_bundle" "$app/Contents/Resources/"
cp icon/AppIcon.icns "$app/Contents/Resources/"
lipo -create "$@" -output "$app/Contents/MacOS/Syzr"

sparkle="$app/Contents/Frameworks/Sparkle.framework"
ditto "$sparkle_source" "$sparkle"
rm -rf "$sparkle/XPCServices" "$sparkle/Versions/B/XPCServices"
for architecture in $architectures; do
  lipo "$sparkle/Sparkle" -verify_arch "$architecture"
done

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key><string>com.syzr.app</string>
	<key>CFBundleName</key><string>SYZR</string>
	<key>CFBundleExecutable</key><string>Syzr</string>
	<key>CFBundleIconFile</key><string>AppIcon</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$version</string>
	<key>CFBundleVersion</key><string>$build_number</string>
	<key>LSMinimumSystemVersion</key><string>13.0</string>
	<key>LSUIElement</key><true/>
	<key>SUPublicEDKey</key><string>$update_public_key</string>
	<key>SUEnableAutomaticChecks</key><true/>
</dict>
</plist>
PLIST
plutil -insert SyzrSupportURL -string "$support_url" "$app/Contents/Info.plist"
plutil -insert SUFeedURL -string "$feed_url" "$app/Contents/Info.plist"

first_developer_id_hash() {
  security find-identity -v -p codesigning \
    | awk '/Developer ID Application/ { print $2; exit }'
}

identity="${SYZR_SIGN_IDENTITY:-$(first_developer_id_hash)}"

if [ -z "$identity" ] || [ "$identity" = "-" ]; then
  echo "warning: ad-hoc signing; the Accessibility grant resets on the next build" >&2
  set -- --force --sign -
else
  set -- --force --options runtime --timestamp --sign "$identity"
fi

codesign "$@" "$sparkle/Versions/B/Autoupdate"
codesign "$@" "$sparkle/Versions/B/Updater.app"
codesign "$@" "$sparkle"
codesign "$@" "$app"

codesign --verify --deep --strict "$app"
echo "$app"
