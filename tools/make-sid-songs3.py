#!/usr/bin/env python3
"""The ten tunes of scenes 185-194. The melodies are written out by hand: 64 sixteenths (four bars) for the theme (A) and
the answer (B). 1-7 are scale steps, a-g the octave above, u v w the steps 5 6 7 below, '.' holds, '-' lets go. Needs acme."""
import importlib.util, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("s2", os.path.join(ROOT, "tools", "make-sid-songs2.py")); s2 = importlib.util.module_from_spec(spec); spec.loader.exec_module(s2)
sid = s2.sid
NAT, HARM, DOR, MAJOR = (0,2,3,5,7,8,10), (0,2,3,5,7,8,11), (0,2,3,5,7,9,10), (0,2,4,5,7,9,11)
STEP = {c: (i, 0) for i, c in enumerate("1234567")}
STEP.update({c: (i, 1) for i, c in enumerate("abcdefg")}); STEP.update({"u": (4, -1), "v": (5, -1), "w": (6, -1)})

def compose(s):
    """i intro, A theme, B answer, k break, C the theme doubled an octave up in hard sync."""
    key, prog, form, sc = s["key"], s["prog"], s["shape"], s["scale"]; patterns, pos, seen = [], [], {}
    def add(rows):
        data = bytes(b for row in rows for b in row)
        if data not in patterns: patterns.append(data)
        return patterns.index(data)
    for p, sec in enumerate(form):
        n_ = seen.get(sec, 0); seen[sec] = n_ + 1                        # which two bars of the four this is
        v = [[(0, 0)] * 32 for _ in range(3)]; ends = p + 1 == len(form) or form[p + 1] != sec
        for half in range(2):
            bar = (n_ % 2) * 2 + half; off, q = prog[bar]; ins, tones = sid.QUAL[q]; o = half * 16
            root = key + off
            while root >= key + 6: root -= 12
            while root < key - 6: root += 12
            for st in range(16):
                d = s["drums"][st]; n = None
                if sec == "k": n = (root, s2.BASS) if st == 0 else None
                elif half == 1 and ends and st >= 12: n = (25, s2.SNARE)
                elif d == "K" and not (sec == "i" and p == 0 and st): n = (25, s2.KICK)
                elif d == "S" and sec != "i": n = (25, s2.SNARE)
                elif s["bass"][st] != "." and not (sec == "i" and p == 0): n = (root + {"o": 12, "5": 7, "b": 10}.get(s["bass"][st], 0), s2.BASS)
                if n: v[0][o + st] = n
                h = s["stab"][st]
                if sec == "k": v[1][o + st] = (root + 24, s2.PAD) if st == 0 else (0, 0)
                elif h == "x": v[1][o + st] = (root + 24, ins)
                elif h == "h": v[1][o + st] = (25, s2.HAT)
                elif h == "o": v[1][o + st] = (25, s2.OPEN)
                elif h == "-": v[1][o + st] = (0xFE, 0)
                if sec == "i" and p and st % 2 == 0: v[2][o + st] = (root + 36 + tones[(st // 2) % len(tones)], s2.BLIP)
                elif sec == "k" and st % 4 == 0: v[2][o + st] = (root + 36 + tones[(st // 4 + half) % len(tones)], s2.BELL)
                elif sec in "ABC":
                    c = s["B" if sec == "B" else "A"][bar * 16 + st]
                    if c == "-": v[2][o + st] = (0xFE, 0)
                    elif c != ".":
                        i, octv = STEP[c]
                        v[2][o + st] = (key + 24 + sc[i] + 12 * octv + (12 if sec == "C" else 0), s2.SYNC if sec == "C" else s["lead"] if sec == "A" else s["answer"])
        pos.append([add(v[0]), add(v[1]), add(v[2])])
    return patterns, pos
sid.compose = compose

m, M = "m", "M"
def T(num, n, speed, key, prog, scale, drums, bass, stab, A, B, **k):
    assert len(A) == 64 and len(B) == 64, (n, len(A), len(B))
    s = sid.T(num, n, speed, key, prog, bass=bass, stab=stab, extra=1, drums=drums, shape="iiAAAABBkkAABBCC", scale=scale, A=A, B=B, lead=s2.LEAD, answer=s2.SOLO); s.update(k); return s
S = [
 T(185,"HOCHEBENE",(6,6),22,[(0,m),(-4,M),(3,M),(-2,M)],NAT,"K.......S.......","..o...o...o...5.","x...h...x...h.o.",
   "5...a...g.e.5...6...a...f.d.....7...c...b.g.5...a...g.f.e.d.7...","c.b.a...e.......d.c.b.a.f.......e.d.c.d.e...g...f...e...d...b...", vib=26, glide=8),
 T(186,"DREHWURM",(5,5),24,[(0,m),(0,m),(-4,M),(-2,M)],HARM,"K...S..K..K.S...",".o.o.o5o.o.o.o7o".replace("7","b"),"x.hxx.h.x.hxx.ho",
   "1.3.5.a.7.5.3.1.1.3.5.a.c.a.5.3.6.a.c.f.c.a.6.a.7.b.d.b.7.5.4.2.","a..ba..g5.......a..bc..b5.......f..ga..f6.....c.g...f...d...b...", res=12, wave=0x21, fcut=0x40, fsp=4),
 T(187,"PUNKTFLUG",(4,5),20,[(0,m),(-2,M),(-4,M),(-5,M)],NAT,"K..KS...K.K.S..K","..o..o..o..o..o.","hhxhhhxhhhxhhoxh",
   "5.5.a.5.c.5.a.5.4.4.g.4.b.4.g.4.3.3.f.3.a.3.f.3.2.2.e.2.g.5.7.b.","c...b.a.g...5...b...a.g.f...4...a...g.f.e...3...g.a.b.c.d.b.g...", answer=s2.LEAD),
 T(188,"TURMSTADT",(5,6),21,[(0,m),(5,m),(3,M),(-5,M)],HARM,"K...K...S...K.S.","..5o..5o..5o.o5o","x.h.x-h.x.h.x-ho",
   "1...-.1.3.4.5...4...-.4.6.a.d...3...-.3.5.7.c...b.a.7.6.5.4.2.w.","5.a.....e.c.a...6.d.....f.d.a...7.c.....g.e.c...b...d...g.......", lead=s2.SOLO, answer=s2.LEAD),
 T(189,"INTERFERENZ",(6,5),26,[(0,m),(1,M),(0,m),(-2,m)],(0,1,3,5,7,8,10),"K.....K.S.......","....o.....o...o.","x..x..h.x..x..o.",
   "a.......b.......a.....g.5.......a.......b.......c...b...a...g...","5..5..6.5..5..2.5..5..6.a..g..6.5..5..6.5..5..c.b..a..6.5.......", lead=s2.BELL, vib=20),
 T(190,"GROSSBUCHSTABE",(5,5),23,[(0,M),(5,M),(-3,m),(-5,M)],MAJOR,"K...S...K...S...",".oo..oo..oo..oo.","x.hxx.h.x.hxx.ho",
   "3.5.a...5.3.5...4.6.a...d.a.6...5.a.c...a.6.c...b.7.5...4.2.w.2.","c.cc.b.a5...e...d.dd.c.b6...f...e.ee.d.c5...a...g.a.g.f.e.d.b...", glide=4),
 T(191,"SPIEGELKABINETT",(5,4),25,[(0,m),(-2,M),(1,M),(0,m)],(0,1,4,5,7,8,10),"K..K..S...K.S...","..o...5...o...b.","xhx.hxh.xhx.hxho",
   "1.2.3.4.5...3...2.3.4.5.6...4...3.4.5.6.7...a...b.a.7.6.5.4.3.2.","a...3.4.5...3...b...4.5.6...4...c...5.6.7...5...b.a.7.6.5.......", res=11),
 T(192,"BANDWERK",(6,6),19,[(0,m),(3,M),(5,m),(-2,M)],DOR,"K.....S...K...S.","..o.5...o...5.o.","x..h..x.h..x..o.",
   "5.......6.5.4.3.5.......a.....g.a.......g.6.5.4.5...............","3.4.5...3.4.5...4.5.6...4.5.6...5.6.7...a.b.c...b...a...6.......", lead=s2.SOLO, vib=30, glide=10),
 T(193,"EREIGNISHORIZONT",(6,6),18,[(0,m),(-4,M),(0,m),(1,M)],HARM,"K...K...K...S...","..oo..oo..oo..oo","h.x.h.x.h.x.h.xo",
   "1...............3...............6.......5.......3...2...1...w...","a.......c.......e.......d.......f.......e.......c...b...a.......", lead=s2.SOLO, answer=s2.BELL, wave=0x21, fcut=0xB0, fsp=-5, res=13, glide=12),
 T(194,"KREISELTANZ",(4,4),22,[(0,m),(-4,M),(-7,M),(-5,M)],HARM,"K...S.K.K...S...",".o.o.o.o.o.o.o.o","x.x.h.x.x.h.x.o.",
   "a.5.3.5.a.5.c.5.f.c.a.c.f.c.a.c.d.a.6.a.d.a.f.a.g.e.b.e.7.e.b.g.","e...d.c.b...a...f...e.d.c...a...d...c.b.a...6...b...c...d...e...", answer=s2.LEAD),
]
if __name__ == "__main__":
    for s in S:
        d = sid.build(s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes, %.1f BPM" % sid.bpm(s))
