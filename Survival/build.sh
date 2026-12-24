#!/bin/sh
set -eu
cd "$(dirname "$0")"
bundle="../Spell to Survive.app"
app="$bundle/Contents"
mkdir -p "$app/MacOS"
work=$(mktemp -d)
LC_ALL=C awk -f spellings.awk "${1:-Spellings.csv}" > "$work/Words.swift"
LC_ALL=C awk -v spanish=1 -f spellings.awk SpanishY7.csv >> "$work/Words.swift"
LC_ALL=C awk -v y4=1 -f spellings.awk EnglishY4.csv >> "$work/Words.swift"
mkdir -p "$app/Resources"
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
destination="/Applications/Spell to Survive.app"
ditto "$bundle" "$destination"
echo "Installed $destination"
