#!/bin/sh
set -eu
cd "$(dirname "$0")"
mkdir -p "Fox Quest.app/Contents/MacOS"
resources="Fox Quest.app/Contents/Resources"
mkdir -p "$resources"
work=$(mktemp -d)
SRCROOT="$PWD" SCRIPT_OUTPUT_FILE_0="$work/Spellings.swift" sh iPad/Words.sh
mkdir "$work/FoxQuest.iconset"
swiftc -module-cache-path /tmp/spellcache Icon.swift -o "$work/drawIcon"
"$work/drawIcon" "$work/FoxQuest.iconset"
iconutil -c icns "$work/FoxQuest.iconset" -o "$resources/FoxQuest.icns"
cp "$work/FoxQuest.iconset/icon_128x128@2x.png" Icon.png
cat >"Fox Quest.app/Contents/Info.plist" <<PLIST
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>FoxQuest</string>
<key>CFBundleIdentifier</key><string>local.foxquest.spelling</string>
<key>CFBundleName</key><string>Fox Quest</string>
<key>CFBundleIconFile</key><string>FoxQuest.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
</dict></plist>
PLIST
swiftc -module-cache-path /tmp/spellcache World.swift main.swift "$work/Spellings.swift" -o "Fox Quest.app/Contents/MacOS/FoxQuest"
