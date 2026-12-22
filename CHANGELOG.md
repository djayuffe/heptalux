# Changelog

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
