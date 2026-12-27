#!/usr/bin/env python3
"""Writes the eight AHX modules (Modules/*.ahx, THX1 format, 4 channels) and Sources/ModuleData.h.
All sound is AHX synthesis: no samples, only waveforms, performance lists, filters and pulse width."""
import os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
TRI, SAW, SQR, NOI = 1, 2, 3, 4
KICK, SNARE, HAT, OPEN, BASS, MIN, MAJ, SUS, LEAD, LEAD2 = range(1, 11)      # the synth reads these numbers for the picture
WL = {BASS: 4, MIN: 3, MAJ: 3, SUS: 3, LEAD: 3, LEAD2: 3}
QUAL = {"m": MIN, "M": MAJ, "s": SUS}

def ins(vol, wl, env, plist, speed=1, sq=(32, 63, 1), flt=(1, 31, 4), vib=(0, 0, 0), cut=0, m=1):
    a, av, d, dv, s, r, rv = env
    f = lambda x: max(1, min(255, x * m))
    lo, hi, fs = flt
    b = [vol, (fs & 31) << 3 | wl, f(a), av, f(d), dv, f(s), f(r), rv, 0, 0, 0, (fs & 32) << 2 | lo, min(255, vib[0] * m),
         (0x80 if cut else 0) | cut << 4 | vib[1], max(vib[2] // m, 1) if vib[2] else 0, sq[0], sq[1], sq[2], hi, min(255, speed * m), len(plist)]
    code = lambda x: {12: 6, 15: 7}.get(x, x)
    for note, fixed, wave, fa, pa, fb, pb in plist:
        if fa in (1, 2): pa = max(1, pa // m)
        if fb in (1, 2): pb = max(1, pb // m)
        w = code(fb) << 5 | code(fa) << 2 | wave >> 1
        b += [w, (wave & 1) << 7 | fixed << 6 | note, pa, pb]
    return bytes(b)

def bank(m, grit, bright):
    chord = lambda a, b: [(1, 0, SQR, 3, 0x20 + grit, 4, 1), (a, 0, 0, 0, 0, 0, 0), (b, 0, 0, 0, 0, 0, 0), (13, 0, 0, 0, 0, 0, 0), (1, 0, 0, 5, 1, 0, 0)]
    ce = (1, 46, 10, 22, 6, 14, 0)
    return [("kick", ins(64, 5, (1, 64, 6, 48, 2, 8, 0), [(48, 1, NOI, 0, 0, 0, 0), (56, 1, TRI, 2, 0x50, 0, 0), (46, 1, TRI, 2, 0x60, 0, 0), (38, 1, TRI, 2, 0x18, 0, 0)], m=m)),
            ("snare", ins(58, 5, (1, 64, 5, 34, 2, 9, 0), [(57, 1, TRI, 0, 0, 0, 0), (52, 1, NOI, 0, 0, 0, 0), (50, 1, TRI, 0, 0, 0, 0), (56, 1, NOI, 0, 0, 0, 0), (54, 1, NOI, 0, 0, 0, 0)], m=m)),
            ("hat", ins(26, 4, (1, 64, 2, 8, 1, 2, 0), [(60, 1, NOI, 0, 0x32, 0, 0)], m=m)),
            ("open hat", ins(28, 4, (1, 64, 6, 26, 1, 6, 0), [(60, 1, NOI, 0, 0x30, 0, 0)], m=m)),
            ("bass", ins(60, WL[BASS], (1, 64, 8, 44, 20, 5, 0), [(1, 0, SAW if grit > 8 else SQR, 0, bright, 4, 0x11), (1, 0, 0, 0, 0, 0, 0)], sq=(20, 50, 2), flt=(bright // 2 + 2, bright + 10, 3), cut=1, m=m)),
            ("minor arp", ins(38, WL[MIN], ce, chord(4, 8), sq=(12, 56, 2), m=m)),
            ("major arp", ins(38, WL[MAJ], ce, chord(5, 8), sq=(12, 56, 2), m=m)),
            ("sus arp", ins(38, WL[SUS], ce, chord(6, 8), sq=(12, 56, 2), m=m)),
            ("lead", ins(50, WL[LEAD], (1, 64, 12, 42, 60, 12, 0), [(13, 0, SQR, 3, 0x28, 4, 1), (1, 0, 0, 0, 0, 0, 0)], sq=(16, 60, 1), vib=(14, 3, 10), m=m)),
            ("glass lead", ins(52, WL[LEAD2], (1, 64, 16, 30, 30, 16, 0), [(13, 0, SAW, 0, 30, 4, 0x10), (13, 0, TRI, 0, 0, 0, 0), (1, 0, SAW, 0, 22, 0, 0)], flt=(10, 31, 5), vib=(10, 2, 9), m=m))]

# name, multiplier, speed, key (midi), progression, bass, arp rhythm, drums, fill, lead A, lead B, instrument, grit, filter, phrases
# lead: one token per eighth, semitones over the key; '.' holds, '-' is silence
SONGS = [
 ("LATHE", 1, 7, 57, "0m -4M 3M -2M", "0..0..o.0..0o.7.", "x.x..x.x..x.x.x.", "k..h.h.hs..h.kho", "k..h.k.hs.s.ksss",
  "12 . . 15 14 . 12 .  8 . 12 . 15 . . .  19 . . 17 15 . 14 .  14 . 10 . 14 . 17 .", "24 . 22 . 19 . . .  20 . 19 . 15 . . .  19 . 15 . 12 . 15 .  17 . 14 . 10 . 14 .", LEAD2, 4, 22, 4),
 ("GLENZ", 1, 5, 52, "0m 3M -2M 5m", "0.0o0.0o0.0o0o7o", "x..x..x.x..x..x.", "k.hok.hos.hok.ho", "k.hos.hok.sss.ss",
  "12 15 19 15 24 . 22 .  19 22 27 22 26 . 24 .  22 . 17 14 10 . 14 17  17 20 24 20 24 . 26 27", "31 . 27 . 24 . 19 .  27 . 26 . 22 . 19 .  26 . 22 . 17 . 22 .  24 26 27 29 27 . 24 .", LEAD, 10, 26, 5),
 ("KEFRENS SILK", 1, 6, 48, "0m 5m -4M -2M", "0..00..o..0.7.o.", "..x...x...x..x.x", "k.h.s.hhk.k.s.ho", "k.h.s.hhk.s.s.ss",
  "12 . . . 15 . 14 12  17 . . . 20 . 19 17  15 . . 12 8 . 12 .  14 . . 10 14 . 17 .", "24 . 19 . 15 . 19 .  24 . 20 . 17 . 20 .  27 . 24 . 20 . 24 .  26 . 22 . 17 . 14 .", LEAD, 6, 20, 4),
 ("SNAKE CHARMER", 2, 11, 53, "0M -3m 5M 7M", "0.o.0.o.0.o.7.o.", "x..x.x..x..x.x..", "k.h.s.h.kkh.s.h.", "k.h.s.h.kss.ssss",
  "16 . 19 . 24 . 19 .  21 . 16 . 12 . . .  17 . 21 . 24 . 29 .  26 . 23 . 19 . . .", "28 26 24 . 19 . 24 .  28 26 24 . 21 . 16 .  29 28 26 . 24 . 21 .  23 . 26 . 31 . 26 .", LEAD, 3, 28, 4),
 ("SIX PLANES", 2, 13, 55, "0m -4M 5m 3M", "0.....0...o...7.", "x...x.x...x...x.", "k...s..kh.k.s.h.", "k...s..k..k.s.ss",
  "19 . . . . . 17 15  15 . . . 12 . . .  17 . . . 20 . 24 .  22 . . 19 15 . . .", "24 . . 22 . . 19 .  20 . . 19 . . 15 .  24 . . 20 . . 17 .  22 . 19 . 15 . 19 .", LEAD2, 2, 18, 4),
 ("MINTERMS", 3, 17, 45, "0m 1M 0m -2m", "00o00o0000o0o00o", "..x...x...x...x.", "k.hhk.hsk.hhk.sh", "k.hhk.hsk.sskssk",
  "12 - 12 13 - 12 - 7  13 - 13 17 - 13 - 8  12 - 12 15 - 12 - 7  10 - 13 - 17 - 13 -", "24 . 19 . 12 . . .  25 . 20 . 13 . . .  24 . 19 . 15 . 12 .  22 . 17 . 13 . 10 .", LEAD, 14, 24, 4),
 ("TRACKER", 1, 6, 57, "0m 3M -2M -4M", "0.0.o.0.0.0.o.7.", "x.xx.x.xx.xx.x.x", "k.h.s.h.k.k.s.ho", "k.h.s.h.kks.s.ss",
  "12 . 19 . 24 . 22 19  15 . 19 . 27 . 26 22  14 . 17 . 22 . 24 26  24 . 20 . 15 . 12 .", "31 . 27 . 24 . 27 .  31 . 27 . 22 . 19 .  29 . 26 . 22 . 17 .  27 . 24 . 20 . 24 26", LEAD, 7, 23, 4),
 ("SLOW SOUND", 1, 8, 50, "0M -3m 5M -5s", "0.....0.....7...", "x.....x.....x...", "k.....h.s.....h.", "k.....k.s...s.ss",
  "16 . . . 14 . 12 .  9 . . . 12 . 16 .  17 . . . 21 . 19 .  19 . . . 14 . . .", "24 . . . 28 . 26 .  24 . . . 21 . 16 .  21 . . . 24 . 29 .  26 . . . 23 . 19 .", LEAD2, 0, 16, 3)]

NUMBER = [72, 73, 74, 75, 76, 77, 78, 79]        # the scenes they belong to

def build(song):
    name, m, speed, key, prog, bass, arp, drums, fill, A, B, lead, grit, bright, phrases = song
    prog = [(int(x[:-1]), QUAL[x[-1]]) for x in prog.split()]
    note = lambda midi, i: next(n for n in (midi + 1 - 12 * (5 - WL[i]) + o for o in (0, 12, -12, 24, -24)) if 1 <= n <= 48)
    row = lambda n=0, i=0, fx=0, p=0: bytes([n << 2 | i >> 4, (i & 15) << 4 | fx, p])
    tracks, order = [row() * 64], []
    def add(rows):
        t = b"".join(rows)
        if t not in tracks: tracks.append(t)
        return tracks.index(t)
    for ph in range(phrases):
        last = ph == phrases - 1
        c = [[], [], [], []]
        tune = (A if ph % 2 else B).split() if ph else None
        for bar in range(4):
            root, q = prog[bar]
            low = key + root - (12 if key + root >= 45 else 0)
            while low < 33: low += 12
            for s in range(16):
                r = bar * 16 + s
                b = bass[s]
                off = {"0": 0, "o": 12, "7": 7, "3": 3}.get(b)
                c[0].append(row() if off is None else row(note(low + off, BASS), BASS))
                c[1].append(row(note(key + root + (12 if key + root < 52 else 0), q), q) if arp[s] == "x" else row())
                t = tune[r // 2] if tune and r % 2 == 0 else "."
                c[2].append(row() if t == "." else row(0, 0, 12, 0) if t == "-" else row(note(key + int(t), lead), lead))
                d = (fill if bar == 3 else drums)[s]
                if ph == 0 and bar < 2 and d in "s": d = "h"
                n = {"k": KICK, "s": SNARE, "h": HAT, "o": OPEN}.get(d)
                c[3].append(row() if n is None else row(25, n))
        if ph == 0: c[2] = [row()] * 64
        if ph == 0: c[2][0] = row()
        c[2] = list(c[2])
        if ph == 0: c[0][1] = row(0, 0, 15, speed) if c[0][1] == row() else c[0][1][:1] + bytes([c[0][1][1] & 0xF0 | 15, speed])
        order += [add(x) for x in c]
    # the speed has to hold from the very first row
    first = bytearray(tracks[order[0]]); first[1] = first[1] & 0xF0 | 15; first[2] = speed
    if order.count(order[0]) == 1: tracks[order[0]] = bytes(first)
    else: tracks.append(bytes(first)); order[0] = len(tracks) - 1
    I = bank(m, grit, bright)
    body = b"".join(bytes([t, 0]) for t in order) + b"".join(tracks[1:]) + b"".join(d for _, d in I)
    head = 14 + len(body)
    text = b"\0".join(x.encode() for x in ["HEPTALUX " + name] + [n for n, _ in I]) + b"\0"
    return b"THX\1" + head.to_bytes(2, "big") + (0x8000 | (m - 1) << 13 | phrases).to_bytes(2, "big") + b"\0\0" + bytes([64, len(tracks) - 1, len(I), 0]) + body + text

if __name__ == "__main__":
    out = ["/* Written by tools/make-ahx.py. The same bytes as Modules/ *.ahx. */"]
    for i, s in enumerate(SONGS):
        if not s: continue                       # moved to another demo; the places of the rest stay
        d = build(s)
        fn = "%02d-%s.ahx" % (NUMBER[i], s[0].lower().replace(" ", "-"))
        open(ROOT + "/Modules/" + fn, "wb").write(d)
        out.append("static const unsigned char kAHX%d[%d] = {%s};" % (i, len(d), ",".join(map(str, d))))
        print(fn, len(d), "bytes, %.2f BPM, %d bars" % (750.0 * s[1] / s[2], s[14] * 4))
    out.append("#define HX_MODULES %d" % len(SONGS))
    out.append("static const struct { const unsigned char *d; int n, mult, speed, rows; } kModules[HX_MODULES] = {%s};" % ", ".join("[%d] = {kAHX%d, %d, %d, %d, %d}" % (i, i, len(build(s)), s[1], s[2], s[14] * 64) for i, s in enumerate(SONGS) if s))
    open(ROOT + "/Sources/ModuleData.h", "w").write("\n".join(out) + "\n")
