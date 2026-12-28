#!/bin/sh
set -eu

cd "$(dirname "$0")/../icon"

working_directory="$(mktemp -d)"
trap 'rm -rf "$working_directory"' EXIT
iconset="$working_directory/AppIcon.iconset"
mkdir "$iconset"

render() {
  source_svg="$1"
  pixels="$2"
  name="$3"
  sips -s format png -z "$pixels" "$pixels" "$source_svg" --out "$iconset/$name.png" >/dev/null
}

render app-icon-16.svg 16 icon_16x16
render app-icon-32.svg 32 icon_16x16@2x
render app-icon-32.svg 32 icon_32x32
render app-icon-master.svg 64 icon_32x32@2x
render app-icon-master.svg 128 icon_128x128
render app-icon-master.svg 256 icon_128x128@2x
render app-icon-master.svg 256 icon_256x256
render app-icon-master.svg 512 icon_256x256@2x
render app-icon-master.svg 512 icon_512x512
render app-icon-master.svg 1024 icon_512x512@2x

iconutil -c icns "$iconset" -o AppIcon.icns
echo "icon/AppIcon.icns"
