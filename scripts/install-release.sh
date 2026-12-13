#!/bin/sh
# Install the latest GitHub release, so this Mac runs exactly what everyone downloads.
set -eu

work=$(mktemp -d)
trap 'hdiutil detach -quiet "$work/mnt" 2>/dev/null || true; rm -rf "${work:?}"' EXIT

gh release download --repo max1874/mira --pattern '*.dmg' --dir "$work"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$work/mnt" "$work"/*.dmg
pkill -x Mira || true
rm -rf /Applications/Mira.app
ditto "$work/mnt/Mira.app" /Applications/Mira.app
open /Applications/Mira.app
