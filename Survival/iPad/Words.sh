#!/bin/sh
set -eu
cd "$SRCROOT"
export LC_ALL=C
awk -f spellings.awk "${SCRIPT_INPUT_FILE_1:-Spellings.csv}" > "$SCRIPT_OUTPUT_FILE_0"
awk -v spanish=1 -f spellings.awk SpanishY7.csv >> "$SCRIPT_OUTPUT_FILE_0"
awk -v y4=1 -f spellings.awk EnglishY4.csv >> "$SCRIPT_OUTPUT_FILE_0"
