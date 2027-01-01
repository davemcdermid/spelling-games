#!/bin/sh
set -eu
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
bundle="../Spell to Survive Debug.app"
sh Tools/build-mac.sh "$bundle" "${1:-}" debug
icon="../Spell to Survive.app/Contents/Resources/Survive.icns"
if test -s "$icon"; then
    install -m 644 "$icon" "$bundle/Contents/Resources/Survive.icns"
else
    sh Tools/package-icon.sh "$bundle"
fi
"$bundle/Contents/MacOS/Survival" --test
echo "Built $bundle locally."
