#!/bin/bash
# Builds build/Heptalux.app. Needs only the Command Line Tools (xcode-select --install).
#   ./build.sh          build
#   ./build.sh run      build and run (extra arguments go to the demo)
#   ./build.sh test     build, render every scene to selftest/*.png, print GPU timings
#   ./build.sh dev      run windowed on the live Shaders folder; press R to reload
set -euo pipefail
echo "[1/4] Preparing Heptalux build..." >&2
cd "$(dirname "$0")"
APP=build/Heptalux.app
BIN=$APP/Contents/MacOS/heptalux
RES=$APP/Contents/Resources
mkdir -p "$APP/Contents/MacOS" "$RES/Shaders" "$RES/Modules" build/live
# Never let a cancelled cloud download truncate a shader in the installed app.
stage=$(mktemp -d build/.heptalux.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
inputs=(Sources/*.[chm] third_party/hivelytracker/*.[ch] Shaders/*.metal Resources/*.txt Modules/1*)
cloud=$(stat -f '%Sf %N' "${inputs[@]}" | awk '$1 ~ /dataless/ {print substr($0, length($1)+2)}')
if [[ -n "$cloud" ]]; then
    echo "Cloud-only files detected. Waiting for macOS downloads. For offline builds, select Keep Downloaded on the project folder in Finder." >&2
    printf '%s\0' "$cloud" | tr '\n' '\0' | xargs -0 -n 1 -P 8 sh -c '
        echo "Downloading $1" >&2
        cat "$1" >/dev/null
    ' sh
fi
echo "[2/4] Compiling and linking with clang (-O3, LTO)..." >&2
TUNE=""
[ "$(uname -m)" = arm64 ] && TUNE="-mcpu=apple-m1"
clang -O3 -flto $TUNE -std=gnu11 -Wall -mmacosx-version-min=12.0 -fobjc-arc -x objective-c Sources/main.m -x c Sources/Synth.c Sources/Modules.c Sources/Tracker.c Sources/AudioOut.c third_party/hivelytracker/hvl_replay.c third_party/hivelytracker/hvl_tables.c \
    -framework AppKit -framework Metal -framework MetalKit -framework AudioToolbox -framework CoreAudio -framework CoreFoundation -framework QuartzCore -o "$stage/heptalux"
echo "[3/4] Packaging Metal shaders and resources..." >&2
mkdir "$stage/Shaders" "$stage/Modules"
cp Modules/1* "$stage/Modules/"
cp Shaders/*.metal "$stage/Shaders/"
cp Resources/*.txt "$stage/"
cat > "$stage/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Heptalux</string>
<key>CFBundleExecutable</key><string>heptalux</string>
<key>CFBundleIdentifier</key><string>no.djayuffe.heptalux</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>11.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
mv "$stage"/Shaders/*.metal "$RES/Shaders/"
mv "$stage"/Modules/* "$RES/Modules/"
mv "$stage"/*.txt "$RES/"
mv "$stage/Info.plist" "$APP/Contents/"
mv "$stage/heptalux" "$BIN"
rmdir "$stage/Shaders" "$stage/Modules" "$stage"
trap - EXIT
echo "[4/4] Built $APP in ${SECONDS}s" >&2
MODE=${1:-}
if [ $# -gt 0 ]; then shift; fi
case "$MODE" in
    run)  echo "Starting Heptalux $* (loading Metal shaders)..." >&2
          exec "$BIN" "$@" ;;
    test) if command -v python3 >/dev/null; then python3 tools/check-shaders.py; fi
          clang -O2 -std=gnu11 -ISources tools/check-score.c Sources/Synth.c Sources/Modules.c Sources/Tracker.c third_party/hivelytracker/*.c -o build/check-score
          build/check-score
          exec "$BIN" --selftest selftest "$@" ;;
    hdr)  exec "$BIN" --test-hdr "$@" ;;
    dev)  ln -sfn ../../Shaders build/live/Shaders
          ln -sfn ../../Modules build/live/Modules
          ln -sf ../../Resources/*.txt build/live/
          exec "$BIN" --window --resources build/live "$@" ;;
esac
