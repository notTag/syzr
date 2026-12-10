#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

developer_dir="$(xcode-select -p)"
case "$developer_dir" in
  */CommandLineTools)
    frameworks="$developer_dir/Library/Developer/Frameworks"
    libraries="$developer_dir/Library/Developer/usr/lib"
    exec swift test \
      -Xswiftc -F -Xswiftc "$frameworks" \
      -Xlinker -F -Xlinker "$frameworks" \
      -Xlinker -rpath -Xlinker "$frameworks" \
      -Xlinker -rpath -Xlinker "$libraries" \
      "$@"
    ;;
  *)
    exec swift test "$@"
    ;;
esac
