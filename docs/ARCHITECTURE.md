# HEPTALUX architecture

HEPTALUX is a native macOS application. The host in `Sources/main.m` creates
the window, loads and compiles the Metal shaders, drives the frame graph and
handles input. The live show contains 85 numbered scenes; the scene table,
`hx_show` (which effect stands where) and timing are shared with the synthesizer through `Sources/Synth.h`.

## Frame and audio flow

`Sources/Synth.c` produces the soundtrack and synchronization data.
`Sources/AudioOut.c` handles CoreAudio output, device changes and the
latency-corrected clock. The renderer uses that timing for scene transitions
and visual parameters. The separate files in `Soundtrack/` are exports and are
not loaded by the application.

The Metal renderer combines scene-specific rendering and, where needed,
persistent compute simulations with bloom and a final display pass. A GPU
histogram informs highlight handling. On supported displays the output can use
extended dynamic range; H switches between HDR and SDR. Resolution and the
number of spatial/temporal samples adjust to the frame budget.

## Source map

- `Sources/`: application host, synthesis, audio output and shared data.
- `Shaders/00_Common.metal`: shared shader types and helpers.
- `Sources/Modules.c`: renders the AHX modules of scenes 73, 74, 76 and 78 once at start and keeps every voice state for the shaders.
- `Modules/`, `third_party/hivelytracker/`: the modules and their replayer.
- `Shaders/`: scene, compute and post-processing shaders.
- `Resources/`: editable scroller and greeting text.
- `build.sh`: builds the app bundle and offers run, live-shader and test modes.
- `docs/STUDIES.md` and `docs/IDEAS.md`: scene research and design notes.

## Diagnostics

Run `./build.sh run --list-devices` or `./build.sh run --display` to inspect
available audio devices or displays. `./build.sh test` checks the score and
renders scene screenshots with GPU timings to `selftest/`. `./build.sh dev`
loads shaders from the working tree and R reloads them. Performance depends on
the GPU, display, scene, resolution and current quality settings.
