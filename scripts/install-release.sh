#!/bin/sh
# Install the latest GitHub release, so this Mac runs exactly what everyone downloads.
set -eu

work=$(mktemp -d)
trap 'hdiutil detach -quiet "$work/mnt" 2>/dev/null || true; rm -rf "${work:?}"' EXIT

gh release download --repo max1874/maxbar --pattern '*.dmg' --dir "$work"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$work/mnt" "$work"/*.dmg
pkill -x MaxBar || true
rm -rf /Applications/MaxBar.app
ditto "$work/mnt/MaxBar.app" /Applications/MaxBar.app
open /Applications/MaxBar.app
