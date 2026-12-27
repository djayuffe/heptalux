# HEPTALUX

133 beat-synced Metal effects, 110 synth scores, thirteen AHX modules and ten modules in ten original tracker formats. The 81-minute, 42-second show loops. All music and graphics are generated live.

[Soundtrack](Soundtrack/) · [Architecture](docs/ARCHITECTURE.md) · [Scene math](docs/STUDIES.md) · [Changelog](CHANGELOG.md)

![Scenes 1-133](docs/preview.jpg)

## Getting started

Clone the repository, build the application, and start it:

```sh
git clone https://github.com/djayuffe/heptalux.git
cd heptalux
./build.sh
open build/Heptalux.app
```

Alternatively, the build script can launch the app directly:

```sh
    ./build.sh run      # build and run full screen
    ./build.sh test     # render each scene to selftest/*.png with GPU timings
    ./build.sh run --scene 98 --window   # start the ten prints
    ./build.sh run --scene 108 --window  # start the ten forces
    ./build.sh run --scene 118 --window  # start the ten tracker files
    ./build.sh run --module ~/Music/song.xm   # play your own module
    ./build.sh hdr      # test the new scenes at 1x, 2x, 4x and 8x headroom
    ./build.sh dev      # windowed on the live Shaders folder, R reloads
```

Requires macOS 12 or later, a Metal-capable GPU, and Apple's Command Line Tools
(`xcode-select --install`). Shaders compile at launch; full Xcode is not required.
The app uses CoreAudio for output and can run muted with `./build.sh run --mute`.
The full GPU self-test can take time and writes images to `selftest/`.

The show contains flashing imagery and rapidly changing scenes.

| # | Scene | Picture | Tune |
|---|---|---|---|
| 1 | Raster Horizon | Copper bars as an accretion disc, ring scroller, integrated Schwarzschild light paths | 110, C minor, half-time space synth |
| 2 | Ferro Heart | Raymarched ferrofluid, thin-film colour, kick rings in the mirror pool | 128, E phrygian, industrial |
| 3 | Hopf Loom | 1.5 M sparks on Hopf fibres, rotated in 4D | 92, D lydian, floating bells |
| 4 | Mycelium | 1 M slime-mould agents in three rival species | 120, G minor, acid |
| 5 | Prism Engine | Gem traced at 11 wavelengths | 132, F# minor, trance |
| 6 | Curved City | {7,3} hyperbolic tiling | 140 in 7/4, A minor, chip |
| 7 | Glass Reef | Apollonian fractal lit by beats leaving the camera | 84, B flat minor, dub |
| 8 | Singing Sand | 600 000 grains on a Chladni plate, the chord picks the figure | 104, D dorian, marimba |
| 9 | Ink Storm | Incompressible fluid stirred by the drums | 174, F minor, liquid drum and bass |
| 10 | 120-Cell | The 4D dodecahedron, by H4 mirror folding | 120 in 5/4, B minor, clockwork |
| 11 | Nordlys | Aurora over a winter fjord | 76, E minor, pads and a whistle |
| 12 | Beat Tunnel | The last three seconds of the score as walls | 140, A minor, everything |
| 13 | Biolume | Jelly cut from morphing minimal surfaces, lit from its core by the kick | 98, E flat, underwater deep house |
| 14 | Strange Weather | 1 M points of silk folded six times through Pickover's map | 138 in 3/4, G# minor, restless waltz |
| 15 | Solar Forge | Boiling star, plasma loops, every kick a shock front in the corona | 90, F# phrygian, heavy |
| 16 | Fivefold Sea | Quasicrystal ocean, five, seven or nine wave directions | 100 in 5/4, D, gongs |
| 17 | Poles and Zeros | Phase portrait of a dancing rational function | 126, C# minor, electro |
| 18 | Turing Skin | Gray-Scott reaction-diffusion embossed on a torus, the chord picks the species | 112, G minor, organic breakbeat |
| 19 | Laser Hall | 42 beams in fog and a mirror ball, fully analytic | 140, E minor, trance |
| 20 | Infinite Clock | Droste-spiral clockwork that ticks on the beat | 120, A minor, music box |
| 21 | Other Side | Flight through an Ellis wormhole into another universe | 72, F minor, ambient |
| 22 | Soap Opera | Bubbles with computed thin-film interference | 108 in 3/4, B flat, waltz |
| 23 | Midnight | Fireworks fired by the score, 480 000 sparks over black water | 128, D major, anthem |
| 24 | Knotted Light | Exact knotted solutions of Maxwell's equations; the field lines themselves, traced on the GPU | 116 in 6/4, E flat minor, interlocking voices |
| 25 | Quantum Scroller | The scroll text is a potential wall in a live Schroedinger equation; drums fire electron packets at it | 118, D minor, glitch |
| 26 | Magic Window | Words written only by light refracted through a clear pane that is re-ground every bar | 92, A flat, one word a bar |
| 27 | Living Liquid | Active nematic turbulence with half-turn defects that are born, race and annihilate | 136, F# minor, broken techno |
| 28 | Time Mirror | Words dissolve into waves in liquid metal, then the wave equation runs backwards and the noise becomes the next word | 100, D dorian, palindromes |
| 29 | Two Truths | 655 360 sparks that spell one word from the front, another from the side, and nothing from anywhere else | 110, E minor / G major |
| 30 | Chimera | 147 456 coupled mirrors under one rule: part falls into step, part never does | 132, B minor, on and off the grid |
| 31 | Melting Point | Random melting of a crystal of 96 cubes a side; the frozen rim settles on the arctic curve | 84, C minor, cracking ice |
| 32 | Concrete | A city of cubes blown apart and put back every eight beats, in the farbrausch spirit | 134, G minor, filtered techno |
| 33 | Operators | A 64k-style operator graph builds its texture live, one operator every two beats | 128, F minor, chip |
| 34 | Solar Storm | A Sun run by a plasma solver: tubes of twisted field rise, flares and mass ejections follow; seen through nine instruments, a cut every two bars | 126, C sharp minor, slow giant over a fast floor |
| 35 | Garden of Hours | Time tied in a knot: every flower lives one year of twelve beats, and what date it is depends on where it stands around the thread | 104 in 3/4, F major, music box |
| 36 | Do Not Look | A coral that grows only where no camera ray reaches it; what is seen turns to stone and crumbles, and the eye blinks every eight beats | 112, E minor, a held breath |
| 37 | One Bit | 62 216 atoms explode and fall back into an hourglass, exactly; then one atom is moved by one unit in the last place | 120, A minor, turns with time |
| 38 | Three Lamps | Red gives way to blue, blue to green, green to red: where all three lamps reach, the light can never agree | 116, C minor, three voices |
| 39 | Light in the Wind | Light that is carried by the air, and a drain it cannot climb out of | 108, F sharp minor, wide and slow |
| 40 | Tails of Tomorrow | Comets that drag their future ahead of them; every beat makes all of it wrong | 124, D minor, the kick rewrites the picture |
| 41 | One Way Light | A sign whose light runs one way round every letter, past corners, holes and bites | 122, G minor, a round |
| 42 | Missing Drum | The rests in a five-beat rhythm become brass membranes | 105 in 5/4, D minor, displaced kicks |
| 43 | Borrowed North | Wings return from a lap of the globe with a new heading | 114 in 3/4, A major, bell waltz |
| 44 | Third Shore | Two tides disagree about which land exists | 80, B minor, tidal dub |
| 45 | After the Undo | Four opposed shears leave a folded silk print | 168, E minor, breakbeat |
| 46 | Wild Type | The negative space of each letter contains another alphabet | 136, C sharp minor, seven-note chip phrase |
| 47 | Second Rain | Drops leave at different instants to land together on a beat | 111, G minor, glides over plucks |
| 48 | Quorum | The fourth arrival from seven transmitters owns each pixel | 147 in 7/4, F sharp minor, acid in 3+2+2 |
| 49 | Near Miss | A string turns ninety degrees as two discs touch | 118 in 6/4, D major, harp and bells |
| 50 | Buried Bells | Three instruments send pulses through 23 stacked plates | 87, E flat minor, low bells |
| 51 | Three Endings | Three cube roots trade places with every revolution | 129, A minor, three variations in 24 beats |
| 52 | Type Foundry | A word a bar in solid type; the kick drops the letters in, the snare knocks one out of line | 126, A minor, filter house |
| 53 | Speaker Wall | Big cones play the kick, small ones the hats and snare, each delayed by its distance | 130, F minor, big-room electro |
| 54 | Trench Run | Low flight through a trench of machinery; a bulkhead on every second beat, kicks race down the rails | 140, D minor, acid chase |
| 55 | In Mesh | An endless plane of gears that all truly mesh, two directions, one tooth a beat | 120, C minor, mechanical |
| 56 | Domino Day | Ten rings of dominoes; every tilt comes from the solved contact chain | 124, G major, piano-stab house |
| 57 | Cable Salad | Flight through twisted cable; each strand carries one drum of the tune as light | 122, B minor, minimal |
| 58 | Robot Chorus | A hall of robot arms dancing in canon, claws clap on the snare | 116, E minor, stiff electro |
| 59 | Rubber | Balls bouncing in eighths, quarters, halves and whole notes, each landing on its beat | 128, F major, off-beat bass |
| 60 | One Sheet | A printed sheet in the Miura fold; panels never bend or stretch | 118, E flat major, jazzy house |
| 61 | One Seed | One twig, mirrored into itself nine times; blossoms open on the snare | 122, D major, builds to the end |
| 62 | Nave | An endless cathedral; stained glass, light shafts and floor colours are one projection, lit bay by bay by the kick | 88, D minor, organ |
| 63 | Monoliths | Stones tall as mountains rise from a mirror sea; every kick leaves as a ring | 100, C minor, half-time |
| 64 | Leviathan | A vast armoured creature swims over the clouds, its heartbeat runs from head to tail | 84, F sharp minor, slow heart |
| 65 | Babel | A forest of towers wound by one ramp; light runs up the spiral | 132, E minor, endless climb |
| 66 | Ink Mountain | A hand scroll painted ridge by ridge, ink drops on the snare | 76, A minor pentatonic, plucked |
| 67 | Worldbreak | A planet splits along Voronoi cells, pushed out by the kick, lit by its core | 140, F minor, half-time |
| 68 | Silk | A desert under one red cloth, with something under it | 104, G minor, warm |
| 69 | Astrolabe | Seven geared rings tick on seven axes and align every 24 beats | 108 in 6/4, B minor, clockwork and choir |
| 70 | Manifesto | Thirteen boards take up a new abstract composition every bar | 126, B flat minor, hard techno |
| 71 | Ten Thousand Lanterns | Paper lanterns rise over a mountain lake, flames breathe with the kick | 112, D major, anthem |
| 72 | Lathe | Four towers turned on the sound: the cross-section at any height is the waveform that voice played then | AHX, 107, A minor |
| 73 | Glenz | Four nested solids of smoked glass, each cut exactly by 26 planes; what light is left after them lies on the paper | AHX, 150, E minor |
| 74 | Kefrens Silk | Kefrens bars laid scan line by scan line, moved by all four waveforms | AHX, 125, C minor |
| 75 | Snake Charmer | Plaster bobs with exact shadows; size is each voice's volume, height its note | AHX, 136, F major |
| 76 | Six Planes | A print in three inks as six sheets of single bits that register from exactly one place in the room | AHX, 115, G minor |
| 77 | Minterms | All 256 blitter logic functions on one wall, and the wall again inside each of them | AHX, 132, A phrygian |
| 78 | Tracker | The module's own pattern as an avenue: real notes, instruments and commands | AHX, 125, A minor |
| 79 | Slow Sound | The four voices stand in a black mirror and spread their true waveforms as rings | AHX, 94, D major |
| 80 | Procession | An army without an end walks in step towards one gate; feet on the beat, banners in red | 108, D minor, march |
| 81 | Viaduct | Bridges over nothing, tier under tier into the fog; black trains cross every eight beats | 136, E minor, rails |
| 82 | Lighthouse | Night, a heavy sea and one beam that crosses the eye every eighth beat | 72, B minor, slow swell |
| 83 | Two Cities | The upper city is the exact mould of the lower; they part, and close completely on the drop | 128, C minor, acid weight |
| 84 | Pendulum | Fifteen iron balls, each one swing faster in 64 beats, hung as long as physics needs | 112, G major, phasing bells |
| 85 | Bell | A bell the size of a hill over the clouds; every stroke leaves as a ring | 92, F minor, bells |
| 86 | Black Sun | An eclipse over a stair full of people; at the drop it is dark and the fires are lit | 116, A minor, a long wait |
| 87 | Giant | It walks through a city, a foot on every other beat | 96, C sharp minor, heavy |
| 88 | Archive | A shaft without a floor, walled with drawers; they open on the beat | 104, F sharp minor, dusty |
| 89 | Engine | Four pairs of wheels on a true crank train, one turn every two beats | 144, A minor, steam |
| 90 | Launch | A liner's bow comes out of the fog and goes on coming | 84, D minor, a horn |
| 91 | Stairwell | One stair wound round nothing; everyone goes down it, a step a beat | 132 in 3/4, G minor, falling bells |
| 92 | Mills | A plain of windmills turning together, gusts crossing the field with the kick | 98, E major, wide |
| 93 | Press | An endless web of paper over exact rollers, printed by length | 138, B minor, mechanical |
| 94 | Umbrellas | Rain on a crowd in black; they open in a wave, one is red | 92, A minor, rain |
| 95 | Card Stunt | A stadium where every seat holds a card and together they are a screen | 124, C minor, stands and drums |
| 96 | Thunder | Poles across an empty plain; every snare is a stroke, and all the light there is | 76, E minor, half-time |
| 97 | Sentence | A city whose streets are the gaps between letters; climb and it can be read | 112, D major, a climb |
| 98 | [Orrery](Soundtrack/98-orrery.mp3) | Eccentric brass orbits inside a cutaway clock | 108 BPM, bell lead |
| 99 | [Fault Lines](Soundtrack/99-fault-lines.mp3) | A mountain range breaks into sliding strata | 156 BPM, super lead |
| 100 | [Paper Nautilus](Soundtrack/100-paper-nautilus.mp3) | A spiral shell grows one chamber at a time | 93 BPM, soft lead |
| 101 | [Blind Print](Soundtrack/101-blind-print.mp3) | Sliding halftone screens reveal a concealed word | 132 BPM, pulse lead |
| 102 | [Undertow](Soundtrack/102-undertow.mp3) | A red sun bends and breaks on a black tide | 84 BPM, soft lead |
| 103 | [Relay](Soundtrack/103-relay.mp3) | Pulses race through a switching patch bay | 142 BPM, pulse lead |
| 104 | [Crown Glass](Soundtrack/104-crown-glass.mp3) | Glazed rotating petals around a pierced core | 117 BPM, bell lead |
| 105 | [Night Train](Soundtrack/105-night-train.mp3) | Layers of pylons and windows rush past the carriage | 162 BPM, super lead |
| 106 | [Suture](Soundtrack/106-suture.mp3) | A red thread sews two moving edges together | 102 BPM, soft lead |
| 107 | [Vanishing Point](Soundtrack/107-vanishing-point.mp3) | Flight through a twisting sequence of punched cards | 128 BPM, super lead |
| 108 | [Quarry](Soundtrack/108-quarry.mp3) | A marble hole deepens block by block; every edge exact, found by walking the grid | 100 BPM, C sharp minor, picks |
| 109 | [Starlings](Soundtrack/109-starlings.mp3) | A flock folds over a lagoon at sunset; the kick runs through it as a wave of turning wings | 126 in 6/4, B flat minor |
| 110 | [Five Fingers](Soundtrack/110-five-fingers.mp3) | A hand as big as a church drums on the square, and the people jump | 106 BPM, E minor, a gallop |
| 111 | [Mirror Room](Soundtrack/111-mirror-room.mp3) | One man, one lamp, three to six mirrors: the ray is reflected up to twenty times | 118 BPM, F minor, footsteps |
| 112 | [Spillway](Soundtrack/112-spillway.mp3) | Nine gates in a dam; the water falls on its true parabola | 122 BPM, D minor |
| 113 | [Cooling Towers](Soundtrack/113-cooling-towers.mp3) | Ten hyperboloids are blown one at a time and replaced by their dust | 92 BPM, G minor, heavy |
| 114 | [Spine](Soundtrack/114-spine.mp3) | Flight through a skeleton that is still swimming; the kick runs down the vertebrae | 96 BPM, C sharp phrygian |
| 115 | [Chairoplane](Soundtrack/115-chairoplane.mp3) | Three crowns against each other; each chain hangs at its real angle for the speed | 152 in 3/4, A major, organ |
| 116 | [Cantilever](Soundtrack/116-cantilever.mp3) | Two halves of a bridge meet, bay by bay, and a train crosses | 116 BPM, E flat major |
| 117 | [Hourglass](Soundtrack/117-hourglass.mp3) | A town sinks into the sand it stands on, until the glass is turned over | 120 BPM, B minor, seconds |
| 118 | [Music Box](Soundtrack/118-music-box.mp3) | A drum the size of a gasometer; every pin is a note of the file and reaches the comb when it sounds | THX, four voices, 107 BPM |
| 119 | [Stone Choir](Soundtrack/119-stone-choir.mp3) | Eight heads, one voice each; the mouth opens as far as the voice is loud | HVL, eight voices, 94 BPM |
| 120 | [Ballistics](Soundtrack/120-ballistics.mp3) | One ball per voice; gravity throws it from the plate of one note to the plate of the next | Soundtracker, 15 samples, 140 BPM |
| 121 | [Grand Action](Soundtrack/121-grand-action.mp3) | Among the hammers of a grand piano; the hammer leaves early to be on time | ProTracker M.K., 132 BPM |
| 122 | [Container Port](Soundtrack/122-container-port.mp3) | Every note played is a container, one crane to a voice | StarTrekker FLT8, 116 BPM |
| 123 | [Fireworks](Soundtrack/123-fireworks.mp3) | Each shell climbs until its note is due, and opens on it | FastTracker 8CHN, 126 BPM |
| 124 | [Strip Chart](Soundtrack/124-strip-chart.mp3) | Eight pens draw the real waveforms on paper that runs to the horizon | Scream Tracker 3 S3M, 136 BPM |
| 125 | [Lifts](Soundtrack/125-lifts.mp3) | A building cut open; a voice is a lift and a note is a floor | FastTracker 2 XM, ten voices, 122 BPM |
| 126 | [Still Water](Soundtrack/126-still-water.mp3) | Drops in a flooded cistern; the rings cross long after the notes | Impulse Tracker IT, 84 BPM |
| 127 | [Typewriter](Soundtrack/127-typewriter.mp3) | Every note types one letter, the tune in red | Scream Tracker 2 STM, 150 BPM |
| 128 | [Long Play](Soundtrack/128-long-play.mp3) | The whole module cut into one record; the needle is now, and the groove wall is the wave | AHX, 125 BPM, shuffled, A minor |
| 129 | [Organ](Soundtrack/129-organ.mp3) | Forty-eight pipes; the one that speaks opens a red mouth and lets go of its breath | AHX, 107 BPM, D minor, a toccata |
| 130 | [Signal Flags](Soundtrack/130-signal-flags.mp3) | A flag to a voice; its wave starts at the pole and runs out along the cloth | AHX, 115 BPM, G minor, a march |
| 131 | [Array](Soundtrack/131-array.mp3) | Radio dishes turn in time to look at each note as it sounds in the sky | AHX, 87 BPM, E minor, slow filters |
| 132 | [Airdrop](Soundtrack/132-airdrop.mp3) | A parachute opens on every note, high notes high | AHX, 167 BPM, F sharp minor, breakbeat |
| 133 | Last Raster | 3D cube scroller, raster bars, mirror floor | 150, C major, chip |

## AHX modules
Scenes 72-79 play real AHX (THX) modules, `Modules/*.ahx`: four channels, no samples, no effects added. They open in AHX or
HivelyTracker. `tools/make-ahx.py` writes them and `Sources/ModuleData.h`. The replayer is HivelyTracker's by Pete Gordon and
contributors (BSD 3-Clause, `third_party/hivelytracker/`). Every replay tick's waveforms, pitches and volumes, and the pattern
data, are handed to the shaders, so those pictures are drawn from what the chip voices really play.

## Scores
[Scores/](Scores/) has the music as files: MIDI for all 133 scenes, XM modules with sampled instruments for the 110 the synth plays, and the 23
original modules. `tools/export-scores.sh` writes them from the tables the show plays from.

## Tracker formats
Scenes 118-132 read their music from the files in `Modules/` when the show starts. `tools/make-modules.py` and `tools/make-chipsongs.py` write them: the songs and
every sample are calculated there. They follow the published file layouts; so far they have only been played with the replayers here.

| Format | Files |
|---|---|
| THX, AHX, HVL | AHX 1 and 2, HivelyTracker with up to 16 voices (HivelyTracker replayer) |
| MOD | Soundtracker with 15 samples, ProTracker and NoiseTracker, StarTrekker FLT4/FLT8, Oktalyzer-style CD81/OKTA, xCHN and xxCH |
| STM, S3M | Scream Tracker 2 and 3 (samples; AdLib instruments are silent) |
| XM | FastTracker 2: envelopes, volume column, auto vibrato, linear and Amiga pitch |
| IT | Impulse Tracker: new note actions, filters, envelopes, 2.14 and 2.15 compressed samples |

    ./build.sh run --module ~/Music/song.it --scene 126    # your file, that picture, looped

`Sources/Tracker.c` is the replayer for everything from MOD to IT. It is written from the format descriptions and keeps, for each fiftieth of a
second, what every voice was playing. The shaders draw from that and from the list of notes. Not supported: OctaMED, Future Composer and other
formats with a replayer of their own, MIDI macros in IT, and stereo samples.

## Keys
1-9 and 0 pick scenes 1-10, the two keys right of 0 pick 11 and 12, Z X C pick 13-15, Shift+1-9 pick 16-24, A S D G V B N J K T Y U O P Q W E pick 25-41. Option+1 through Option+9 and Option+0 pick 42-51, and the same with Option+Shift pick 52-61, with Option+Control 62-71, Option+Control+Shift+1 to 8 72-79, F1 to F8 80-87, and Shift+F1 to F10 88-97. Option+F1 through Option+F10 select 98–107, Option+Shift+F1 through F10 select 108–117, and Option+Control+F1 through F10 select 118–127, and Option+Control+Shift+F1 through F5 select 128–132. The [ key jumps to Last Raster (133). Left/right step, L loop scene, Space pause,
F full screen, H HDR on/off, I live frame rate and HDR level, M mute, R reload shaders, Esc quit. Drag to orbit, double-click to recentre.

## Soundtrack

The [soundtrack exports](Soundtrack/) are separate full-length 48 kHz stereo MP3s at 320 kbps. The app never loads the MP3s. For offline exports, install FFmpeg with libmp3lame and run one of these commands. Existing tracks in the chosen directory with the same filenames will be replaced.

    ./tools/export.sh                    # regenerate 42-132 in Soundtrack/
    ./tools/export.sh build/album 1 133   # all scenes, one file each
    ./tools/export.sh build/album 49 49  # Near Miss only

Each render starts with empty delay lines and fades over the last 160 ms to avoid a click. In the continuous show, the preceding arrangement can leave a reverb tail across the cut.

## What the GPU really does
Nothing is pre-rendered: no textures, meshes, samples or video.

| Technique | Scenes |
|---|---|
| Persistent compute simulation | Mycelium (agents), Singing Sand (grains), Ink Storm (fluid with pressure solve), Turing Skin (Gray-Scott), Quantum Scroller (2D Schroedinger, 1 440 steps/s), Living Liquid (Q-tensor + incompressible flow), Magic Window (Poisson solver) |
| Reversible simulation | Time Mirror (leapfrog waves; swapping two buffers turns time round. Two seas run at once and are cross-faded while both are noise) |
| Statistical physics | Melting Point (lozenge tilings, heat-bath Glauber dynamics; found by bisection, 17 looks per pixel), Chimera (non-locally coupled phase oscillators with a small spread of speeds) |
| Magnetohydrodynamics | Solar Storm (resistive MHD on 96^3 cells, 60 steps/s, B from a vector potential; 393 216 plasma tracers that cool, condense and rain back; granules that stop where the field is strong) |
| Fluid simulation as input | Soap Opera (film thickness) |
| GPU photon mapping | Prism Engine (1 million spectral photons per frame), Magic Window (2 million, Snell's law on the solved surface) |
| Integrated light paths | Raster Horizon (Schwarzschild, Doppler and gravitational shift), Other Side (Ellis wormhole) |
| Integrated field lines | Knotted Light (Bateman-Kedia null fields; the formula was checked against Maxwell's equations numerically) |
| Exact geometry | Hopf Loom, Curved City {7,3}, 120-Cell (H4), Poles and Zeros, Infinite Clock (48/36/120 planetary train, every tooth in a gap) |
| Computed optics | Prism Engine (dispersion, Fresnel), Soap Opera (thin film), Laser Hall (tile-by-tile reflection off the ball, beams stop at what they hit) |
| Closed-form particles, no stored state | Hopf Loom, Strange Weather, Midnight (drag and gravity solved exactly), snow in Nordlys |
| Raymarched distance fields | Ferro Heart, Glass Reef, 120-Cell, Beat Tunnel, Biolume, Turing Skin, Last Raster, Nordlys and Fivefold Sea (height fields) |

Since 6.1 the scenes that used to be modelled for looks run their own equations too: Rosensweig spikes as a Swift-Hohenberg equation under a
dipole field (Ferro Heart), Kuramoto-Sivashinsky granules, traced magnetic field lines and a field-rooted corona (Solar Forge), E x B charge-sheet
roll-up with Chapman emission layers over a landscape cut by stream-power erosion (Nordlys), 3D smoke (Laser Hall) and light diffusion in a
64^3 grid (Biolume). These older ones are reduced models, not full MHD: colours, gains and time scales are still set by eye.

Every frame is rendered 1 to 8 times at different sub-pixel offsets and instants inside a 180 degree shutter, which gives antialiasing
and motion blur together. The count follows the GPU time of each scene; resolution only drops below 100 % when one sample is too much.
On an HDR display the renderer follows the current macOS headroom, using Display P3 colours in an extended linear sRGB layer. Press H to compare with SDR. A GPU histogram tracks the 99.5th percentile. Highlights roll off along their original colour direction.
The renderer targets the display refresh rate up to 120 Hz. Resolution and samples follow GPU time. `--fps N` fixes another rate.
Low Power Mode limits macOS to 60 Hz. `--display` prints refresh rate and HDR headroom of each display.

Rays in Glass Reef, 120-Cell and Fivefold Sea start from a 640 x 360 cone-marching pre-pass; the gem in Prism Engine is cut analytically.

Scenes 24-27 rest on published science (Kedia et al. 2013 for the light knots, Visscher's leapfrog, caustic design by Poisson equation,
Beris-Edwards nematodynamics). As far as a web search in December 2026 could tell, none of them had been used this way in a demo. The same goes for the four scenes new in 7.0: their mathematics is published
(time-reversed waves, anamorphosis, chimera states, the arctic circle theorem), and no demo, shader or visualiser doing this with it turned up.

Solar Storm (8.1) is taken from the separate SOLARSTORM simulator. No eruption is scripted: only the times at which flux tubes rise are chosen, so that the solver's answer
tends to fall on the cut. Tubes are several times larger than real active regions, and penumbra and spicules are drawn detail steered by the solved field.

Garden of Hours (8.2): the date is the phase of a complex polynomial on the 3-sphere whose zero line is a knot. That fibration (Milnor, 1968), its rotating Seifert surfaces and
per-object time offsets are all known; using the first as the clock of a living scene, with the knot retied on the way, is what three web searches in December 2026 did not find anywhere.

One Bit (8.3): positions are 32-bit integers, forces are rounded to integers before they are added, and the room wraps where the integers overflow, so the sum does not depend on the order
in which the GPU meets the atoms and every step can be undone exactly (Levesque and Verlet, 1993). Nothing is recorded: after 1920 steps out and 1919 back the counter on screen compares every
position with the first. With one coordinate of one atom changed by 1 of 4 294 967 296, 5467 of 62 216 atoms return after 960 steps each way. The method is known from physics; no artwork using it turned up.

Do Not Look (8.3): 256 x 144 rays mark the visible cells of a 96^3 volume 30 times a second. Unseen cells follow a short-range activation, long-range inhibition rule; seen cells age and dissolve.
Two web searches in December 2026 found nothing in which being looked at drives growth this way.

The four scenes of 8.4 were picked from twenty ideas; [docs/IDEAS.md](docs/IDEAS.md) says what was found about each and why the others were dropped.
Three Lamps is a three-species cyclic competition on 1024^2 cells whose growth is masked by traced shadows. Light in the Wind integrates Hamilton's equations for H = |k| + W.k backwards from the eye.
Tails of Tomorrow integrates 3072 comets 128 steps ahead every frame. One Way Light is Haldane's honeycomb model (1988) stepped 960 times a second; energy 0.3 in a gap that reaches to 1.0.

## Options
`--scene N --loop --window --mute --fps N --device NAME --list-devices --display --resources DIR --selftest DIR --test-hdr`

## Sound output
Follows the system default output, including changes while running. Multi-Output Devices play on every member; on aggregate
devices the stereo pair is repeated on every channel pair. The picture is timed to the member with the highest reported latency.
If it still looks early or late (Bluetooth), nudge it with `,` (earlier) and `.` (later), 10 ms a press. The setting is remembered.

## Layout
- `Sources/Synth.c`: the engine and all tunes. A tune is one row in the table `T`; `hx_sync` derives the visual sync from the same row, so changing the music changes the picture.
- `Sources/AudioOut.c`: CoreAudio output, device following, latency-correct clock.
- `Sources/main.m`: window, frame graph, input.
- `Shaders/`: shared helpers, individual shaders and the M1/M2 study groups. `ago(hist, seconds)` returns (kick, snare, lead, hat) from up to 3.15 s back.
- `Resources/scroller.txt` and `greetings.txt`: text for scenes 1, 25 and 133.

## Copyright and permissions

Copyright © Ulf Bertilsson. No license granting reuse or redistribution is
included in this repository; contact the copyright holder for permission.

