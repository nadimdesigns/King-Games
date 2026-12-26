#!/usr/bin/env bash
# Copies the assets every Olimpin app shares (fonts, sounds) from the hub's assets/ into apps/<name>/assets/.
# They are build inputs, not sources: apps/*/assets/{fonts,sfx} are git-ignored. Run before building (ship.sh does).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
for app in "$@"; do
  dest="$root/apps/$app/assets"
  mkdir -p "$dest"
  rm -rf "$dest/fonts" "$dest/sfx"
  cp -r "$root/assets/fonts" "$dest/fonts"
  cp -r "$root/assets/sfx" "$dest/sfx"
  echo "assets synced into apps/$app"
done
