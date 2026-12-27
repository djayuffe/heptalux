#!/usr/bin/env python3
"""The ten native AHX (THX1) techno tracks of scenes 154-163: four chip voices, no samples. Voice 1 is the kick, 2 the rumble
bass, 3 the acid line and stabs, 4 hats and claps. Waveforms, performance lists, filter and pulse sweeps. Needs only Python."""
import importlib.util, os, random
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("ahx", os.path.join(ROOT, "tools", "make-ahx.py")); ahx = importlib.util.module_from_spec(spec); spec.loader.exec_module(ahx)
TRI, SAW, SQR, NOI = 1, 2, 3, 4
KICK, CLAP, HAT, OPEN, BASS, MIN, MAJ, SUS, ACID, BLIP = range(1, 11)          # the picture reads these numbers
WL = {BASS: 4, MIN: 3, MAJ: 3, SUS: 3, ACID: 3, BLIP: 2}

def bank(s):
    m, ins = s["m"], ahx.ins; hold = (13, 0, 0, 0, 0, 0, 0); stay = (1, 0, 0, 0, 0, 0, 0); ce = (1, 52, 6, 24, s["gate"], 9, 0)
    chord = lambda a, b: ins(34, 3, ce, [(1, 0, SAW, 0, 20, 4, 0x10), (a, 0, 0, 0, 0, 0, 0), (b, 0, 0, 0, 0, 0, 0), (13, 0, 0, 0, 0, 0, 0), (1, 0, 0, 5, 1, 0, 0)], flt=(5, 24, 3), m=m)
    return [("kick", ins(64, 5, (1, 64, 7, 56, 3, 10, 0), [(58, 1, NOI, 0, 0, 0, 0), (54, 1, TRI, 2, s["punch"], 0, 0), (44, 1, TRI, 2, 0x68, 0, 0), (34, 1, TRI, 2, 0x10, 0, 0)], m=m)),
            ("clap", ins(46, 4, (1, 64, 5, 30, 4, 12, 0), [(54, 1, NOI, 0, 0, 0, 0), (50, 1, NOI, 0, 0x10, 0, 0), (55, 1, NOI, 0, 0x34, 0, 0), (52, 1, NOI, 0, 0, 0, 0), (53, 1, NOI, 0, 0, 0, 0)], m=m)),
            ("hat", ins(18, 4, (1, 64, 2, 6, 1, 2, 0), [(60, 1, NOI, 0, 0x34, 0, 0)], m=m)),
            ("open hat", ins(24, 4, (1, 64, 6, 30, 2, 8, 0), [(59, 1, NOI, 0, 0x31, 0, 0)], m=m)),
            ("rumble", ins(56, 4, (1, 64, 5, 48, 14, 8, 0), [(1, 0, s["low"], 0, 14, 4, 0x11), hold, stay], sq=(20, 44, 2), flt=(3, s["dirt"], 2), cut=1, m=m)),
            ("minor stab", chord(4, 8)), ("major stab", chord(5, 8)), ("sus stab", chord(6, 8)),
            ("acid", ins(38, 3, (1, 64, 8, 40, s["gate"], 6, 0), [(1, 0, s["acid"], 0, 12, 4, 0x11), hold, stay], sq=(8, 58, 3), flt=(6, s["open"], s["sweep"]), cut=1, m=m)),
            ("blip", ins(34, 2, (1, 64, 4, 14, 1, 6, 0), [(1, 0, SQR, 3, 0x18, 4, 1), stay], sq=(14, 50, 2), m=m))]

def build(s):
    m, sp, key = s["m"], s["speed"], s["key"]; r_ = random.Random(s["seed"]); row = lambda n=0, i=0, fx=0, p=0: bytes([n << 2 | i >> 4, (i & 15) << 4 | fx, p])
    note = lambda midi, i: next(n for n in (midi + 1 - 12 * (5 - WL[i]) + o for o in (0, 12, -12, 24, -24, 36)) if 1 <= n <= (46 if WL[i] > 2 else 56))
    tracks, pos = [row() * 64], []
    def add(rows): t = b"".join(rows); t in tracks or tracks.append(t); return tracks.index(t)
    seq = s["seq"].split()
    for sec in "iABdCkdC":
        c = [[], [], [], []]; up = 0
        for r in range(64):
            bar, st = divmod(r, 16); root = key + (s["prog"][bar] if sec in "BCk" else 0)
            while root >= 45: root -= 12
            while root < 33: root += 12
            # voice 1: the kick
            kick = s["kick"][st] == "x" and sec != "k" and not (sec == "d" and bar == 3)
            c[0].append(row(25, KICK) if kick else row())
            # voice 2: rumble off the beat, two quieter tails behind it
            if sec == "d" and bar == 3: c[1].append(row(0, 0, 12, 0) if st == 0 else row())
            elif st % 4 == 2: c[1].append(row(note(root + (12 if st == 14 and bar % 2 else 0), BASS), BASS))
            elif st % 4 == 3: c[1].append(row(note(root, BASS), BASS, 12, 24))
            elif st % 4 == 1 and sec in "BC": c[1].append(row(note(root, BASS), BASS, 12, 14))
            else: c[1].append(row(0, 0, 12, 0) if st % 4 == 0 else row())
            # voice 3: the line; stabs where it leaves room
            t = seq[r % len(seq)]
            stab = s["stab"][st] == "x" and sec in "Ck" and bar % 2 == 0
            if stab: q = MIN if bar < 2 else MAJ if sec == "C" else SUS; c[2].append(row(note(root + 24, q), q))
            elif sec in "ABCd" and t != ".":
                i = BLIP if sec == "A" else ACID; n = root + 24 + int(t)
                vol = min(14 + r // 2, 48) if sec == "d" else 40 if st % 4 == 2 else 26
                c[2].append(row(note(n, i), i, 12, vol))
            elif sec == "k" and st % 8 == 6: c[2].append(row(note(root + 36 + (0, 7, 3, 10)[(r // 8) % 4], BLIP), BLIP, 12, 22))
            else: c[2].append(row())
            # voice 4: hats, clap, the build
            h = s["hats"][st]
            if sec == "d" and st % (8 if bar == 0 else 4 if bar == 1 else 2 if bar == 2 else 1) == 0: c[3].append(row(25, CLAP, 12, min(12 + r // 2, 44)))
            elif sec in "ABC" and s["clap"][st] == "x": c[3].append(row(25, CLAP))
            elif sec == "C" and st % 4 == 2: c[3].append(row(25, OPEN))
            elif h != "." and not (sec == "i" and bar < 2): c[3].append(row(25, OPEN) if h == "o" else row(25, HAT, 12, 18 if h == "x" else 8))
            else: c[3].append(row())
        c[3][0] = c[3][0][:1] + bytes([c[3][0][1] & 0xF0 | 15, sp])                # the speed holds from the first row
        pos.append([(add(c[i]), up) for i in range(4)])
    I = bank(s); body = b"".join(bytes([t, x]) for p in pos for t, x in p) + b"".join(tracks[1:]) + b"".join(d for _, d in I); head = 14 + len(body)
    text = b"\0".join(x.encode() for x in ["HEPTALUX " + s["n"]] + [n for n, _ in I]) + b"\0"
    return b"THX\1" + head.to_bytes(2, "big") + (0x8000 | (m - 1) << 13 | len(pos)).to_bytes(2, "big") + b"\0\0" + bytes([64, len(tracks) - 1, len(I), 0]) + body + text

def T(n, m, speed, key, seed, **k):
    s = dict(n=n, m=m, speed=speed, key=key, seed=seed, file="%d-%s.ahx" % (seed, n.lower()), punch=0x58, low=TRI, dirt=14, acid=SAW, open=40, sweep=2, gate=18, prog=(0, 0, 1, -2),
             kick="x...x...x...x...", clap="....x.......x...", hats="..o...o...o...o.", stab="x.....x.....x...", seq="0 . 0 12 . 0 . 1 0 . 12 . 3 . 0 .")
    s.update(k); return s
S = [
 T("WELLENBERG", 3, 17, 41, 154, hats="x.o.x.o.x.o.x.o."),
 T("WELLENROHR", 2, 11, 38, 155, seq="0 0 12 . 0 1 . 0 13 . 0 12 . 3 0 .", low=SAW, dirt=18, open=52),
 T("GITTERWERK", 3, 16, 40, 156, punch=0x70, seq="0 . . 0 . . 12 . . 0 . . 6 . . .", acid=SQR, hats="xxoxxxoxxxoxxxox"),
 T("LOCHSTREIFEN", 2, 12, 45, 157, seq="0 3 . 7 . 10 . 12 . 7 . 3 . 0 . .", prog=(0, 0, -4, -2), gate=8),
 T("SEGMENTE", 3, 18, 36, 158, kick="x...x...x...x.x.", seq="0 . . . . . 6 . . . . . 1 . . .", sweep=1, open=56, stab="x...............", prog=(0, 0, 0, 1)),
 T("WOELBUNG", 4, 23, 43, 159, seq="12 . 0 . 7 . 0 . 10 . 0 . 3 . 0 .", clap="....x.......x..x"),
 T("PENDELWERK", 2, 12, 47, 160, seq="0 . 7 . 12 . 7 . 3 . 10 . 15 . 10 .", acid=SQR, hats="..o...o...o...ox", prog=(0, -4, 3, -2), gate=30),
 T("KREISEL", 3, 16, 39, 161, kick="x...x...x..x..x.", low=SAW, dirt=22, seq="0 1 0 . 12 . 0 1 0 . 13 . 0 . 6 .", punch=0x78),
 T("RASTERPUNKT", 4, 22, 42, 162, seq=". . 0 . . 12 . . 0 . . 3 . . 0 .", hats="x.ox..oxx.ox..ox"),
 T("SPIEGELSAAL", 4, 21, 37, 163, seq="0 12 3 15 7 19 10 22 7 19 3 15 0 12 1 13", sweep=3, open=58, prog=(0, 1, 0, -2)),
]
def bpm(s): return 750.0 * s["m"] / s["speed"]

if __name__ == "__main__":
    for s in S:
        d = build(s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes, %.1f BPM" % bpm(s))
