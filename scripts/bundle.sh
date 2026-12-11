#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
swift build -c release --product Syzr

app="build/SYZR.app"
version="${SYZR_VERSION:-1.0}"
build_number="$(git rev-list --count HEAD)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Syzr" "$app/Contents/MacOS/Syzr"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>CFBundleIdentifier</key><string>com.syzr.app</string>
	<key>CFBundleName</key><string>SYZR</string>
	<key>CFBundleExecutable</key><string>Syzr</string>
	<key>CFBundlePackageType</key><string>APPL</string>
	<key>CFBundleShortVersionString</key><string>$version</string>
	<key>CFBundleVersion</key><string>$build_number</string>
	<key>LSMinimumSystemVersion</key><string>13.0</string>
	<key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

first_developer_id() {
  security find-identity -v -p codesigning \
    | awk -F'"' '/Developer ID Application/ { print $2; exit }'
}

identity="${SYZR_SIGN_IDENTITY:-$(first_developer_id)}"

if [ -z "$identity" ] || [ "$identity" = "-" ]; then
  echo "warning: ad-hoc signing; the Accessibility grant resets on the next build" >&2
  codesign --force --sign - "$app"
else
  codesign --force --options runtime --timestamp --sign "$identity" "$app"
fi

codesign --verify --strict "$app"
echo "$app"
