#!/bin/bash
# Builds build/Heptalux.app. Needs only the Command Line Tools (xcode-select --install).
#   ./build.sh          build
#   ./build.sh run      build and run (extra arguments go to the demo)
#   ./build.sh test     build, render every scene to selftest/*.png, print GPU timings
#   ./build.sh dev      run windowed on the live Shaders folder; press R to reload
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Heptalux.app
BIN=$APP/Contents/MacOS/heptalux
RES=$APP/Contents/Resources
mkdir -p "$APP/Contents/MacOS" "$RES/Shaders" build/live
TUNE=""
[ "$(uname -m)" = arm64 ] && TUNE="-mcpu=apple-m1"
clang -O3 -flto $TUNE -std=gnu11 -Wall -mmacosx-version-min=12.0 -fobjc-arc -x objective-c Sources/main.m -x c Sources/Synth.c Sources/Modules.c Sources/AudioOut.c third_party/hivelytracker/hvl_replay.c third_party/hivelytracker/hvl_tables.c \
    -framework AppKit -framework Metal -framework MetalKit -framework AudioToolbox -framework CoreAudio -framework CoreFoundation -framework QuartzCore -o "$BIN"
cp Shaders/*.metal "$RES/Shaders/"
cp Resources/*.txt "$RES/"
cat > "$APP/Contents/Info.plist" <<'P'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Heptalux</string>
<key>CFBundleExecutable</key><string>heptalux</string>
<key>CFBundleIdentifier</key><string>no.djayuffe.heptalux</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>10.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
P
echo "built $APP"
MODE=${1:-}
if [ $# -gt 0 ]; then shift; fi
case "$MODE" in
    run)  exec "$BIN" "$@" ;;
    test) if command -v python3 >/dev/null; then python3 tools/check-shaders.py; fi
          clang -O2 -std=gnu11 -ISources tools/check-score.c Sources/Synth.c Sources/Modules.c third_party/hivelytracker/*.c -o build/check-score
          build/check-score
          exec "$BIN" --selftest selftest "$@" ;;
    hdr)  exec "$BIN" --test-hdr "$@" ;;
    dev)  ln -sfn ../../Shaders build/live/Shaders
          ln -sf ../../Resources/*.txt build/live/
          exec "$BIN" --window --resources build/live "$@" ;;
esac
