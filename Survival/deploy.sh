#!/bin/sh
set -eu
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mac="../Spell to Survive.app"
ipad="build/iPad/Build/Products/Release-iphoneos/Spell to Survive.app"
destination="/Applications/Spell to Survive.app"
if ! test -s build/ready || ! test -x "$mac/Contents/MacOS/Survival" || ! test -x "$ipad/Spell to Survive"; then
    echo "Missing or incomplete builds. Run ./build.sh first." >&2
    exit 1
fi
device=${1:-${IPAD:-}}
if [ -z "$device" ]; then
    devices=$(mktemp)
    trap 'rm -f "$devices"' EXIT
    xcrun devicectl list devices --json-output "$devices" >/dev/null
    device=$(python3 - "$devices" <<'PY'
import json, sys
with open(sys.argv[1]) as f:
    devices = json.load(f)["result"]["devices"]
ipads = []
for d in devices:
    hw = d["hardwareProperties"]
    if (hw.get("deviceType") == "iPad" and hw.get("reality") == "physical"
            and d["connectionProperties"].get("pairingState") == "paired"):
        ipads.append(hw.get("udid") or d["identifier"])
if len(ipads) != 1:
    sys.exit("Connect one paired iPad or specify ./deploy.sh <iPad-UDID>")
print(ipads[0])
PY
    )
fi
ditto "$mac" "$destination"
cmp "$mac/Contents/MacOS/Survival" "$destination/Contents/MacOS/Survival"
echo "Installed $destination"
xcrun devicectl device install app --device "$device" "$ipad"
