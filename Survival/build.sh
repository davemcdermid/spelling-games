#!/bin/sh
set -eu
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p build
# Invalidate the previous release until all builds and tests finish.
: > build/ready
words=${1:-}
case "$words" in "") ;; /*) ;; *) words="$PWD/$words" ;; esac
bundle="../Spell to Survive.app"
sh Tools/build-mac.sh "$bundle" "$words"
sh Tools/package-icon.sh
app="$bundle/Contents"
"$app/MacOS/Survival" --test
echo "Updating local Mac debug app..."
sh build-debug.sh "$words"
echo "Building signed iPad release..."
xcodebuild -quiet -project "Spell to Survive.xcodeproj" -scheme "Spell to Survive" \
    -configuration Release -destination "generic/platform=iOS" \
    -derivedDataPath "$PWD/build/iPad" -allowProvisioningUpdates \
    "SURVIVAL_WORDS=$words" build
test -x "build/iPad/Build/Products/Release-iphoneos/Spell to Survive.app/Spell to Survive"
echo ready > build/ready
echo "All builds passed. Run ./deploy.sh to install the Mac and iPad releases."
