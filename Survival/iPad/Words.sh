#!/bin/sh
set -eu
cd "$SRCROOT"
python3 Tools/words.py "Word Lists" "${SURVIVAL_WORDS:-}" > "$SCRIPT_OUTPUT_FILE_0"
