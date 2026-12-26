#!/bin/sh
set -eu
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p build
# Invalidate the previous pair until both builds and tests finish.
: > build/ready
words=${1:-Spellings.csv}
case "$words" in /*) ;; *) words="$PWD/$words" ;; esac
bundle="../Spell to Survive.app"
app="$bundle/Contents"
mkdir -p "$app/MacOS"
work=$(mktemp -d)
trap 'rm -f "$work/Words.swift"; rmdir "$work"' EXIT
LC_ALL=C awk -f spellings.awk "$words" > "$work/Words.swift"
LC_ALL=C awk -v spanish=1 -f spellings.awk SpanishY7.csv >> "$work/Words.swift"
LC_ALL=C awk -v y4=1 -f spellings.awk EnglishY4.csv >> "$work/Words.swift"
mkdir -p "$app/Resources"
install -m 644 Woof.wav "$app/Resources/Woof.wav"
install -m 644 ZombieMoan.wav "$app/Resources/ZombieMoan.wav"
sh Tools/package-icon.sh
cat > "$app/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Survival</string>
<key>CFBundleIdentifier</key><string>local.spelltosurvive.game</string>
<key>CFBundleIconFile</key><string>Survive.icns</string>
<key>CFBundleName</key><string>Spell to Survive</string>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
swiftc -O -module-cache-path /tmp/spellcache *.swift iPad/Panel.swift "$work/Words.swift" -o "$app/MacOS/Survival"
"$app/MacOS/Survival" --test
echo "Building signed iPad release..."
xcodebuild -quiet -project "Spell to Survive.xcodeproj" -scheme "Spell to Survive" \
    -configuration Release -destination "generic/platform=iOS" \
    -derivedDataPath "$PWD/build/iPad" -allowProvisioningUpdates \
    "SURVIVAL_WORDS=$words" build
test -x "build/iPad/Build/Products/Release-iphoneos/Spell to Survive.app/Spell to Survive"
echo ready > build/ready
echo "Both apps built. Run ./deploy.sh from Survival to install them."
