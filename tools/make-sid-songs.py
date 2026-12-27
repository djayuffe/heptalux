#!/usr/bin/env python3
"""The ten three-voice SID cracktro tunes of scenes 164-173, written out as PSID files that any C64 or SID player runs.
Voice 1: drums and bass taking turns. Voice 2: chords as arpeggios. Voice 3: the lead and its echoes. Needs acme."""
import os, random, subprocess, tempfile
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
KICK, SNARE, HAT, OPEN, BASS, MIN, MAJ, SUS, LEAD, SOLO, BLIP = range(1, 12)      # the picture reads these numbers
A = lambda n: 0x80 | n                                                             # an absolute note in a wave table
# instrument: AD, SR, pulse width hi, pulse speed, filter cutoff, cutoff speed, vibrato, glide, wave table (waveform, note), loop
def instruments(s):
    w = s["wave"]
    return [
        ("kick",  0x08, 0x00, 8, 0, 0, 0, 0, 0, [(0x81, A(84)), (0x41, A(34)), (0x41, A(28)), (0x41, A(23)), (0x11, A(19)), (0x11, A(16)), (0x10, A(14))], -1),
        ("snare", 0x09, 0x00, 8, 0, 0, 0, 0, 0, [(0x81, A(78)), (0x41, A(45)), (0x41, A(40)), (0x81, A(74)), (0x80, A(70))], -1),
        ("hat",   0x03, 0x00, 0, 0, 0, 0, 0, 0, [(0x81, A(94)), (0x80, A(90))], -1),
        ("open hat", 0x09, 0x00, 0, 0, 0, 0, 0, 0, [(0x81, A(92))], -1),
        ("bass",  0x09, 0x80, s["bpw"], 40, s["fcut"], s["fsp"], 0, 0, [(w, 0)], -1),
        ("minor", 0x0A, 0x89, 6, 60, 0, 0, 0, 0, [(0x41, 0), (0x41, 3), (0x41, 7), (0x41, 12)], 0),
        ("major", 0x0A, 0x89, 6, 60, 0, 0, 0, 0, [(0x41, 0), (0x41, 4), (0x41, 7), (0x41, 12)], 0),
        ("sus",   0x0A, 0x89, 6, 60, 0, 0, 0, 0, [(0x41, 0), (0x41, 5), (0x41, 7), (0x41, 12)], 0),
        ("lead",  0x09, 0xA9, 5, 34, 0, 0, s["vib"], 0, [(0x41, 0)], -1),
        ("solo",  0x0A, 0xCA, 3, 90, 0, 0, s["vib"], s["glide"], [(s["solo"], 0)], -1),
        ("blip",  0x06, 0x00, 8, 0, 0, 0, 0, 0, [(0x11, 12), (0x11, 12), (0x11, 0)], -1),
    ] + ([("sync", 0x0A, 0xCA, 4, 70, 0, 0, s["vib"], s["glide"], [(0x43, 0)], -1)] if "form" in s else [])
QUAL = {"m": (MIN, (0, 3, 7, 12)), "M": (MAJ, (0, 4, 7, 12)), "s": (SUS, (0, 5, 7, 12))}

def compose(s):
    """16 positions of 32 rows (two bars). i intro, A theme, B second theme, k break, C everything."""
    r_ = random.Random(s["seed"]); key = s["key"]; prog = s["prog"]                # prog: four (semitones, quality), one a bar
    def motif():                                                                  # one bar: (row, chord tone 0..6, long)
        rhythm = r_.choice(["x..x..x.x...x.x.", "x.x...x..x.x....", "x...x.x.x..x..x.", "xx.x..x...x.x.x.", "x.....x.x.x.xx..", "x..xx...x..x.x.."])
        t = r_.choice([0, 2, 4]); out = []
        for i, c in enumerate(rhythm):
            if c != "x": continue
            out.append((i, t)); t = max(0, min(6, t + r_.choice([-2, -1, -1, 1, 1, 2, 3, -3])))
        return out
    themes = {"A": [motif(), motif()], "C": [motif(), motif()]}; themes["B"] = [themes["A"][0], motif()]
    form = s.get("form", "iiAAAABBBBkkCCCC"); themes["D"] = [motif(), motif()] if "form" in s else themes["B"]; themes["E"] = themes["C"]
    patterns, pos = [], []
    def add(rows):
        data = bytes(b for row in rows for b in row)
        if data not in patterns: patterns.append(data)
        return patterns.index(data)
    for p, sec in enumerate(form):
        ends = p + 1 == len(form) or form[p + 1] != sec; up = 2 if sec == "E" else 0
        v = [[(0, 0)] * 32 for _ in range(3)]
        for half in range(2):
            bar = (p * 2 + half) % 4; off, q = prog[bar]; ins, tones = QUAL[q]; o = half * 16
            root = key + off + up
            while root >= key + 6: root -= 12
            while root < key - 6: root += 12
            last = half == 1 and ends                                              # the bar before a change
            for st in range(16):
                beat, sub = divmod(st, 4); n = None
                if sec == "k": n = (root, BASS) if st in (0, 6, 10) and ends else None
                elif sub == 0: n = (25, SNARE) if beat in (1, 3) and not (sec == "i" and p == 0) else (25, KICK)
                elif last and st >= 12: n = (25, SNARE)
                elif not (sec == "i" and p == 0): n = (root + (12 if s["bass"][st] == "o" else 7 if s["bass"][st] == "5" else 0), BASS) if s["bass"][st] != "." else None
                if n: v[0][o + st] = n
                # voice 2: the chord, stabbed on the song's rhythm; hats in the holes
                h = s["stab"][st]
                if sec == "k": v[1][o + st] = (root + 24, ins) if st == 0 else (0, 0)
                elif h == "x": v[1][o + st] = (root + 24, ins)
                elif h == "h": v[1][o + st] = (25, HAT)
                elif h == "o": v[1][o + st] = (25, OPEN)
                elif h == "-": v[1][o + st] = (0xFE, 0)
            scale = tones[:3] + tuple(t + 12 for t in tones[:3]) + (24,)
            if sec == "i":
                if p >= 1: 
                    for st in range(0, 16, 2): v[2][o + st] = (root + 24 + scale[(st // 2 + half * 2) % 7], BLIP)
            elif sec == "k":
                for st in range(16):
                    if st % 3 == 0: v[2][o + st] = (root + 36 + tones[(st // 3) % 4], BLIP)
                    elif st % 3 == 2: v[2][o + st] = (root + 24 + tones[(st // 3) % 4], BLIP)
                if last:
                    for st in range(8, 16): v[2][o + st] = (root + 24 + scale[(st - 8) % 7], BLIP)
            else:
                m = themes[sec][half]; lead = SOLO if sec in "CE" else BLIP + 1 if sec == "D" else LEAD
                for st, t in m: v[2][o + st] = (root + 24 + scale[t] + (0 if sec != "B" or st < 8 else 12), lead)
                for st, t in m:                                                    # echoes three rows behind, where there is room
                    e = st + 3
                    if sec in "BD" and e < 16 and v[2][o + e] == (0, 0): v[2][o + e] = (root + 36 + scale[t], BLIP)
        pos.append([add(v[0]), add(v[1]), add(v[2])])
    return patterns, pos

def freq(n): return min(65535, round(440.0 * 2 ** ((n - 58) / 12) * 16777216 / 985248))   # note 1 is C-0

def build(s):
    patterns, pos = compose(s); I = instruments(s); wt, wn, start = [0], [0], [0]
    for name, *p, table, loop in I:
        first = len(wt); start.append(first)
        for w, n in table: wt.append(w); wn.append(n)
        wt.append(0xFF); wn.append(first + (len(table) - 1 if loop < 0 else loop))
    b = lambda label, v: "%s !byte %s\n" % (label, ",".join(str(x & 255) for x in v))
    col = lambda k: [0] + [i[k] for i in I]
    src = open(os.path.join(ROOT, "tools", "sidplayer.asm")).read()
    src += b("speeds", s["speed"]) + b("npos", [len(pos)]) + b("filtres", [s["res"] << 4 | 1]) + b("filtmode", [s["mode"] << 4 | 15])
    for name, k in (("iad", 1), ("isr", 2), ("ipw", 3), ("ipsp", 4), ("icut", 5), ("icutsp", 6), ("ivib", 7), ("iglide", 8)): src += b(name, col(k))
    src += b("iwave", start) + b("wtw", wt) + b("wtn", wn)
    src += b("freqlo", [freq(n) & 255 for n in range(96)]) + b("freqhi", [freq(n) >> 8 for n in range(96)])
    for v in range(3): src += b("ord%d" % v, [p[v] for p in pos]) + b("trn%d" % v, [0] * len(pos))
    src += b("patlo", []) if not patterns else "patlo !byte %s\npathi !byte %s\n" % (",".join("<pat%d" % i for i in range(len(patterns))), ",".join(">pat%d" % i for i in range(len(patterns))))
    for i, p in enumerate(patterns): src += b("pat%d" % i, p)
    with tempfile.TemporaryDirectory() as d:
        open(d + "/s.asm", "w").write(src)
        subprocess.run(["acme", "-f", "cbm", "-o", d + "/s.prg", d + "/s.asm"], check=True)
        prg = open(d + "/s.prg", "rb").read()
    text = lambda x: x.encode()[:31].ljust(32, b"\0")
    head = b"PSID" + b"".join(x.to_bytes(2, "big") for x in (2, 0x7C, 0, 0x1000, 0x1003, 1, 1)) + (0).to_bytes(4, "big")
    head += text("HEPTALUX " + s["n"]) + text("Heptalux") + text("2026 Heptalux") + (0x0014).to_bytes(2, "big") + bytes(4)   # PAL, 6581
    return head + prg

def T(num, n, speed, key, prog, **k):
    s = dict(n=n, speed=speed, key=key, prog=prog, seed=num, file="%d-%s.sid" % (num, n.lower()), wave=0x41, bpw=8, fcut=0x60, fsp=-3, res=9, mode=1,
             vib=14, glide=10, solo=0x21, bass="..o..o.o..o..o5o", stab="x.hxh.x.x.hxh.o.")
    s.update(k); return s
m, M, s_ = "m", "M", "s"
S = [                                                                              # key: note of the root, 1 = C-0
    T(164, "KUPFERBALKEN", (5, 5), 22, [(0, m), (-4, M), (3, M), (-2, M)]),
    T(165, "LAUFSCHRIFT", (5, 6), 24, [(0, m), (0, m), (-4, M), (-2, M)], bass="..o...o...o...oo", wave=0x21, fcut=0x90, fsp=-5),
    T(166, "PLATINE", (5, 5), 20, [(0, m), (3, M), (-2, M), (5, m)], stab="h.x.h.x.h.x.h.xx", res=12),
    T(167, "SPIELWALZE", (6, 6), 25, [(0, m), (-5, m), (-4, M), (-2, s_)], solo=0x41, vib=18, bass="..oo..o...oo..5."),
    T(168, "FALLBLATT", (5, 5), 23, [(0, M), (-5, M), (-3, m), (-7, M)], stab="x-h.x-h.x-hhx-o.", glide=16),
    T(169, "HOEHENZUG", (6, 5), 18, [(0, m), (-2, M), (-4, M), (-2, M)], wave=0x21, fcut=0x40, fsp=4, mode=1, res=11),
    T(170, "FADENSPIEL", (5, 6), 27, [(0, m), (5, m), (-2, M), (3, M)], stab="x..hx..hx..hx.ho"),
    T(171, "DOMINOTAG", (4, 5), 21, [(0, m), (-4, M), (-2, M), (0, s_)], bass="..o.o.o...o.o.5o", solo=0x41),
    T(172, "TINTENFASS", (6, 6), 19, [(0, m), (1, M), (0, m), (-2, M)], wave=0x21, fcut=0xC0, fsp=-7, res=13, glide=6),
    T(173, "DREHBILD", (4, 5), 26, [(0, m), (-4, M), (3, M), (-5, M)], stab="xhxhxhoh" "xhxhxhox", bass="..o..o.o..5..o5o"),
]
# 174: the cracktro. Seven acts of 32 and 16 bars: 96 bars in all, the last one a tone higher.
S.append(T(174, "MAXIMUM", (5, 5), 22, [(0, m), (-4, M), (3, M), (-2, M)], form="iiii" "AAAAAAAA" "BBBBBBBB" "kkkk" "CCCCCCCC" "DDDDDDDD" "EEEEEEEE", res=11, glide=14, vib=18))
def bpm(s): return 1502.0 / sum(s["speed"])                                        # PAL frames are 50.12 a second, four rows a beat

if __name__ == "__main__":
    for s in S:
        d = build(s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes, %.1f BPM" % bpm(s))
