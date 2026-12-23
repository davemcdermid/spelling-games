#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="../Spell to Survive.app/Contents"
mkdir -p "$app/MacOS"
work=$(mktemp -d)
LC_ALL=C awk -f spellings.awk "${1:-Spellings.csv}" > "$work/Words.swift"
mkdir -p "$app/Resources"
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
swiftc -O -module-cache-path /tmp/spellcache *.swift "$work/Words.swift" -o "$app/MacOS/Survival"
"$app/MacOS/Survival" --test
