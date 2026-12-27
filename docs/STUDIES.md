# Ten studies for HEPTALUX 9

Start with `./build.sh run --window --scene 42`. Hold Option and press a number from 1 through 0 to change study. L repeats the current piece.

| Scene | Full stereo MP3 | Seconds | Source LUFS | GPU ms |
|---|---|---:|---:|---:|
| 42 | [Missing Drum](../Soundtrack/42-missing-drum.mp3) | 45.714 | -13.1 | 2.20 |
| 43 | [Borrowed North](../Soundtrack/43-borrowed-north.mp3) | 37.895 | -12.8 | 2.40 |
| 44 | [Third Shore](../Soundtrack/44-third-shore.mp3) | 48.0 | -12.8 | 2.43 |
| 45 | [After the Undo](../Soundtrack/45-after-the-undo.mp3) | 34.286 | -12.8 | 2.03 |
| 46 | [Wild Type](../Soundtrack/46-wild-type.mp3) | 35.294 | -12.9 | 1.25 |
| 47 | [Second Rain](../Soundtrack/47-second-rain.mp3) | 34.595 | -12.9 | 2.46 |
| 48 | [Quorum](../Soundtrack/48-quorum.mp3) | 40.0 | -12.9 | 2.67 |
| 49 | [Near Miss](../Soundtrack/49-near-miss.mp3) | 36.61 | -12.8 | 2.10 |
| 50 | [Buried Bells](../Soundtrack/50-buried-bells.mp3) | 44.138 | -12.9 | 2.37 |
| 51 | [Three Endings](../Soundtrack/51-three-endings.mp3) | 44.651 | -13.0 | 2.44 |

The new section lasts 6 minutes 41 seconds. Each piece has its own bass pattern, lead, chord progression, drum masks and instrument entries. The lead gains a stereo overtone through the middle of each arrangement. The last section drops kick and closed hats for a bar in scenes 43–51. The synth and picture read the same hit masks, including fills and kick changes.

Loudness was measured on isolated 48 kHz renders before MP3 encoding. GPU times are the best of five one-sample offscreen renders on an M1 Pro at 1920 × 1080, including post. These measurements cover selected frames. Performance varies with display size, sampling and scene time.

### 42 · Missing Drum

Follow the white hand. The kick punches out a membrane. The pattern changes every four bars, leaving two or three membranes sounding visually on the rests. For slot i, the age is (beat − i) modulo 5. Sample the kick just after that onset, with an offset of 0.075 beats to avoid interpolating across the leading edge. At 105 BPM the whole bar fits inside the 3.15 seconds addressable by ago(). Slowing this piece below about 95 BPM would require a longer history or a separate hit mask.

### 43 · Borrowed North

A flock flies around a globe, each wing trying to keep its original heading. Follow the seam where the white tips pass. After twelve beats the birds are home, but their wings point elsewhere. For latitude φ and unwrapped longitude λ, the tangent angle relative to east is −λ sin φ. Its derivative cancels the turning of the local east/north basis. Each new lap adds −2π sin φ. The arpeggio changes the wingspan. The coloured ribbons and relief exaggerate that transported frame.

### 44 · Third Shore

Teal and copper islands grow where two tides disagree about what is underwater. The kick reaches one tide from the left, the lead reaches the other from the right. Both move over the same relief. For signed flood heights A and B the land condition is AB < 0. Relief bands follow min(|A|, |B|). Look for pinches of gold where both zero contours meet and the two colours exchange territory.

### 45 · After the Undo

A silk print tries to erase a dance. Slide rows with x ← x + a sin(3y), then columns with y ← y + b sin(3x). Repeat with −a and −b in that same order. The second pair samples coordinates the first pair already moved. Each shear has unit determinant, so the residual folds preserve area before projection. At four-bar boundaries a vanishes and the grid straightens. Reversing the order of the negative commands would erase the effect.

### 46 · Wild Type

Fly into the empty space in UNTAMED. Every unprinted cell has room for a whole new letter. A printed cell stops the descent. The next index is (parent + column + 3 row + 1 + chord) modulo 7. A chord change can rewrite every generation below the first while leaving the headline untouched. Four levels of the built-in bitmap alphabet fit in a single fragment pass.

### 47 · Second Rain

An entire spray arrives together although its drops left at different times. Each lane picks a deadline one to three beats from the start of its emission window. For a drop leaving at e and due at D, use t = (beat − e)/(D − e). The height 4Ht(1 − t) hits zero at both ends. Its effective downward acceleration is 8H/(D − e)² in beat units. Each packet carries short samples of earlier positions. The reflection is a stylised mirrored copy. The blue launch and red arrival are easiest to follow from the default view.

### 48 · Quorum

Seven transmitters cross a chamber. The fourth signal to arrive owns each patch of floor. Sort the seven distance-plus-delay pairs at the pixel. Hue comes from the middle entry, white outlines from its separation from the third and fifth, and hot orange junctions from all three nearly agreeing. Delayed kicks change the order. A distant source can redraw the room without ever passing close to the camera.

### 49 · Near Miss

A blue string spans the air between two discs. At contact it disappears. An orange string grows across the overlap at right angles to its predecessor. For centre distance L and radii r and s, the common chord sits at x = (L² + r² − s²)/(2L) from the first centre. Its half-length is √(r² − x²). The arpeggio bows the line while both endpoints stay fixed. The kick swells the discs. Distant and nested pairs stay silent.

### 50 · Buried Bells

A stack of 23 transparent survey plates hangs over three instruments. Watch the lowest plate catch the kick before its neighbours. Each sample reads kick, snare or lead at a delay of 1.07 times the three-dimensional distance from its source. For a pulse of age t at vertical separation h, the ideal ring radius is √((t/1.07)² − h²) once the front reaches the plate. Cubing the envelopes sharpens the advancing edges. The layers are additive and the finite history limits their reach.

### 51 · Three Endings

Track one colour for three laps. A single revolution of the driver hands each colour to the next position. The shader carries an unwrapped argument a and constructs three roots of exp(ia)d using angles (a + arg d + 2πk)/3. The small generating circle d stays strictly in the right half-plane, so its local argument has no branch jump. Eight beats advance the roots one seat, twenty-four restore them. The fan behind each tip spans 3.2 beats. Depth, camera motion and kick displacement decorate the roots, so the screen image can differ on return.

## Renderer and checks

[The fragment studies](../Shaders/M1_Studies.metal) use the shared fullscreen pass. For Near Miss, a compute thread solves each of 36 pairs once per shutter sample. Each 2048-byte slice holds the discs, endpoints, normals, power and culling bounds. The fragment stage skips empty or distant pairs. [The point studies](../Shaders/M2_Dust.metal) calculate positions in the vertex stage for up to 524,288 vertices. All ten reconstruct their state from the score.

Run `./build.sh test` for the score checks, scene captures and GPU timings. Add `--scene 49` to restrict the GPU pass to one scene. Run `./build.sh hdr` to read back half-float render targets for scenes 42–117. At 1×, 2×, 4× and 8×, the test checks finite colour values and peak bounds in display primaries, and looks for highlights above SDR white when available. This is an offscreen check. Actual panel brightness depends on macOS and the display.
