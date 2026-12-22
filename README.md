# HEPTALUX

Seven beat-synced Metal effects with a synthesised soundtrack. 3:35, loops. No assets, no dependencies.

    ./build.sh run      # build and run full screen
    ./build.sh test     # render each scene to selftest/*.png with GPU timings
    ./build.sh dev      # windowed on the live Shaders folder, R reloads

Needs macOS 12+ and the Command Line Tools. Shaders are compiled at launch, so full Xcode is not required.

| # | Scene | What it is |
|---|---|---|
| 1 | Raster Horizon | Copper bars as an accretion disc and a ring scroller, bent by integrated Schwarzschild light paths |
| 2 | Ferro Heart | Raymarched ferrofluid, spikes on a spherical Fibonacci lattice, thin-film colour, liquid mirror floor |
| 3 | Hopf Loom | 1.5 M sparks on Hopf fibres, rotated in 4D, stereographic projection, bokeh |
| 4 | Mycelium | 1 M slime-mould agents in three rival species (compute), lit as embossed metal |
| 5 | Prism Engine | Morphing gem traced at 11 wavelengths with up to 5 internal bounces |
| 6 | Curved City | {7,3} hyperbolic tiling, Moebius flight, picture plane bent between disc and band model |
| 7 | Glass Reef | Endless Apollonian fractal lit by pulses running through its folds |

Post: 6-level HDR bloom, chromatic aberration, ACES fit, grain, CRT-collapse cuts.
Sound: `Sources/Synth.c`, 125 BPM: PWM lead, 50 Hz chord arpeggio, filtered bass, drums, ping-pong echo.

**Keys** 1-7 scene, left/right step, L loop scene, Space pause, F full screen, M mute, R reload shaders, Esc quit. Drag to orbit, double-click to recentre.

**Options** `--scene N --loop --window --mute --fps N --resources DIR --selftest DIR`

Scroller text: `Resources/scroller.txt` (A-Z, 0-9, punctuation). Resolution scales between 40 and 100 % to hold the frame rate.
