#!/usr/bin/env python3
"""Writes the five AHX modules of scenes 128-132 (THX1, four voices, no samples). More of the chip than in make-ahx.py: filter and
pulse sweeps that run through a note, organ stops made of octaves, an echo voice in the gaps of the drums, slides, a shuffled
speed, and a last verse a tone higher that is only a transposed position list."""
import importlib.util, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("ahx", os.path.join(ROOT, "tools", "make-ahx.py")); ahx = importlib.util.module_from_spec(spec); spec.loader.exec_module(ahx)
TRI, SAW, SQR, NOI = 1, 2, 3, 4
KICK, SNARE, HAT, OPEN, BASS, MIN, MAJ, SUS, LEAD, STAB, ECHO, PLUCK, ORGAN, SWEEP = range(1, 15)          # 1-5, 6-8 and 9 up mean the same as in the other modules
WL = {BASS: 4, MIN: 3, MAJ: 3, SUS: 3, LEAD: 2, STAB: 2, ECHO: 2, PLUCK: 2, ORGAN: 2, SWEEP: 2}
QUAL = {"m": (MIN, 4, 8), "M": (MAJ, 5, 8), "s": (SUS, 6, 8)}

def bank(m, s):
    ins, g, br = ahx.ins, s["grit"], s["bright"]; st = (1, 0, 0, 0, 0, 0, 0)
    ch = lambda a, b: [(1, 0, s["arpwave"], 3, 0x18 + g, 4, 1), (a, 0, 0, 0, 0, 0, 0), (b, 0, 0, 0, 0, 0, 0), (13, 0, 0, 0, 0, 0, 0), (1, 0, 0, 5, 1, 0, 0)]; ce = (1, 48, 8, 26, s["arphold"], 12, 0); A = lambda a, b: ins(s["arpvol"], 3, ce, ch(a, b), sq=(10, 58, 3), flt=(8, 31, 3), speed=s["arpspeed"], m=m)
    return [("kick", ins(64, 5, (1, 64, 5, 52, 2, 9, 0), [(60, 1, NOI, 0, 0, 0, 0), (58, 1, TRI, 2, 0x58, 0, 0), (48, 1, TRI, 2, 0x70, 0, 0), (38, 1, TRI, 2, 0x20, 0, 0)], m=m)),
            ("snare", ins(60, 5, (1, 64, 4, 40, 2, 10, 0), [(56, 1, TRI, 0, 0, 0, 0), (55, 1, NOI, 0, 0, 0, 0), (49, 1, SQR, 0, 0, 0, 0), (58, 1, NOI, 0, 0, 0, 0), (56, 1, NOI, 0, 0x34, 0, 0)], m=m)),
            ("hat", ins(24, 4, (1, 64, 2, 6, 1, 2, 0), [(60, 1, NOI, 0, 0x34, 0, 0)], m=m)),
            ("open hat", ins(26, 4, (1, 64, 7, 28, 1, 7, 0), [(60, 1, NOI, 0, 0x31, 0, 0)], m=m)),
            ("rubber bass", ins(62, 4, (1, 64, 6, 46, 24, 5, 0), [(1, 0, s["basswave"], 0, br, 4, 0x11), (13, 0, 0, 0, 0, 0, 0), (1, 0, 0, 0, 0, 0, 0)], sq=(16, 54, 3), flt=(3, br + 6, s["bassflt"]), cut=1, m=m)),
            ("minor arp", A(4, 8)), ("major arp", A(5, 8)), ("open arp", A(6, 8)),
            ("sync lead", ins(54, 2, (1, 64, 10, 44, 70, 14, 0), [(1, 0, SQR, 3, 0x30, 4, 0x11), (13, 0, 0, 0, 0, 0, 0), (1, 0, 0, 0, 0, 0, 0)], sq=(12, 60, 2), flt=(14, 31, 2), vib=(16, 3, 9), m=m)),
            ("brass stab", ins(52, 2, (2, 64, 10, 30, 8, 10, 0), [(1, 0, SAW, 0, 10, 4, 0x10), (1, 0, 0, 0, 0, 0, 0)], flt=(8, 30, 4), vib=(20, 2, 9), m=m)),
            ("echo", ins(20, 2, (1, 64, 14, 26, 10, 12, 0), [(1, 0, SQR, 3, 0x20, 4, 1), st], sq=(16, 60, 1), m=m)),
            ("pluck", ins(46, 2, (1, 64, 9, 14, 4, 10, 0), [(1, 0, SAW, 0, 30, 4, 0x10), (1, 0, SQR, 3, 0x20, 0, 0)], sq=(20, 40, 2), flt=(6, 31, 6), m=m)),
            ("organ", ins(50, 2, (2, 60, 6, 48, 60, 8, 0), [(1, 0, SQR, 3, 0x20, 0, 0), (13, 0, TRI, 0, 0, 0, 0), (1, 0, SQR, 3, 0x10, 0, 0), (1, 0, TRI, 0, 0, 0, 0), (1, 0, 0, 5, 1, 0, 0)], sq=(20, 50, 1), vib=(30, 1, 7), m=m)),
            ("sweep", ins(44, 2, (10, 52, 40, 40, 90, 30, 0), [(1, 0, SAW, 0, 6, 4, 0x10), (1, 0, 0, 0, 0, 0, 0)], flt=(4, 31, 1), vib=(30, 2, 6), m=m))]

# bass: semitones, o = octave, b = seventh below, letters a.. = 10..; drums: k s h o, capitals leave the echo out
S = [
 dict(n="LONG PLAY", m=1, speed=(7, 5), key=57, prog="0m 5M 3M -2M", grit=6, bright=22, basswave=SAW, bassflt=5, arpwave=SQR, arpvol=36, arpspeed=1, arphold=8,
  bass=("0..0.o.00..3.5.7", "0.o0.o.00.o3.5.b"), arp=("..x..x...x..x.x.", "x..x..x..x..x.xx"), drums=("k.h.s.hk.kh.s.ho", "k.hks.hk.kh.s.hs", "k.hks.kss.k.ssss"), order="IABACT", lead=dict(A=LEAD, B=STAB, C=LEAD),
  A="12 . 15 19 . 15 12 .  17 . 21 24 . 21 17 .  15 . 19 22 . 24 22 19  22 . 17 14 . 17 19 .", B="24 . 22 24 27 . 24 .  29 . 27 24 21 . 24 .  27 . 26 27 31 . 27 .  26 24 22 . 17 . 22 .", C="19 19 . 22 . 19 . 24  21 21 . 24 . 29 . 27  22 22 . 27 . 26 24 22  22 . 26 . 29 . 31~ ."),
 dict(n="ORGAN", m=1, speed=(7, 7), key=50, prog="0m -2M -4M -5M", grit=0, bright=16, basswave=TRI, bassflt=2, arpwave=TRI, arpvol=30, arpspeed=2, arphold=20,
  bass=("0.......7.......", "0...o...7...o..."), arp=("x...............", "x.....x.....x..."), drums=("k...............", "k.......k...h.h.", "k...k...s.k.ssss"), order="IABACT", lead=dict(A=ORGAN, B=ORGAN, C=ORGAN),
  A="24 27 31 27 24 27 31 27 24 19 24 27 31 27 24 19  22 26 29 26 22 26 29 26 22 17 22 26 29 26 22 17  20 24 27 24 20 24 27 24 20 15 20 24 27 24 20 15  19 23 26 23 19 23 26 23 31 29 27 26 24 23 21 19",
  B="31 . 30 31 . . 27 .  29 . 27 26 . . 22 .  27 . 26 24 . . 20 .  26 . 27 26 23 . 19 .", C="31 29 27 26 27 26 24 23 24 23 24 27 31 36 31 27  29 27 26 24 26 24 22 21 22 21 22 26 29 34 29 26  27 26 24 22 24 22 20 19 20 19 20 24 27 32 27 24  26 24 23 21 23 21 19 17 19 23 26 29 31 29 26 23"),
 dict(n="SIGNAL FLAGS", m=2, speed=(13, 13), key=55, prog="0m -4M 3M 7m", grit=10, bright=20, basswave=SQR, bassflt=4, arpwave=SAW, arpvol=34, arpspeed=1, arphold=4,
  bass=("0..0..0.0..0..7.", "0..0o.0.0..0o.7o"), arp=("..x...x...x...x.", "x.xx..x.x.xx..x."), drums=("k..hs.hhk.kh..s.", "k.hhs.hhk.khs.ss", "s.sss.sss.ssssss"), order="IABACT", lead=dict(A=STAB, B=LEAD, C=STAB),
  A="12 . 12 12 15 . 19 .  20 . 19 . 15 . 12 .  15 . 15 15 19 . 22 .  19 . 17 . 14 . . .", B="24 . . 22 19 . 24 .  24 . . 27 24 . 20 .  22 . . 24 27 . 22 .  26 . 22 . 19 . 22 .", C="27 . 24 . 19 . 27 .  27 . 24 . 20 . 32~ .  31 . 27 . 22 . 27 .  26 . 29 . 31~ . . ."),
 dict(n="ARRAY", m=3, speed=(26, 26), key=52, prog="0m 3M -4M 7s", grit=2, bright=14, basswave=TRI, bassflt=1, arpwave=SQR, arpvol=26, arpspeed=1, arphold=30,
  bass=("0.........0.....", "0.....7...o....."), arp=("x...............", "x.....x...x....."), drums=("k.........h.....", "k.....h.s...h.h.", "k...k.h.s...s.ss"), order="ICABT", lead=dict(A=SWEEP, B=LEAD, C=PLUCK),
  A="19 . . . 22 . . .  19 . . . 15 . . .  20 . . . 24 . . .  19 . . . 14 . . .", B="24 . . 27 . . 31~ .  27 . . 31 . . 34~ .  27 . . 24 . . 20 .  24 . . 26 . . 31 .", C=" ".join(["12 19 24 27"] * 4 + ["15 22 27 31"] * 4 + ["8 15 20 24"] * 4 + ["7 14 19 24"] * 4)),
 dict(n="AIRDROP", m=2, speed=(9, 9), key=54, prog="0m 3M -2M 5M", grit=12, bright=26, basswave=SAW, bassflt=7, arpwave=SQR, arpvol=36, arpspeed=1, arphold=4,
  bass=("0.0o.0.00.0o.0b.", "00.o0.0o00.o0.7o"), arp=("x..x..x.x..x..x.", "x.xx.xx.x.xx.x.x"), drums=("k.hks.h.k.k.s.ho", "k.hks.hk.kh.s.hs", "k.kss.ks.s.sssss"), order="IABACBTT", lead=dict(A=LEAD, B=LEAD, C=STAB),
  A="19 . . 19 . . 17 .  15 . . 15 . . 19 .  17 . . 17 . . 14 .  21 . . 17 . . 12 .", B="24 24 . 27 . 24 . 19  27 27 . 31 . 27 . 22  26 26 . 29 . 26 . 22  29 29 . 33 . 29 . 24", C="31 . 27 . 24 . 19 .  34 . 31 . 27 . 22 .  34 . 29 . 26 . 22 .  33 . 29 . 24 . 29~ ."),
]
FILES = ["128-long-play.ahx", "129-organ.ahx", "130-signal-flags.ahx", "131-array.ahx", "132-airdrop.ahx"]

def build(s):
    m, key = s["m"], s["key"]; prog = [(int(x[:-1]), x[-1]) for x in s["prog"].split()]; row = lambda n=0, i=0, fx=0, p=0: bytes([n << 2 | i >> 4, (i & 15) << 4 | fx, p]); tracks, pos = [row() * 64], []
    note = lambda midi, i: next(n for n in (midi + 1 - 12 * (5 - WL[i]) + o for o in (0, 12, -12, 24, -24)) if 1 <= n <= (46 if WL[i] > 2 else 56))      # the short wave keeps a tune in one piece
    def add(r): t = b"".join(r); t in tracks or tracks.append(t); return tracks.index(t)
    for ph, sec in enumerate(s["order"]):
        full, last = sec not in "I", ph == len(s["order"]) - 1; tune = {"A": "A", "B": "B", "C": "C", "T": "B" if last and s["order"][-2:] != "TT" else "C"}.get(sec); up = 2 if sec == "T" else 0; c = [[], [], [], []]; T = s[tune].split() if tune else []; div = 1 if len(T) == 64 else 2; hits = {}
        for r in range(64):
            if T and r % div == 0 and T[r // div] != ".": hits[r] = T[r // div]
        for r in range(64):
            bar, st = divmod(r, 16); root, q = prog[bar]; low = key + root
            while low >= 45: low -= 12
            while low < 33: low += 12
            b = s["bass"][1 if sec in "BCT" else 0][st]; off = {"o": 12, "b": -2, "a": 10}.get(b, int(b) if b.isdigit() else None); quiet = sec == "I" and bar < 2 and s["n"] != "ORGAN"
            sp = s["speed"][r & 1]; c[0].append(row() if off is None or quiet else row(note(low + off, BASS), BASS))
            a = s["arp"][1 if sec in "BCT" else 0][st] == "x"; base = key + root; base += 12 if base < 52 else 0; fx = (15, sp) if s["speed"][0] != s["speed"][1] or r < 1 else (0, 0); c[1].append(row(note(base, QUAL[q][0]), QUAL[q][0], *fx) if a else row(0, 0, *fx))
            h = hits.get(r); ins = s["lead"].get(tune, LEAD)
            if h is None: c[2].append(row(0, 0, 10, 1) if T and div == 2 and all(r - k not in hits for k in range(6)) else row())
            elif h.endswith("~"): c[2].append(row(note(key + int(h[:-1]), ins), 0, 3, 24))
            else: c[2].append(row(note(key + int(h), ins), ins))
            d = s["drums"][2 if bar == 3 and full else 1 if sec in "BCT" else 0][st]
            if sec == "I" and bar < 2 and d == "s": d = "h"
            i = {"k": KICK, "s": SNARE, "h": HAT, "o": OPEN}.get(d); e = hits.get(r - 3)
            c[3].append(row(25, i) if i else row(note(key + int(e.rstrip("~")), ECHO), ECHO) if e and div == 2 else row())
        pos.append([(add(c[0]), up), (add(c[1]), up), (add(c[2]), up), (add(c[3]), 0)])
    I = bank(m, s); body = b"".join(bytes([t, x]) for p in pos for t, x in p) + b"".join(tracks[1:]) + b"".join(d for _, d in I); head = 14 + len(body)
    text = b"\0".join(x.encode() for x in ["HEPTALUX " + s["n"]] + [n for n, _ in I]) + b"\0"
    return b"THX\1" + head.to_bytes(2, "big") + (0x8000 | (m - 1) << 13 | len(pos)).to_bytes(2, "big") + b"\0\0" + bytes([64, len(tracks) - 1, len(I), 0]) + body + text

if __name__ == "__main__":
    for s, f in zip(S, FILES):
        d = build(s); open(os.path.join(ROOT, "Modules", f), "wb").write(d); print(f, len(d), "bytes, %g BPM, %d bars" % (750 * s["m"] / (sum(s["speed"]) / 2), 4 * len(s["order"])))
