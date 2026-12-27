#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

app="build/SYZR.app"
disk_image="build/SYZR.dmg"

if [ ! -d "$app" ]; then
  echo "error: $app is missing; run scripts/bundle.sh first" >&2
  exit 1
fi

staging_directory="$(mktemp -d)"
trap 'rm -rf "$staging_directory"' EXIT
chmod 755 "$staging_directory"

ditto "$app" "$staging_directory/SYZR.app"
ln -s /Applications "$staging_directory/Applications"
hdiutil create -volname SYZR -srcfolder "$staging_directory" -format UDZO -ov "$disk_image"

app_signature="$(codesign -dvv "$app" 2>&1 || true)"
developer_id="$(echo "$app_signature" | sed -n 's/^Authority=\(Developer ID Application.*\)/\1/p')"

if [ -n "$developer_id" ]; then
  codesign --force --timestamp --sign "$developer_id" "$disk_image"
else
  echo "warning: $app has no Developer ID signature; leaving $disk_image unsigned" >&2
fi

echo "$disk_image"
