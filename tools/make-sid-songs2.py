#!/usr/bin/env python3
"""The ten three-voice SID tunes of scenes 175-184. Same 6502 player as make-sid-songs.py; here every tune has its own drum
pattern, bass figure, arpeggio rhythm, lead sound and form, and the instruments add ring modulation and hard sync. Needs acme."""
import importlib.util, os, random
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("sid", os.path.join(ROOT, "tools", "make-sid-songs.py")); sid = importlib.util.module_from_spec(spec); spec.loader.exec_module(sid)
KICK, SNARE, HAT, OPEN, BASS, MIN, MAJ, SUS, LEAD, SOLO, BLIP, SYNC, BELL, PAD = range(1, 15)
base = sid.instruments
def instruments(s):
    I = base(s)
    if not s.get("extra"): return I
    return I + [("sync", 0x0A, 0xCA, 4, 70, 0, 0, s["vib"], s["glide"], [(0x43, 12), (0x43, 7), (0x43, 0)], -1),
                ("bell", 0x0B, 0x00, 8, 0, 0, 0, 0, 0, [(0x15, 12)], -1),
                ("pad",  0x6A, 0xAA, 2, 110, 0, 0, s["vib"], 0, [(0x41, 0)], -1)]
sid.instruments = instruments

def compose(s):
    """Sixteen two-bar positions. The form letters: i intro, A theme, B answer, k break, C theme with everything."""
    r_ = random.Random(s["seed"] * 7919); key, prog, form = s["key"], s["prog"], s["shape"]
    def motif(dense):
        rows = sorted({0} | {r_.randrange(0, 16, 1 if dense else 2) for _ in range(8 if dense else 5)}); t = r_.choice([0, 2, 4]); out = []
        for i in rows:
            out.append((i, t)); t = max(0, min(6, t + r_.choice([-2, -1, -1, 1, 1, 2, 3, -3])))
        return out
    a = [motif(False), motif(False)]; themes = {"A": a, "B": [a[0], motif(True)], "C": [motif(True), motif(True)]}
    patterns, pos = [], []
    def add(rows):
        data = bytes(b for row in rows for b in row)
        if data not in patterns: patterns.append(data)
        return patterns.index(data)
    for p, sec in enumerate(form):
        v = [[(0, 0)] * 32 for _ in range(3)]; ends = p + 1 == len(form) or form[p + 1] != sec
        for half in range(2):
            off, q = prog[(p * 2 + half) % 4]; ins, tones = sid.QUAL[q]; o = half * 16; last = half == 1 and ends
            root = key + off
            while root >= key + 6: root -= 12
            while root < key - 6: root += 12
            scale = tones[:3] + tuple(t + 12 for t in tones[:3]) + (24,)
            for st in range(16):
                d = s["drums"][st]; n = None
                if sec == "k": n = (root, BASS) if st == 0 else None
                elif last and st >= 12: n = (25, SNARE)
                elif d == "K" and not (sec == "i" and p == 0 and st): n = (25, KICK)
                elif d == "S" and sec != "i": n = (25, SNARE)
                elif s["bass"][st] != "." and not (sec == "i" and p == 0): n = (root + {"o": 12, "5": 7, "b": 10}.get(s["bass"][st], 0), BASS)
                if n: v[0][o + st] = n
                h = s["stab"][st]
                if sec == "k": v[1][o + st] = (root + 24, PAD) if st == 0 else (0, 0)
                elif h == "x": v[1][o + st] = (root + 24, ins)
                elif h == "h": v[1][o + st] = (25, HAT)
                elif h == "o": v[1][o + st] = (25, OPEN)
                elif h == "-": v[1][o + st] = (0xFE, 0)
            if sec == "i":
                if p: 
                    for st in range(0, 16, 4): v[2][o + st] = (root + 36 + scale[(st // 4 + half) % 7], BELL)
            elif sec == "k":
                for st in range(0, 16, 3): v[2][o + st] = (root + 36 + tones[(st // 3) % 4], BELL)
                if last:
                    for st in range(8, 16): v[2][o + st] = (root + 24 + scale[st - 8 if st < 15 else 6], BLIP)
            else:
                lead = {"A": s["lead"], "B": s["answer"], "C": SYNC}[sec]
                for st, t in themes[sec][half]: v[2][o + st] = (root + 24 + scale[t], lead)
                for st, t in themes[sec][half]:
                    if st + 3 < 16 and sec != "C" and v[2][o + st + 3] == (0, 0): v[2][o + st + 3] = (root + 36 + scale[t], BLIP)
        pos.append([add(v[0]), add(v[1]), add(v[2])])
    return patterns, pos
sid.compose = compose

m, M, s_ = "m", "M", "s"
def T(num, n, speed, key, prog, drums, bass, stab, **k):
    s = sid.T(num, n, speed, key, prog, bass=bass, stab=stab, extra=1, drums=drums, shape="iiAAAABBkkCCCCCC", lead=LEAD, answer=SOLO); s.update(k); return s
S = [
    T(175, "KUGELTANZ",   (5, 5), 22, [(0, m), (3, M), (-4, M), (-2, M)], "K...S...K.K.S...", "..o..o.o..o..o.o", "x.h.x.h.x.h.x.ho"),
    T(176, "GUMMIWUERFEL",(6, 5), 25, [(0, m), (-2, M), (-4, M), (-5, M)], "K.....K.S.....K.", "..o.5...o.o...5.", "x..x..h.x..x..o.", glide=5, lead=SOLO, answer=LEAD, solo=0x41),
    T(177, "JULIAMENGE",  (5, 6), 20, [(0, m), (1, M), (-2, m), (1, M)],   "K...S...K...S..K", ".o...o.5.o..bo..", "hhxhhhxhhhxhhoxh", res=13, wave=0x21, fcut=0x30, fsp=5, mode=1),
    T(178, "BRENNGLAS",   (5, 5), 24, [(0, M), (-3, m), (-7, M), (-5, M)], "K.K.S...K.K.S..K", "..o.oo....o.oo..", "x-h.x-h.x-h.xho.", answer=BELL),
    T(179, "GLUTNEST",    (4, 5), 19, [(0, m), (0, m), (-4, M), (-2, M)],  "K..KS..K..K.S...", ".o.o.o.o.o.o.o5o", "x.hxx.h.x.hxxoh.", wave=0x21, fcut=0x50, fsp=3, res=14),
    T(180, "QUECKSILBER", (6, 6), 23, [(0, m), (5, m), (3, M), (-2, M)],   "K.......S.......", "....o.....5...o.", "x...h...x...h.o.", glide=4, lead=SOLO, vib=22),
    T(181, "STERNENTOR",  (4, 4), 21, [(0, m), (-4, M), (3, M), (-2, M)],  "K...S...K...S...", "..o...o...o...o.", "xhxhxhxhxhxhxhoh", shape="iiAAAAkkBBCCCCCC"),
    T(182, "SPIEGELSEE",  (6, 5), 27, [(0, M), (5, M), (-3, m), (-5, M)],  "K.....S...K...S.", "......o.....5...", "x..h..x..h..x.o.", lead=BELL, answer=LEAD, shape="iiAAAABBBBkkCCCC"),
    T(183, "RADKURVEN",   (5, 4), 26, [(0, m), (-2, M), (-4, M), (3, M)],  "K..K..S...K.K.S.", "..o..o...o..o..b", "x.xh.x.hx.xh.xoh", res=11),
    T(184, "SCHWAMM",     (6, 6), 18, [(0, m), (1, M), (0, m), (-4, M)],   "K...K...S...K.K.", "..oo..oo..oo..55", "h.x.h.x.h.x.h.xo", wave=0x21, fcut=0xB0, fsp=-6, res=12, lead=SOLO, solo=0x61),
]
bpm = sid.bpm
if __name__ == "__main__":
    for s in S:
        d = sid.build(s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes, %.1f BPM" % bpm(s))
