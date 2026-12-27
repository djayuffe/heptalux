#!/bin/bash
# Builds build/heptalux40k, one packed executable of at most 40960 bytes.  ./build40k.sh [run [--window|--mute|--part N]]
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
w=$(mktemp -d build/.40k.XXXXXX); trap 'rm -rf "$w"' EXIT
command -v python3 >/dev/null && python3 tools/make-40k.py
cp intro40k/main.m intro40k/shader.metal "$w/"
(cd "$w" && xxd -i shader.metal > shader.h)
clang -Oz -std=gnu11 -Wall -fobjc-arc -fno-unwind-tables -fno-asynchronous-unwind-tables -mmacosx-version-min=12.0 -Wl,-dead_strip \
    -framework Cocoa -framework Metal -framework QuartzCore -framework AudioToolbox "$w/main.m" -o "$w/h"
strip -x "$w/h"
codesign -f -s - "$w/h"
compression_tool -encode -a lzma -i "$w/h" -o "$w/h.z"
stub='#!/bin/sh
t=$(mktemp -d);tail -c +OFFS "$0"|compression_tool -decode -a lzma >"$t/h";chmod +x "$t/h";"$t/h" "$@";rm -rf "$t";exit'
n=$(printf '%s\n' "$stub" | wc -c | tr -d ' ')                              # OFFS is four characters, so is the number
printf '%s\n' "${stub/OFFS/$(printf '%04d' $((n + 1)))}" > build/heptalux40k
cat "$w/h.z" >> build/heptalux40k
chmod +x build/heptalux40k
size=$(wc -c < build/heptalux40k | tr -d ' ')
echo "build/heptalux40k: $size bytes of 40960" >&2
[ "$size" -le 40960 ] || { echo "too big" >&2; exit 1; }
if [ "${1:-}" = run ]; then shift; rm -rf "$w"; exec build/heptalux40k "$@"; fi
