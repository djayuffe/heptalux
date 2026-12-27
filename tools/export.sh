#!/bin/bash
# Render complete, isolated tracks. Optional range is inclusive, one-based.
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-Soundtrack}
first=${2:-42}
last=${3:-127}
if ! [[ $first =~ ^[1-9][0-9]*$ && $last =~ ^[1-9][0-9]*$ ]] ||
   ((first > last || last > 128)); then
    echo 'Usage: tools/export.sh [directory [first last]] (1..128)' >&2
    exit 2
fi
command -v ffmpeg >/dev/null
mkdir -p "$out" build
cc -std=gnu11 -w -O3 -ISources tools/track.c Sources/Synth.c Sources/Modules.c Sources/Tracker.c third_party/hivelytracker/*.c -lm -o build/track
titles=()
while IFS= read -r name; do titles+=("$name"); done < <(
    sed -n '/static NSString \*const kNames/,/};/p' Sources/main.m |
    grep -o '@"[^"]*"' | cut -d '"' -f 2)
[[ ${#titles[@]} == 128 ]] || { echo "Check scene titles" >&2; exit 1; }
for ((i=first; i<=last; i++)); do
    title=${titles[i-1]}
    file=$(printf '%02d-%s.mp3' "$i" "$(echo "$title" | tr ' A-Z' '-a-z')")
    echo "$file"
    build/track "$i" | ffmpeg -v error -nostdin -y -f f32le -ar 48000 -ac 2 -i - \
        -c:a libmp3lame -b:a 320k -id3v2_version 3 -metadata title="$title" \
        -metadata artist="HEPTALUX" -metadata album="HEPTALUX 10" -metadata track="$i/128" \
        -f mp3 "$out/$file.tmp"
    mv "$out/$file.tmp" "$out/$file"
done
