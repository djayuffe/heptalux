# HEPTALUX

146 beat-synced Metal effects, 68 synth scores and seventy-eight tunes in nine original tracker formats and as PSID. The 110-minute show loops. All music and graphics are generated live.

[Soundtrack](Soundtrack/) · [Architecture](docs/ARCHITECTURE.md) · [Scene math](docs/STUDIES.md) · [Changelog](CHANGELOG.md)

Forty-eight scenes moved to a demo of their own in version 12. The others kept their numbers, so there are gaps in the list.

![The scenes](docs/preview.jpg)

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
    ./build.sh run --scene 101 --window  # start the prints
    ./build.sh run --scene 108 --window  # start the forces
    ./build.sh run --scene 118 --window  # start the tracker files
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
| 2 | Ferro Heart | Raymarched ferrofluid, thin-film colour, kick rings in the mirror pool | 128, E phrygian, industrial |
| 4 | Mycelium | 1 M slime-mould agents in three rival species | 120, G minor, acid |
| 5 | Prism Engine | Gem traced at 11 wavelengths | 132, F# minor, trance |
| 7 | Glass Reef | Apollonian fractal lit by beats leaving the camera | 84, B flat minor, dub |
| 9 | Ink Storm | Incompressible fluid stirred by the drums | 174, F minor, liquid drum and bass |
| 11 | Nordlys | Aurora over a winter fjord | 76, E minor, pads and a whistle |
| 12 | Beat Tunnel | The last three seconds of the score as walls | 140, A minor, everything |
| 14 | Strange Weather | 1 M points of silk folded six times through Pickover's map | 138 in 3/4, G# minor, restless waltz |
| 15 | Solar Forge | Boiling star, plasma loops, every kick a shock front in the corona | 90, F# phrygian, heavy |
| 18 | Turing Skin | Gray-Scott reaction-diffusion embossed on a torus, the chord picks the species | 112, G minor, organic breakbeat |
| 19 | Laser Hall | 42 beams in fog and a mirror ball, fully analytic | 140, E minor, trance |
| 22 | Soap Opera | Bubbles with computed thin-film interference | 108 in 3/4, B flat, waltz |
| 24 | Knotted Light | Exact knotted solutions of Maxwell's equations; the field lines themselves, traced on the GPU | 116 in 6/4, E flat minor, interlocking voices |
| 25 | Quantum Scroller | The scroll text is a potential wall in a live Schroedinger equation; drums fire electron packets at it | 118, D minor, glitch |
| 28 | Time Mirror | Words dissolve into waves in liquid metal, then the wave equation runs backwards and the noise becomes the next word | 100, D dorian, palindromes |
| 29 | Two Truths | 655 360 sparks that spell one word from the front, another from the side, and nothing from anywhere else | 110, E minor / G major |
| 30 | Chimera | 147 456 coupled mirrors under one rule: part falls into step, part never does | 132, B minor, on and off the grid |
| 31 | Melting Point | Random melting of a crystal of 96 cubes a side; the frozen rim settles on the arctic curve | 84, C minor, cracking ice |
| 32 | Concrete | A city of cubes blown apart and put back every eight beats, in the farbrausch spirit | 134, G minor, filtered techno |
| 34 | Solar Storm | A Sun run by a plasma solver: tubes of twisted field rise, flares and mass ejections follow; seen through nine instruments, a cut every two bars | 126, C sharp minor, slow giant over a fast floor |
| 40 | Tails of Tomorrow | Comets that drag their future ahead of them; every beat makes all of it wrong | 124, D minor, the kick rewrites the picture |
| 41 | One Way Light | A sign whose light runs one way round every letter, past corners, holes and bites | 122, G minor, a round |
| 43 | Borrowed North | Wings return from a lap of the globe with a new heading | 114 in 3/4, A major, bell waltz |
| 45 | After the Undo | Four opposed shears leave a folded silk print | 168, E minor, breakbeat |
| 46 | Wild Type | The negative space of each letter contains another alphabet | 136, C sharp minor, seven-note chip phrase |
| 47 | Second Rain | Drops leave at different instants to land together on a beat | 111, G minor, glides over plucks |
| 49 | Near Miss | A string turns ninety degrees as two discs touch | 118 in 6/4, D major, harp and bells |
| 51 | Three Endings | Three cube roots trade places with every revolution | 129, A minor, three variations in 24 beats |
| 52 | Type Foundry | A word a bar in solid type; the kick drops the letters in, the snare knocks one out of line | 126, A minor, filter house |
| 53 | Speaker Wall | Big cones play the kick, small ones the hats and snare, each delayed by its distance | 130, F minor, big-room electro |
| 54 | Trench Run | Low flight through a trench of machinery; a bulkhead on every second beat, kicks race down the rails | 140, D minor, acid chase |
| 55 | In Mesh | An endless plane of gears that all truly mesh, two directions, one tooth a beat | 120, C minor, mechanical |
| 56 | Domino Day | Ten rings of dominoes; every tilt comes from the solved contact chain | 124, G major, piano-stab house |
| 57 | Cable Salad | Flight through twisted cable; each strand carries one drum of the tune as light | 122, B minor, minimal |
| 58 | Robot Chorus | A hall of robot arms dancing in canon, claws clap on the snare | 116, E minor, stiff electro |
| 62 | Nave | An endless cathedral; stained glass, light shafts and floor colours are one projection, lit bay by bay by the kick | 88, D minor, organ |
| 63 | Monoliths | Stones tall as mountains rise from a mirror sea; every kick leaves as a ring | 100, C minor, half-time |
| 64 | Leviathan | A vast armoured creature swims over the clouds, its heartbeat runs from head to tail | 84, F sharp minor, slow heart |
| 66 | Ink Mountain | A hand scroll painted ridge by ridge, ink drops on the snare | 76, A minor pentatonic, plucked |
| 69 | Astrolabe | Seven geared rings tick on seven axes and align every 24 beats | 108 in 6/4, B minor, clockwork and choir |
| 70 | Manifesto | Thirteen boards take up a new abstract composition every bar | 126, B flat minor, hard techno |
| 71 | Ten Thousand Lanterns | Paper lanterns rise over a mountain lake, flames breathe with the kick | 112, D major, anthem |
| 73 | Glenz | Four nested solids of smoked glass, each cut exactly by 26 planes; what light is left after them lies on the paper | AHX, 150, E minor |
| 74 | Kefrens Silk | Kefrens bars laid scan line by scan line, moved by all four waveforms | AHX, 125, C minor |
| 76 | Six Planes | A print in three inks as six sheets of single bits that register from exactly one place in the room | AHX, 115, G minor |
| 78 | Tracker | The module's own pattern as an avenue: real notes, instruments and commands | AHX, 125, A minor |
| 80 | Procession | An army without an end walks in step towards one gate; feet on the beat, banners in red | 108, D minor, march |
| 81 | Viaduct | Bridges over nothing, tier under tier into the fog; black trains cross every eight beats | 136, E minor, rails |
| 83 | Two Cities | The upper city is the exact mould of the lower; they part, and close completely on the drop | 128, C minor, acid weight |
| 86 | Black Sun | An eclipse over a stair full of people; at the drop it is dark and the fires are lit | 116, A minor, a long wait |
| 87 | Giant | It walks through a city, a foot on every other beat | 96, C sharp minor, heavy |
| 88 | Archive | A shaft without a floor, walled with drawers; they open on the beat | 104, F sharp minor, dusty |
| 90 | Launch | A liner's bow comes out of the fog and goes on coming | 84, D minor, a horn |
| 92 | Mills | A plain of windmills turning together, gusts crossing the field with the kick | 98, E major, wide |
| 93 | Press | An endless web of paper over exact rollers, printed by length | 138, B minor, mechanical |
| 94 | Umbrellas | Rain on a crowd in black; they open in a wave, one is red | 92, A minor, rain |
| 95 | Card Stunt | A stadium where every seat holds a card and together they are a screen | 124, C minor, stands and drums |
| 96 | Thunder | Poles across an empty plain; every snare is a stroke, and all the light there is | 76, E minor, half-time |
| 97 | Sentence | A city whose streets are the gaps between letters; climb and it can be read | 112, D major, a climb |
| 101 | [Blind Print](Soundtrack/101-blind-print.mp3) | Sliding halftone screens reveal a concealed word | 132 BPM, pulse lead |
| 102 | [Undertow](Soundtrack/102-undertow.mp3) | A red sun bends and breaks on a black tide | 84 BPM, soft lead |
| 105 | [Night Train](Soundtrack/105-night-train.mp3) | Layers of pylons and windows rush past the carriage | 162 BPM, super lead |
| 106 | [Suture](Soundtrack/106-suture.mp3) | A red thread sews two moving edges together | 102 BPM, soft lead |
| 107 | [Vanishing Point](Soundtrack/107-vanishing-point.mp3) | Flight through a twisting sequence of punched cards | 128 BPM, super lead |
| 108 | [Quarry](Soundtrack/108-quarry.mp3) | A marble hole deepens block by block; every edge exact, found by walking the grid | 100 BPM, C sharp minor, picks |
| 109 | [Starlings](Soundtrack/109-starlings.mp3) | A flock folds over a lagoon at sunset; the kick runs through it as a wave of turning wings | 126 in 6/4, B flat minor |
| 110 | [Five Fingers](Soundtrack/110-five-fingers.mp3) | A hand as big as a church drums on the square, and the people jump | 106 BPM, E minor, a gallop |
| 112 | [Spillway](Soundtrack/112-spillway.mp3) | Nine gates in a dam; the water falls on its true parabola | 122 BPM, D minor |
| 113 | [Cooling Towers](Soundtrack/113-cooling-towers.mp3) | Ten hyperboloids are blown one at a time and replaced by their dust | 92 BPM, G minor, heavy |
| 115 | [Chairoplane](Soundtrack/115-chairoplane.mp3) | Three crowns against each other; each chain hangs at its real angle for the speed | 152 in 3/4, A major, organ |
| 117 | [Hourglass](Soundtrack/117-hourglass.mp3) | A town sinks into the sand it stands on, until the glass is turned over | 120 BPM, B minor, seconds |
| 118 | [Music Box](Soundtrack/118-music-box.mp3) | A drum the size of a gasometer; every pin is a note of the file and reaches the comb when it sounds | THX, four voices, 107 BPM |
| 119 | [Stone Choir](Soundtrack/119-stone-choir.mp3) | Eight heads, one voice each; the mouth opens as far as the voice is loud | HVL, eight voices, 94 BPM |
| 120 | [Ballistics](Soundtrack/120-ballistics.mp3) | One ball per voice; gravity throws it from the plate of one note to the plate of the next | Soundtracker, 15 samples, 140 BPM |
| 121 | [Grand Action](Soundtrack/121-grand-action.mp3) | Among the hammers of a grand piano; the hammer leaves early to be on time | ProTracker M.K., 132 BPM |
| 122 | [Container Port](Soundtrack/122-container-port.mp3) | Every note played is a container, one crane to a voice | StarTrekker FLT8, 116 BPM |
| 124 | [Strip Chart](Soundtrack/124-strip-chart.mp3) | Eight pens draw the real waveforms on paper that runs to the horizon | Scream Tracker 3 S3M, 136 BPM |
| 125 | [Lifts](Soundtrack/125-lifts.mp3) | A building cut open; a voice is a lift and a note is a floor | FastTracker 2 XM, ten voices, 122 BPM |
| 134 | [Shaft Bloom](Soundtrack/134-shaft-bloom.mp3) | Lifts gone 3D: four thousand floors that go tower, shell, ring, double helix | FastTracker 2 XM, ten voices, 128 BPM |
| 135 | [Paternoster](Soundtrack/135-paternoster.mp3) | Cabins that never stop: loops, trefoils, knotted ribbons, a gyroscope | FastTracker 2 XM, ten voices, 112 BPM |
| 136 | [Deep Shaft](Soundtrack/136-deep-shaft.mp3) | Down the shaft: square, round, star and three-cornered, twisting | FastTracker 2 XM, ten voices, 150 BPM |
| 137 | [Counterweight](Soundtrack/137-counterweight.mp3) | Four thousand weights: a sea, a lattice, a whirl, a sphere with waves | FastTracker 2 XM, ten voices, 100 BPM |
| 138 | [Melt](Soundtrack/138-melt.mp3) | One great skin, tower, knot, drop and shell, with its blocks in orbit | FastTracker 2 XM, ten voices, 136 BPM |
| 139 | [Hammer Shaft](Soundtrack/139-hammer-shaft.mp3) | Deep Shaft harder: every kick drives a new set of pistons into the bore | FastTracker 2 XM, ten voices, 172 BPM |
| 140 | [Rifled Bore](Soundtrack/140-rifled-bore.mp3) | Eight raised lands wound down the barrel, snapped round by the snare | FastTracker 2 XM, ten voices, 165 BPM |
| 141 | [Iris Gate](Soundtrack/141-iris-gate.mp3) | Gates of blades that the kick throws open in front of you | FastTracker 2 XM, ten voices, 178 BPM |
| 142 | [Shrapnel](Soundtrack/142-shrapnel.mp3) | The wall is blown apart on the kick and drawn together again | FastTracker 2 XM, ten voices, 174 BPM |
| 143 | [Grinder](Soundtrack/143-grinder.mp3) | A toothed cage turning against the shaft, biting on the bass | FastTracker 2 XM, ten voices, 160 BPM |
| 144 | [Turbine Hall](Soundtrack/144-turbine-hall.mp3) | Columns to the horizon under one lamp that jumps a bay on every kick, with exact shadows | FastTracker 2 XM, ten voices, 134 BPM |
| 145 | [Untergrund](Soundtrack/145-untergrund.mp3) | A tiled tunnel that lurches on the kick and turns its rings on the clap | FastTracker 2 XM, ten voices, 138 BPM |
| 146 | [Plattenbau](Soundtrack/146-plattenbau.mp3) | A prefab block as a drum machine: sixteen windows to the bar, a floor to each voice | FastTracker 2 XM, ten voices, 128 BPM |
| 147 | [Menge](Soundtrack/147-menge.mp3) | The floor from the back: arms up against the strobe wall | FastTracker 2 XM, ten voices, 132 BPM |
| 148 | [Subdruck](Soundtrack/148-subdruck.mp3) | A black pool under strip lights; every kick is a ring | FastTracker 2 XM, ten voices, 126 BPM |
| 149 | [Rille](Soundtrack/149-rille.mp3) | The record, its grooves wobbling with the waves being played | FastTracker 2 XM, ten voices, 130 BPM |
| 150 | [Interferenz](Soundtrack/150-interferenz.mp3) | Two sets of rings and one of bars, inverting on the clap | FastTracker 2 XM, ten voices, 136 BPM |
| 151 | [Gitter](Soundtrack/151-gitter.mp3) | Wire fences bowing on the kick, floodlights behind | FastTracker 2 XM, ten voices, 141 BPM |
| 152 | [Rohrpost](Soundtrack/152-rohrpost.mp3) | Pipes under the club; every note leaves as a lit ring | FastTracker 2 XM, ten voices, 133 BPM |
| 153 | [Sechzehn](Soundtrack/153-sechzehn.mp3) | Sixteen concrete slabs, one to a step; the step that plays drops | FastTracker 2 XM, ten voices, 140 BPM |
| 154 | [Wellenberg](Soundtrack/154-wellenberg.mp3) | Forty-eight waves behind one another, drawn with the chip's own waveforms | AHX, four chip voices, 132 BPM |
| 155 | [Wellenrohr](Soundtrack/155-wellenrohr.mp3) | A tube whose cross-section is the wave that was playing | AHX, four chip voices, 136 BPM |
| 156 | [Gitterwerk](Soundtrack/156-gitterwerk.mp3) | A flight through an endless scaffold; each kick goes out as a shell | AHX, four chip voices, 141 BPM |
| 157 | [Lochstreifen](Soundtrack/157-lochstreifen.mp3) | The song punched into tape; a hole reaches the red bar as it sounds | AHX, four chip voices, 125 BPM |
| 158 | [Segmente](Soundtrack/158-segmente.mp3) | A wall of seven-segment digits that counts the kicks | AHX, four chip voices, 125 BPM |
| 159 | [Woelbung](Soundtrack/159-woelbung.mp3) | A black and white field that bulges | AHX, four chip voices, 130 BPM |
| 160 | [Pendelwerk](Soundtrack/160-pendelwerk.mp3) | Twenty-four pendulums that agree every thirty-two beats | AHX, four chip voices, 125 BPM |
| 161 | [Kreisel](Soundtrack/161-kreisel.mp3) | Nine rings on their own axes, snapping on with the kick | AHX, four chip voices, 141 BPM |
| 162 | [Rasterpunkt](Soundtrack/162-rasterpunkt.mp3) | Solids printed in coarse dots | AHX, four chip voices, 136 BPM |
| 163 | [Spiegelsaal](Soundtrack/163-spiegelsaal.mp3) | The waves in a kaleidoscope | AHX, four chip voices, 143 BPM |
| 164 | [Kupferbalken](Soundtrack/164-kupferbalken.mp3) | Three square bars wrung by their own waves | SID, three voices, 150 BPM |
| 165 | [Laufschrift](Soundtrack/165-laufschrift.mp3) | A scroller on a flag; the lead makes the wind | SID, three voices, 137 BPM |
| 166 | [Platine](Soundtrack/166-platine.mp3) | The board round the chip, one bus a voice | SID, three voices, 150 BPM |
| 167 | [Spielwalze](Soundtrack/167-spielwalze.mp3) | A music box drum pinned with the tune | SID, three voices, 125 BPM |
| 168 | [Fallblatt](Soundtrack/168-fallblatt.mp3) | A split-flap board that spells a new word every two bars | SID, three voices, 150 BPM |
| 169 | [Hoehenzug](Soundtrack/169-hoehenzug.mp3) | Country raised by the tune; further off is longer ago | SID, three voices, 137 BPM |
| 170 | [Fadenspiel](Soundtrack/170-fadenspiel.mp3) | Skeins of thread wound by each voice's pitch | SID, three voices, 137 BPM |
| 171 | [Dominotag](Soundtrack/171-dominotag.mp3) | Ranks of dominoes falling outward on every beat | SID, three voices, 167 BPM |
| 172 | [Tintenfass](Soundtrack/172-tintenfass.mp3) | Ink dropped in water on every drum | SID, three voices, 125 BPM |
| 173 | [Drehbild](Soundtrack/173-drehbild.mp3) | A rotozoomer falling into itself | SID, three voices, 167 BPM |
| 174 | [Maximum](Soundtrack/174-maximum.mp3) | The cracktro: seven acts, 262 144 particles, glenz vectors, logo and scroller | SID, three voices, 150 BPM, 2½ minutes |
| 175 | [Kugeltanz](Soundtrack/175-kugeltanz.mp3) | Sixty-four vector balls changing figure | SID, three voices, 150 BPM |
| 176 | [Gummiwuerfel](Soundtrack/176-gummiwuerfel.mp3) | A rubber cube, each slice turning late | SID, three voices, 137 BPM |
| 177 | [Juliamenge](Soundtrack/177-juliamenge.mp3) | A Julia set led by the lead | SID, three voices, 137 BPM |
| 178 | [Brennglas](Soundtrack/178-brennglas.mp3) | A lens over a wall of type | SID, three voices, 150 BPM |
| 179 | [Glutnest](Soundtrack/179-glutnest.mp3) | Three flat-ink fires, one a voice | SID, three voices, 167 BPM |
| 180 | [Quecksilber](Soundtrack/180-quecksilber.mp3) | Quicksilver drops over a tiled floor | SID, three voices, 125 BPM |
| 181 | [Sternentor](Soundtrack/181-sternentor.mp3) | Through a star gate | SID, three voices, 188 BPM |
| 182 | [Spiegelsee](Soundtrack/182-spiegelsee.mp3) | The name over dark water, a drop on every drum | SID, three voices, 137 BPM |
| 183 | [Radkurven](Soundtrack/183-radkurven.mp3) | Three drawing wheels geared by pitch | SID, three voices, 167 BPM |
| 184 | [Schwamm](Soundtrack/184-schwamm.mp3) | A flight into the sponge of holes | SID, three voices, 125 BPM |
| 185 | [Hochebene](Soundtrack/185-hochebene.mp3) | A low flight over contoured land | SID, three voices, 125 BPM |
| 186 | [Drehwurm](Soundtrack/186-drehwurm.mp3) | A rotozoomer in three pierced sheets | SID, three voices, 150 BPM |
| 187 | [Punktflug](Soundtrack/187-punktflug.mp3) | A tunnel of dots | SID, three voices, 167 BPM |
| 188 | [Turmstadt](Soundtrack/188-turmstadt.mp3) | A city of towers that rise with the notes | SID, three voices, 137 BPM |
| 189 | [Interferenz](Soundtrack/189-interferenz.mp3) | Three sets of rings, spaced by pitch | SID, three voices, 137 BPM |
| 190 | [Grossbuchstabe](Soundtrack/190-grossbuchstabe.mp3) | Block letters with depth on a sine | SID, three voices, 150 BPM |
| 191 | [Spiegelkabinett](Soundtrack/191-spiegelkabinett.mp3) | A kaleidoscope of cut paper | SID, three voices, 167 BPM |
| 192 | [Bandwerk](Soundtrack/192-bandwerk.mp3) | Three ribbons winding in depth | SID, three voices, 125 BPM |
| 193 | [Ereignishorizont](Soundtrack/193-ereignishorizont.mp3) | A black hole and its disc | SID, three voices, 125 BPM |
| 194 | [Kreiseltanz](Soundtrack/194-kreiseltanz.mp3) | Four gimbal rings round a beating core | SID, three voices, 188 BPM |
| 127 | [Typewriter](Soundtrack/127-typewriter.mp3) | Every note types one letter, the tune in red | Scream Tracker 2 STM, 150 BPM |
| 128 | [Long Play](Soundtrack/128-long-play.mp3) | The whole module cut into one record; the needle is now, and the groove wall is the wave | AHX, 125 BPM, shuffled, A minor |
| 129 | [Organ](Soundtrack/129-organ.mp3) | Forty-eight pipes; the one that speaks opens a red mouth and lets go of its breath | AHX, 107 BPM, D minor, a toccata |
| 130 | [Signal Flags](Soundtrack/130-signal-flags.mp3) | A flag to a voice; its wave starts at the pole and runs out along the cloth | AHX, 115 BPM, G minor, a march |
| 131 | [Array](Soundtrack/131-array.mp3) | Radio dishes turn in time to look at each note as it sounds in the sky | AHX, 87 BPM, E minor, slow filters |
| 132 | [Airdrop](Soundtrack/132-airdrop.mp3) | A parachute opens on every note, high notes high | AHX, 167 BPM, F sharp minor, breakbeat |
| 133 | Last Raster | 3D cube scroller, raster bars, mirror floor | 150, C major, chip |

## AHX modules
Scenes 73, 74, 76 and 78 play real AHX (THX) modules, `Modules/*.ahx`: four channels, no samples, no effects added. They open in AHX or
HivelyTracker. `tools/make-ahx.py` writes them and `Sources/ModuleData.h`. The replayer is HivelyTracker's by Pete Gordon and
contributors (BSD 3-Clause, `third_party/hivelytracker/`). Every replay tick's waveforms, pitches and volumes, and the pattern
data, are handed to the shaders, so those pictures are drawn from what the chip voices really play.

## Scores
[Scores/](Scores/) has the music as files: MIDI for all 95 scenes, XM modules with sampled instruments for the 68 the synth plays, and the 27
original modules. `tools/export-scores.sh` writes them from the tables the show plays from.

## Tracker formats
Scenes 118-122, 124, 125, 127-132 and 134-194 read their music from the files in `Modules/` when the show starts. `tools/make-modules.py`, `tools/make-chipsongs.py` `tools/make-lift-modules.py` `tools/make-shaft-modules.py` , `tools/make-berlin-modules.py`, `tools/make-thx-modules.py`, `tools/make-sid-songs.py`, `tools/make-sid-songs2.py`, `tools/make-sid-songs3.py` write them: the songs and
every sample are calculated there. They follow the published file layouts; so far they have only been played with the replayers here.

| Format | Files |
|---|---|
| THX, AHX, HVL | AHX 1 and 2, HivelyTracker with up to 16 voices (HivelyTracker replayer) |
| MOD | Soundtracker with 15 samples, ProTracker and NoiseTracker, StarTrekker FLT4/FLT8, Oktalyzer-style CD81/OKTA, xCHN and xxCH |
| STM, S3M | Scream Tracker 2 and 3 (samples; AdLib instruments are silent) |
| XM | FastTracker 2: envelopes, volume column, auto vibrato, linear and Amiga pitch |
| IT | Impulse Tracker: new note actions, filters, envelopes, 2.14 and 2.15 compressed samples |

    ./build.sh run --module ~/Music/song.it --scene 125    # your file, that picture, looped

The tunes of scenes 164-173 are PSID files that also play on a C64 or in any SID player: `tools/sidplayer.asm` is their 6502 player, and `Sources/Sid.h` runs it on an emulated 6510 and 6581.

Scene 174, the cracktro, runs by itself with `./build.sh run --cracktro`.

`Sources/Tracker.c` is the replayer for everything from MOD to IT. It is written from the format descriptions and keeps, for each fiftieth of a
second, what every voice was playing. The shaders draw from that and from the list of notes. Not supported: OctaMED, Future Composer and other
formats with a replayer of their own, MIDI macros in IT, and stereo samples.

## 40k intro
A cracktro with a psytrance track, as a single packed executable of at most 40960 bytes: the ten lift and shaft scenes (134-143) and two of its own, Colossus and Megalopolis, about four minutes. It reads no files.

    ./build40k.sh run              # build build/heptalux40k and start it full screen
    ./build40k.sh run --window     # in a window; also --mute, --part 1-12

Esc quits. The build prints the size and fails above 40960 bytes. It unpacks itself into a temporary folder with the `compression_tool` that macOS has.

## Keys
A key whose scene has moved out does nothing.

1-9 and 0 pick scenes 1-10, the two keys right of 0 pick 11 and 12, Z X C pick 13-15, Shift+1-9 pick 16-24, A S D G V B N J K T Y U O P Q W E pick 25-41. Option+1 through Option+9 and Option+0 pick 42-51, and the same with Option+Shift pick 52-61, with Option+Control 62-71, Option+Control+Shift+1 to 8 72-79, F1 to F8 80-87, and Shift+F1 to F10 88-97. Option+F1 through Option+F10 select 98–107, Option+Shift+F1 through F10 select 108–117, and Option+Control+F1 through F10 select 118–127, and Option+Control+Shift+F1 through F5 select 128–132, and Option+Control+Shift+F6 through F10 select 134–138. Option+Control+Shift+Z, X, C, V and B select 139–143. The [ key jumps to Last Raster (133). Left/right step, L loop scene, Space pause, Option+Control+Shift+Q W E R T Y U I O P select 144–153, and with A S D F G H J K L ; 154–163, and with Z X C V B N M , . / 164–173, and Control+Shift+Z X C V B N M , . / 175–184, and with A S D F G H J K L ; 185–194.
F full screen, H HDR on/off, I live frame rate and HDR level, M mute, R reload shaders, Esc quit. Drag to orbit, double-click to recentre.

## Soundtrack

The [soundtrack exports](Soundtrack/) are separate full-length 48 kHz stereo MP3s at 320 kbps. The app never loads the MP3s. For offline exports, install FFmpeg with libmp3lame and run one of these commands. Existing tracks in the chosen directory with the same filenames will be replaced.

    ./tools/export.sh                    # regenerate the MP3s in Soundtrack/
    ./tools/export.sh build/album 1 194  # all scenes, one file each
    ./tools/export.sh build/album 49 49  # Near Miss only

Each render starts with empty delay lines and fades over the last 160 ms to avoid a click. In the continuous show, the preceding arrangement can leave a reverb tail across the cut.

## What the GPU really does
Nothing is pre-rendered: no textures, meshes, samples or video.

| Technique | Scenes |
|---|---|
| Persistent compute simulation | Mycelium (agents), Ink Storm (fluid with pressure solve), Turing Skin (Gray-Scott), Quantum Scroller (2D Schroedinger, 1 440 steps/s) |
| Reversible simulation | Time Mirror (leapfrog waves; swapping two buffers turns time round. Two seas run at once and are cross-faded while both are noise) |
| Statistical physics | Melting Point (lozenge tilings, heat-bath Glauber dynamics; found by bisection, 17 looks per pixel), Chimera (non-locally coupled phase oscillators with a small spread of speeds) |
| Magnetohydrodynamics | Solar Storm (resistive MHD on 96^3 cells, 60 steps/s, B from a vector potential; 393 216 plasma tracers that cool, condense and rain back; granules that stop where the field is strong) |
| Fluid simulation as input | Soap Opera (film thickness) |
| GPU photon mapping | Prism Engine (1 million spectral photons per frame) |
| Integrated field lines | Knotted Light (Bateman-Kedia null fields; the formula was checked against Maxwell's equations numerically) |
| Computed optics | Prism Engine (dispersion, Fresnel), Soap Opera (thin film), Laser Hall (tile-by-tile reflection off the ball, beams stop at what they hit) |
| Closed-form particles, no stored state | Strange Weather, snow in Nordlys |
| Raymarched distance fields | Ferro Heart, Glass Reef, Beat Tunnel, Turing Skin, Last Raster and Nordlys (height field) |

Since 6.1 the scenes that used to be modelled for looks run their own equations too: Rosensweig spikes as a Swift-Hohenberg equation under a
dipole field (Ferro Heart), Kuramoto-Sivashinsky granules, traced magnetic field lines and a field-rooted corona (Solar Forge), E x B charge-sheet
roll-up with Chapman emission layers over a landscape cut by stream-power erosion (Nordlys) and
3D smoke (Laser Hall). These older ones are reduced models, not full MHD: colours, gains and time scales are still set by eye.

Every frame is rendered 1 to 8 times at different sub-pixel offsets and instants inside a 180 degree shutter, which gives antialiasing
and motion blur together. The count follows the GPU time of each scene; resolution only drops below 100 % when one sample is too much.
On an HDR display the renderer follows the current macOS headroom, using Display P3 colours in an extended linear sRGB layer. Press H to compare with SDR. A GPU histogram tracks the 99.5th percentile. Highlights roll off along their original colour direction.
The renderer targets the display refresh rate up to 120 Hz. Resolution and samples follow GPU time. `--fps N` fixes another rate.
Low Power Mode limits macOS to 60 Hz. `--display` prints refresh rate and HDR headroom of each display.

Rays in Glass Reef start from a 640 x 360 cone-marching pre-pass; the gem in Prism Engine is cut analytically.

Scenes 24 and 25 rest on published science (Kedia et al. 2013 for the light knots, Visscher's leapfrog). As far as a web search in December 2026 could tell, neither had been used this way in a demo. The same goes for the four scenes new in 7.0: their mathematics is published
(time-reversed waves, anamorphosis, chimera states, the arctic circle theorem), and no demo, shader or visualiser doing this with it turned up.

Solar Storm (8.1) is taken from the separate SOLARSTORM simulator. No eruption is scripted: only the times at which flux tubes rise are chosen, so that the solver's answer
tends to fall on the cut. Tubes are several times larger than real active regions, and penumbra and spicules are drawn detail steered by the solved field.

The two scenes 40 and 41 were picked from twenty ideas; [docs/IDEAS.md](docs/IDEAS.md) says what was found about each and why the others were dropped.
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
- `Resources/scroller.txt` and `greetings.txt`: text for scenes 25 and 133.

## Copyright and permissions

Copyright © Ulf Bertilsson. No license granting reuse or redistribution is
included in this repository; contact the copyright holder for permission.

