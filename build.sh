#!/bin/sh
# Builds RevScroll.app into ~/Applications (or the folder given), so it shows in the apps list.
set -eu
cd "$(dirname "$0")"
app="${1:-$HOME/Applications}/RevScroll.app"
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
swiftc -O main.swift -o "$app/Contents/MacOS/RevScroll"
codesign --force --sign - "$app"
echo "built $app"
