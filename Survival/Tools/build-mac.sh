#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
bundle=${1:?Missing output bundle}
words=${2:-}
name="Spell to Survive"
identifier=local.spelltosurvive.game
if [ "${3:-}" = debug ]; then
    name="$name Debug"
    identifier="$identifier.debug"
    set -- -D SURVIVAL_DEBUG -g
else
    set --
fi
app="$bundle/Contents"
mkdir -p "$app/MacOS"
work=$(mktemp -d)
trap 'rm -f "$work/Words.swift"; rmdir "$work"' EXIT
python3 Tools/words.py "Word Lists" "$words" > "$work/Words.swift"
mkdir -p "$app/Resources"
install -m 644 Woof.wav "$app/Resources/Woof.wav"
install -m 644 ZombieMoan.wav "$app/Resources/ZombieMoan.wav"

cat > "$app/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>LSApplicationCategoryType</key><string>public.app-category.games</string>
    <key>LSSupportsGameMode</key><true/>
    <key>GCSupportsGameMode</key><true/>
    <key>NSLocalNetworkUsageDescription</key><string>Find and play with teammates on this local network.</string>
<key>NSBonjourServices</key><array><string>_spellcoop7._tcp</string></array>
<key>CFBundleExecutable</key><string>Survival</string>
<key>CFBundleIdentifier</key><string>$identifier</string>
<key>CFBundleIconFile</key><string>Survive.icns</string>
<key>CFBundleName</key><string>$name</string>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
swiftc "$@" -O -j 8 -module-cache-path /tmp/spellcache *.swift iPad/Panel.swift "$work/Words.swift" -o "$app/MacOS/Survival"
