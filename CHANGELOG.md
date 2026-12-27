# Changelog

## 14.2.0
- Ten new scenes, 185-194: Hochebene, Drehwurm, Punktflug, Turmstadt, Interferenz, Grossbuchstabe, Spiegelkabinett, Bandwerk, Ereignishorizont, Kreiseltanz (`Shaders/PJ_Sid3.metal`)
- Ten new three-voice SID tunes with hand-written melodies (`tools/make-sid-songs3.py`)
- 180 Quecksilber has larger drops and a closer camera; 175 Kugeltanz throws shadows on its floor
- Keys Control+Shift+A S D F G H J K L ;

## 14.1.0
- Ten new scenes, 175-184: Kugeltanz, Gummiwuerfel, Juliamenge, Brennglas, Glutnest, Quecksilber, Sternentor, Spiegelsee, Radkurven, Schwamm (`Shaders/PI_Sid2.metal`)
- Ten new three-voice SID tunes with their own drum patterns, bass figures and forms, adding ring modulation and hard sync (`tools/make-sid-songs2.py`)
- The SID filter's cutoff and resonance now follow measurements of libsidplayfp's 6581, so all SID tunes sound different from 13.2 and 14.0
- 167 Spielwalze shows the beats engraved on the drum; 168 Fallblatt fills two more rows of its board
- Keys Control+Shift+Z X C V B N M , . /

## 14.0.0
- Scene 174, Maximum: a cracktro in seven acts (`Shaders/PH_Maximum.metal`); run it alone with `--cracktro`
- Three layers a frame: ground, 262 144 particles computed on the GPU that re-form between acts, and glenz vectors, scopes, logo and scroller in front
- Its own 2½-minute three-voice SID tune with a sync lead and a key change for the last act (`Modules/174-maximum.sid`)

## 13.2.0
- Ten new scenes, 164-173: Kupferbalken, Laufschrift, Platine, Spielwalze, Fallblatt, Hoehenzug, Fadenspiel, Dominotag, Tintenfass, Drehbild (`Shaders/PG_Sid.metal`)
- Their music is ten three-voice SID cracktro tunes, real PSID files with their own 6502 player (`tools/sidplayer.asm`, `tools/make-sid-songs.py`)
- `Sources/Sid.h`: a 6510 and a 6581 (ADSR rate counter, combined waveforms, sync, ring, filter), compared by ear-free measurement against libsidplayfp
- Keys Option+Control+Shift+Z X C V B N M , . /

## 13.1.0
- Ten new scenes, 154-163: Wellenberg, Wellenrohr, Gitterwerk, Lochstreifen, Segmente, Woelbung, Pendelwerk, Kreisel, Rasterpunkt, Spiegelsaal (`Shaders/PF_Thx.metal`)
- Their music is ten native AHX (THX1) modules, four chip voices and no samples, played by the HivelyTracker replayer (`tools/make-thx-modules.py`)
- Waveforms in the pictures are the replayer's own
- Keys Option+Control+Shift+A S D F G H J K L ;

## 13.0.0
- Ten new scenes, 144-153, one night in Berlin: Turbine Hall, Untergrund, Plattenbau, Menge, Subdruck, Rille, Interferenz, Gitter, Rohrpost, Sechzehn (`Shaders/PE_Berlin.metal`)
- Ten new techno tracks for them, 126-141 BPM, ten-voice XM with rumble bass, dub stabs and breakdowns (`tools/make-berlin-modules.py`)
- Every picture is driven by the strikes of its own track
- Keys Option+Control+Shift+Q W E R T Y U I O P

## 12.5.0
- The 40k intro is a cracktro in twelve parts: a logo that drops in, sine scroller, copper bars, warp stars
- New psytrance track at 145 BPM, synthesised at start: kick and rolling bass, acid line through a resonant filter, chip arpeggios, supersaw pads and lead, snare rolls and risers into the drops, echo
- Two new scenes of 16384 blocks each, in the intro only: Colossus and Megalopolis (`intro40k/extra.metal`)

## 12.4.0
- HEPTALUX 40K (`intro40k/`, `./build40k.sh run`): the ten lift and shaft scenes as one packed executable of at most 40960 bytes. Its own synth and patterns, no files or samples; the shader is cut from the show's by `tools/make-40k.py`
- Airdrop: trees, limbs and canopies drawn with about half the vertices, coarser still for their shadows

## 12.3.0
- Deep Shaft cloned five times, 139-143: Hammer Shaft, Rifled Bore, Iris Gate, Shrapnel, Grinder
- Five harder ten-channel XM modules, 160-178 BPM: driven kick and snare, clipped bass, power chords (`tools/make-shaft-modules.py`)
- The pictures are driven by the notes as they play: the last kick, snare, hat, bass and lead are read from the module every frame. The shaft lurches a step on each beat, the camera takes the kick, the snare sends a red ring down the bore
- Deep Shaft and the other Lifts scenes, 134-138, react to the same hits
- Keys Option+Control+Shift+Z X C V B. MP3s and scores for the new scenes

## 12.2.0
- Lifts, cloned five times, 134-138: Shaft Bloom, Paternoster, Deep Shaft, Counterweight, Melt. Every voice is still a lift and every note a floor; the block at that floor turns red and steps out of line
- Real geometry with depth and four samples a pixel: 4096 bevelled blocks, and in Melt a skin of 98 000 triangles. Every eight beats they morph to the next of four shapes, each block on its own way, through a turbulent middle. Three cuts per scene
- Five new ten-channel XM modules, 100-150 BPM, written by `tools/make-lift-modules.py`
- They follow Lifts in the show. Keys Option+Control+Shift+F6 to F10
- MP3s and scores for the new scenes

## 12.1.0
- Airdrop rebuilt as real geometry with a depth buffer and four samples a pixel: canopies of sixteen billowing gores with lines and risers, men of fifteen pieces, four-engined transports with turning screws, hedgerow trees, farms, and shadows cast from those same meshes. Each man leaves a plane's door, falls, fills his canopy on his note, lands and lets the silk fold beside him. One compute pass a frame places the men and the camera. Four cuts, one of them close beside a jumper
- Scene cuts are sewn: the new scene is rolled on over the last frame of the old one behind a ragged edge with a black ink line, 0.75 s, the other way every second cut. The CRT collapse, blue flash and colour fringe are gone
- Module and tracker tunes fade out over the last third of a second, so a cut does not chop a note

## 12.0.0
- Forty-eight effects moved to a demo of their own: 1, 3, 6, 8, 10, 13, 16, 17, 20, 21, 23, 26, 27, 33, 35-39, 42, 44, 48, 50, 59-61, 65, 67, 68, 72, 75, 77, 79, 82, 84, 85, 89, 91, 98-100, 103, 104, 111, 114, 116, 123 and 126, with their tunes, modules, MP3s and scores
- The 85 that stay keep their numbers, keys and file names. A key whose scene has left does nothing
- The show is a list, `hx_show` in `Sources/Synth.c`. Names are in `Sources/Names.h`
- Shaders, simulations and buffers only the moved effects used are gone; `--module` uses Long Play as its picture

## 11.2.0
- Five scenes, 128-132, each with a new four-voice AHX module: Long Play, Organ, Signal Flags, Array, Airdrop. The modules use filter and pulse sweeps, an echo voice in the gaps of the drums, slides, a shuffled speed and a last verse transposed by the position list. Keys Option+Control+Shift+F1 to F5. Last Raster is now 133
- Lighter: the eight scenes over 8.3 ms in the 11.1 test (Lighthouse, Engine, Quarry, Five Fingers, Spillway, Music Box, Grand Action, Still Water). The crowd in Five Fingers and the comb of Music Box are found cell by cell and in their own slab instead of in the whole distance field
- Scores and MP3s for the new scenes

## 11.1.0
- `Scores/`: the music behind every MP3 as MIDI (128), as XM modules with instruments recorded from the synth (110), and the 18 original AHX, THX, HVL, MOD, STM, S3M, XM and IT files. `tools/export-scores.sh` writes them again

## 11.0.0
- A replayer for the original tracker formats: Soundtracker, ProTracker, StarTrekker, FastTracker MOD, STM, S3M, XM and IT, next to THX, AHX and HVL
- `--module FILE` plays your own module, looped, with any of the pictures 118-127
- Ten scenes, 118-127, each with an original module in another format: Music Box, Stone Choir, Ballistics, Grand Action, Container Port, Fireworks, Strip Chart, Lifts, Still Water, Typewriter. They are drawn from what the voices play and from the notes to come. Keys Option+Control+F1 to F10. Last Raster is now 128

## 10.5.0
- Ten forces, 108-117: Quarry, Starlings, Five Fingers, Mirror Room, Spillway, Cooling Towers, Spine, Chairoplane, Cantilever, Hourglass. Each with its own tune and MP3. Keys Option+Shift+F1 to F10. Last Raster is now 118
- New ways of drawing: exact grid walking (Quarry), layered cells steered by a density field (Starlings), up to twenty real reflections per ray (Mirror Room), and shadows that reach across a whole plaza

## 10.4.0
- Scenes 98–107 add ten kinetic prints, each with an original score and a separate 320 kbps MP3. Select them with Option+F1 through Option+F10. Last Raster moves to 108.
- Refined shared edge sharpening, grain in shadows, bloom and transition handling. Stabilized camera rays near the poles and fixed the last step of the shared ray marcher.
- Reduced sea intersection work in Lighthouse and skipped distant detail calculations in Giant and Engine.
- Added scene table checks and timed the Thunder preview to a lightning strike.

## 10.3.0
- Ten great works, 88-97: Archive, Engine, Launch, Stairwell, Mills, Press, Umbrellas, Card Stunt, Thunder, Sentence. Each with its own tune and MP3. Keys Shift+F1 to F10. Last Raster is now 98
- Fixed: the shared ray march threw away hits beyond 62 units. Distant geometry in the scenes from 52 on is solid now
- Lighthouse finds the sea with a stepped secant instead of a full march (28 ms in the 10.2 test). Lighter: Giant, Snake Charmer, Garden of Hours, Monoliths, Astrolabe

## 10.2.0
- Eight colossal scenes, 80-87, in ink and paper: Procession, Viaduct, Lighthouse, Two Cities, Pendulum, Bell, Black Sun, Giant. Each with its own tune and MP3. Keys F1 to F8. Last Raster is now 88

## 10.1.0
- New art direction for the whole show: ink, ash and paper with one accent per scene (red, ochre, Klein blue or none), matte materials, hard light, no neon
- Scenes 72-79 redrawn from scratch; 52-71 recoloured and relit
- Scenes 1-51 and 80 are separated into inks in the final pass. Prism, soap film, aurora, sun and the other scenes whose colour is physics keep theirs
- Final pass: far less bloom, no chromatic aberration outside cuts, almost no kick zoom, harder contrast, film grain, plain title cards

## 10.0.0
- Real AHX/THX music: eight original four-channel modules in Modules/, played by the HivelyTracker replayer (BSD) and heard dry
- Eight new scenes, 72-79, drawn from the modules' own voices: Lathe, Glenz, Kefrens Silk, Snake Charmer, Six Planes, Minterms, Tracker, Slow Sound. Keys Option+Control+Shift+1 to 8. Last Raster is now 80
- Kick, snare, hat, bass and lead sync in those scenes comes from the module's pattern data
- Lighter: Garden of Hours, Monoliths, Astrolabe and Manifesto, the four that missed 120 fps in the 9.2 test

## 9.2.0
- Ten monumental scenes, 62-71: Nave, Monoliths, Leviathan, Babel, Ink Mountain, Worldbreak, Silk, Astrolabe, Manifesto, Ten Thousand Lanterns. Each with its own tune and MP3. Keys Option+Control+1 to 0. Last Raster is now 72
- tools/check-shaders.py: `build.sh test` now stops on duplicate or missing shader entry points
- Lighter marches in Garden of Hours, Light in the Wind, Speaker Wall and In Mesh, the four scenes that missed 120 fps in the 9.1 test

## 9.1.0
- Ten house scenes, 52-61, in the spirit of the farbrausch school: Type Foundry, Speaker Wall, Trench Run, In Mesh, Domino Day, Cable Salad, Robot Chorus, Rubber, One Sheet, One Seed. All original designs, all fragment shaders, each with its own tune. Keys Option+Shift+1 to 0. Last Raster is now 62
- Shaders/N0_House.metal: shared templated march, normal, shadow, occlusion and studio light
- Ten more MP3s in Soundtrack/; export.sh and the HDR test cover 42-61

## 9.0.0
- Ten studies join the show at 42–51. Each has a new score. Last Raster closes the loop at 52.
- Added ten full-length MP3s and an offline renderer for any range of scenes.
- Moved Near Miss geometry to a Metal compute pass. Fixed the undefined phase of unlit One Way Light sites.
- Added a local histogram per threadgroup, colour-preserving HDR highlights and a half-float output test.
- Fixed bass and lead rests, aligned scene boundaries and reduced repeated score lookups. Added transport and sync tests.

## 8.4.0
- Three Lamps (38, key P), Light in the Wind (39, Q), Tails of Tomorrow (40, W), One Way Light (41, E). Last Raster is now 42, key [
- docs/IDEAS.md: the twenty ideas they were chosen from, and what was found about each
- One Bit: no more white flares on atoms near the wall
- Garden of Hours: shorter and fewer steps through the page and the thread
- The self-test photographs Do Not Look with its eye open

## 8.3.0
- Do Not Look (36), key U: grows only where nobody is looking
- One Bit (37), key O: a bit-reversible collision of 62 216 atoms, run back to its start exactly, and then with one bit changed
- Garden of Hours: flowers are laid out once per frame and rays search before they shade; same picture
- Last Raster is now 38, key P

## 8.2.0
- Garden of Hours (35): a garden where time itself is knotted, with its own tune in 3/4; key Y. Last Raster is now 36, key U
- Concrete: the city is kept as a distance volume plus a table of cubes, rebuilt on the GPU every frame; half the steps per ray and no trigonometry inside the loop

## 8.1.0
- Solar Storm (34): the SOLARSTORM plasma solver as a scene with its own tune; two eruptions, nine instruments, a cut every two bars; key T. Last Raster is now 35, key Y
- Concrete: tower data is looked up once per block, rays jump over roofs, cubes are tested against a sphere before any trigonometry. Same geometry, checked against a brute-force tracer; far walls that used to go missing are back

## 8.0.0
- Concrete (32) and Operators (33): two original scenes in the spirit of farbrausch, with tunes; Last Raster is now 34; keys K and T
- Up to native resolution (the limit was 2560 x 1440): pixels come first, extra samples second
- Contrast-adaptive sharpening after scaling
- Ink Storm, Soap Opera and Nordlys carry their dye at 1920 x 1080, Melting Point has 96 cubes a side
- Link-time optimisation and Apple-silicon tuning for the CPU side; the I overlay shows CPU (C) and GPU (G) time per frame

## 7.0.0
- Time Mirror (28): words in liquid metal scatter into noise, time reverses, and the noise focuses into the next word
- Two Truths (29): one cloud of sparks, two words, each readable from a single direction
- Chimera (30): a wall of coupled mirrors where order and chaos coexist
- Melting Point (31): a melting crystal whose frozen rim obeys the arctic circle theorem
- Four new tunes; Last Raster is now scene 32; keys V B N J pick 29-32

## 6.2.1
- 120 Hz on every scene: frames are paced by the display itself (CADisplayLink, macOS 14+) and the rate is never lowered; resolution and samples adapt instead. 6.2.0 left most scenes at 60
- At 100 Hz and up, neighbouring frames sample different points of each pixel, so the eye sees twice the anti-aliasing
- HDR: a GPU light meter follows each scene's highlights and sets the curve so that they use the headroom the display has at that moment
- `I` shows frame rate, resolution, samples, GPU time and HDR headroom, also in full screen; `--display` prints what each display can do
- Quality control ignores the warm-up of a scene's simulation and no longer pumps between two levels

## 6.2.0
- HDR: the tone curve now runs up to the brightest white the display offers (up to 8 x SDR white) instead of stretching a finished SDR picture, and colours are read as Display P3
- 120 Hz: on a ProMotion display each scene runs at the full refresh rate if it can do so at full resolution with two samples per pixel, else at 60 with more samples; --fps N fixes the rate
- Sync: the time from drawing to glass is measured and the picture is drawn for the instant it will be seen
- Beat Tunnel: steps end exactly on cell walls, the empty core is skipped in a 640 x 360 pass, the normal is computed once (6.1.0 had made this scene slower, not faster)
- Curved City: 4 folds of the tiling per pixel instead of 12. Fivefold Sea: 1 trigonometric call per wave and step instead of 4. Midnight: one smoke cloud lit by all bursts
- Raster Horizon: second-order light paths, more accurate with a third fewer steps
- Self test counts the scenes that fit 120 fps

## 6.1.0
- Ferro Heart: spikes are now a real surface instability, a Swift-Hohenberg equation on the sphere driven by three orbiting dipoles
- Solar Forge: granules from the Kuramoto-Sivashinsky equation, sunspots where the magnetic field stops them, loops traced along the field, corona rooted in the cells below
- Nordlys: aurora from a 2D plasma whose charge sheets shear and roll up, Chapman emission layers, mountains carved by river erosion at start-up
- Laser Hall: fog is a 3D smoke simulation with two fog machines and fans
- Biolume: light diffuses through the flesh in a 3D solve
- Beat Tunnel: exact block normals

## 6.0.0
- Four new scenes with their own tunes: Knotted Light, Quantum Scroller, Magic Window, Living Liquid
- Cone-marching pre-pass for Glass Reef, 120-Cell and Fivefold Sea; Prism Engine cuts its gem analytically and traces four times as many photons
- A S D G jump to scenes 25-28; Last Raster stays the finale

## 5.0.2
- Laser Hall: 5.0.1 made it slower still (64 ms). Beam cores are now instanced ribbons and all soft light comes from the 640 x 360 pass, so no full-resolution pixel loops over the beams
- Self test reports compute, scene and post time separately, best of five, and flags scenes over the 60 fps budget

## 5.0.1
- Laser Hall: attempted fix for a slowdown introduced in 5.0.0 (25 to 44 ms on M1 Pro); haze and reflections move to a 640 x 360 compute pass, beam cores stay at full resolution

## 5.0.0
Audit: shortcuts replaced by the real thing.
- All scenes: 1-8 full samples per pixel, jittered in space and time (antialiasing + motion blur), adaptive per scene; HDR output on XDR displays (H toggles)
- Prism Engine: spectral GPU photon mapping; the gem now casts a shadow, caustics and spectra on a floor
- Singing Sand: persistent simulation of 600 000 grains that are thrown by the plate, instead of solving for the lines
- Laser Hall: beams set up in a compute pass, stopped by the ball and the room; wall spots are true mirror-tile reflections, not random dots
- Infinite Clock: a planetary gear train that actually meshes
- Soap Opera: film stirred by the fluid simulation; bubbles depth-sorted
- Nordlys: snow is 9 000 flakes in 3D with depth of field, not a 2D overlay
- Ink Storm: Catmull-Rom dye advection
- Raster Horizon: gravitational redshift and colour shift; Last Raster: cubes cast shadows
- README lists what is simulated and what is only modelled

## 4.0.0
- Eight new scenes with their own tunes: Fivefold Sea, Poles and Zeros, Turing Skin, Laser Hall, Infinite Clock, Other Side, Soap Opera, Midnight
- Last Raster moves to 24 and stays the finale
- Z X C jump to scenes 13-15, Shift+1-9 to scenes 16-24

## 3.0.0
- Four new scenes with their own tunes: Biolume, Strange Weather, Solar Forge, Last Raster
- Nordlys and 120-Cell reworked for speed: bounded terrain march and shared aurora warp; an exact eight-round H4 fold
- `Resources/greetings.txt` holds the text for scene 16; Z X C V jump to scenes 13-16

## 2.1.0
- Sound works on Multi-Output and aggregate devices, and follows device changes while running
- Picture timing uses the time each buffer reaches the device plus the slowest member's latency
- `--device`, `--list-devices`, and `,` / `.` to nudge the picture against the sound
- Fixed: jumping to a scene could flash the previous one

## 2.0.0
- Five new scenes: Singing Sand, Ink Storm, 120-Cell, Nordlys, Beat Tunnel
- Each scene has its own tune: tempo, meter, key, chords, patterns and timbres
- Sync data comes from the score: kick, snare, hat, bass, arp, lead, chord, plus a 3.2 s history so beats travel through the picture
- New voices: FM, acid and reese bass, bells, stabs, supersaw, whistle, reverb
- Self test covers 12 scenes and writes `scene01.png` to `scene12.png`

## 1.0.0
- Seven scenes, one 125 BPM soundtrack, HDR post chain, self test, live shader reload
