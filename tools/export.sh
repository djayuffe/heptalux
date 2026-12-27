#!/bin/bash
# Render complete, isolated tracks. Optional range is inclusive, one-based.
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-Soundtrack}
first=${2:-42}
last=${3:-132}
if ! [[ $first =~ ^[1-9][0-9]*$ && $last =~ ^[1-9][0-9]*$ ]] ||
   ((first > last || last > 133)); then
    echo 'Usage: tools/export.sh [directory [first last]] (1..133)' >&2
    exit 2
fi
command -v ffmpeg >/dev/null
mkdir -p "$out" build
cc -std=gnu11 -w -O3 -ISources tools/track.c Sources/Synth.c Sources/Modules.c Sources/Tracker.c third_party/hivelytracker/*.c -lm -o build/track
build/track list > build/names.tsv
while IFS=$'\t' read -r i title; do
    ((i >= first && i <= last)) || continue
    file=$(printf '%02d-%s.mp3' "$i" "$(echo "$title" | tr ' A-Z' '-a-z')")
    echo "$file"
    build/track "$i" | ffmpeg -v error -nostdin -y -f f32le -ar 48000 -ac 2 -i - \
        -c:a libmp3lame -b:a 320k -id3v2_version 3 -metadata title="$title" \
        -metadata artist="HEPTALUX" -metadata album="HEPTALUX" -metadata track="$i" \
        -f mp3 "$out/$file.tmp"
    mv "$out/$file.tmp" "$out/$file"
done < build/names.tsv
