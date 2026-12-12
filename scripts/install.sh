#!/bin/sh
# Build MaxBar.app, sign it with the Developer ID identity, install it to /Applications and relaunch it.
set -eu

project_dir=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
app="$project_dir/build/MaxBar.app"
installed=/Applications/MaxBar.app

cd "$project_dir"
swift build -c release --product MaxBar

rm -rf "$project_dir/build/MaxBar.app"
mkdir -p "$app/Contents/MacOS"
cp .build/release/MaxBar "$app/Contents/MacOS/MaxBar"
cp Resources/Info.plist "$app/Contents/Info.plist"
codesign --force --options runtime --timestamp=none --sign "Developer ID Application" "$app"

pkill -x MaxBar || true
rm -rf /Applications/MaxBar.app
cp -R "$app" "$installed"
open "$installed"
echo "$installed"
