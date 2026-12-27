# The music as files

One MIDI file for each of the 143 scenes, and a tracker module for each. The numbers and names are those of the MP3s in `Soundtrack/`.

| Folder | Scenes | What it is |
|---|---|---|
| `Original/` | 72-79, 118-132, 134-143 | The modules the show itself plays: AHX, THX, HVL, MOD, STM, S3M, XM, IT |
| `XM/` | 1-71, 80-117, 133 | FastTracker 2 modules exported from the score tables. The instruments are recorded from the show's synth, one part at a time |
| `MIDI/` | 1-143 | Format 1, 480 ticks to a beat, General MIDI drums on channel 10, one track to a part |

The scenes in `XM/` were never made in a tracker: the show plays them live from tables in `Sources/Synth.c`. The exports have the same notes, tempo and
length. They do not have its reverb, its stereo echo (one repeat of the lead is written out), the pumping under the kick, or filters that move through
a whole song. MIDI for scenes 72-79, 118-132 and 134-143 is read from what the voices played, so arpeggios appear as chords.

    ../tools/export-scores.sh                         # write everything again
    ../build.sh run --module "$PWD/XM/88-archive.xm" --scene 123      # play one with another picture
