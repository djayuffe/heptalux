#!/bin/bash
# The music as MIDI and tracker modules. Optional range is inclusive, one-based.
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-Scores}
mkdir -p "$out/MIDI" "$out/XM" "$out/Original" build
sed -n '/static NSString \*const kNames/,/};/p' Sources/main.m | grep -o '@"[^"]*"' | cut -d '"' -f 2 > build/names.txt
cc -std=gnu11 -w -O2 -ISources tools/export-scores.c Sources/Modules.c Sources/Tracker.c third_party/hivelytracker/*.c -lm -lpthread -o build/export-scores
build/export-scores "$out" build/names.txt "${2:-1}" "${3:-133}"
cp Modules/* "$out/Original/"
echo "$out: $(ls "$out/MIDI" | wc -l | tr -d ' ') MIDI, $(ls "$out/XM" | wc -l | tr -d ' ') XM, $(ls "$out/Original" | wc -l | tr -d ' ') original modules"
