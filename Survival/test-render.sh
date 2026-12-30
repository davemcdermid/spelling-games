#!/bin/sh
set -eu
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
# Keep the rendering test independent of the signed iPad build and build/ready.
python3 - <<'PY'
from pathlib import Path
import re
import subprocess
import tempfile

with tempfile.TemporaryDirectory(prefix="survival-render-") as work:
    bundle = Path(work).resolve() / "Spell to Survive.app"
    print("Building the Mac rendering test...", flush=True)
    subprocess.run(["sh", "Tools/build-mac.sh", bundle], check=True)
    executable = bundle / "Contents/MacOS/Survival"
    try:
        test = subprocess.run([executable, "--smoke"], stdout=subprocess.PIPE,
                              text=True, timeout=120)
    except subprocess.TimeoutExpired:
        raise SystemExit("Metal rendering test timed out after 120 seconds")
    print(test.stdout, end="")
    if test.returncode:
        raise SystemExit(f"Metal rendering test failed (status {test.returncode})")
    if not re.search(r"Completed Metal frames [1-9][0-9]* samples per pixel", test.stdout):
        raise SystemExit("Rendering stopped before the final frame check")
PY
