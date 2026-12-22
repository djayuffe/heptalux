# Changelog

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
