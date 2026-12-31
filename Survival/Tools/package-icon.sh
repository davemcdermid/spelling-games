#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
bundle=${1:-"../Spell to Survive.app"}
work=$(mktemp -d)
icons="$work/Survive.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Whimsical.png --out "$icons/icon_${size}x${size}.png" >/dev/null
    double=$((size*2))
    sips -z "$double" "$double" Whimsical.png --out "$icons/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$work/Survive.icns"
iconutil -c iconset "$work/Survive.icns" -o "$work/check.iconset"
test -s "$work/check.iconset/icon_512x512@2x.png"
cp "$work/Survive.icns" "$bundle/Contents/Resources/Survive.icns"
touch "$bundle"
