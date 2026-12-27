#!/usr/bin/env python3
"""The ten Berlin techno tracks, scenes 144-153: four to the floor, a rumble under it, off-beat hats, dub stabs and a short
sequence. Ten channels: kick, clap, hats, rumble, stab, sequence, echo, drone, ghost drum, ride. Needs only Python."""
import importlib.util, math, os, random
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("mm", os.path.join(ROOT, "tools", "make-modules.py")); mm = importlib.util.module_from_spec(spec); spec.loader.exec_module(mm)
KICK, SNARE, HAT, OPEN, BASS, MINOR, MAJOR, PAD, LEAD, LEAD2, DRUM = mm.KICK, mm.SNARE, mm.HAT, mm.OPEN, mm.BASS, mm.MINOR, mm.MAJOR, mm.PAD, mm.LEAD, mm.LEAD2, mm.DRUM
def drive(d, g): return [math.tanh(x * g) / math.tanh(g) for x in d]
def low(d, a, passes=2):
    for _ in range(passes):
        y = 0; out = []
        for x in d: y += a * (x - y); out.append(y)
        d = out
    return d

def bank(s):
    r = random.Random(s["seed"]); R = 16726.0; b = mm.drums(s["seed"], s["tone"]); noise = lambda: r.uniform(-1, 1)
    ph = 0; d = []                                                               # kick: long, round, pushed into the ceiling
    for i in range(6200): t = i / R; ph += (43 + s["tone"] + 190 * math.exp(-t * 48)) / R; d.append(math.sin(2 * math.pi * ph) * math.exp(-t * 4.6) * min(1, (6200 - i) / 900) + noise() * math.exp(-t * 420) * 0.45)
    b[KICK] = (mm.norm(drive(mm.norm(d), s["drive"]), 0.98), None)
    d = []; last = 0                                                             # clap: three smacks and a short room
    for i in range(3400): t = i / R; x = noise(); hp = x - last; last = x; e = math.exp(-((t % 0.011) * 260)) if t < 0.033 else math.exp(-(t - 0.033) * 22); d.append(hp * e)
    b[SNARE] = (mm.norm(low(d, 0.55, 1), 0.9), None)
    n = 4096; loop = low([noise() for _ in range(n)], 0.07, 3); m = max(abs(x) for x in loop)     # rumble: a sub with dirt on it
    b[BASS] = (mm.norm(drive([math.sin(2 * math.pi * 64 * i / n) + 0.9 * loop[i] / m * math.sin(math.pi * i / n) for i in range(n)], 1.8), 0.9), 0)
    saw = lambda x: mm.shape("saw", x)
    stab = lambda ratio: (mm.norm(low([sum(saw(i / 2048 * q * 4 + 0.19 * q) for q in ratio) * math.exp(-i / R * s["stabdec"]) * min(1, i / 30) for i in range(6000)], s["bright"]), 0.9), None)
    b[MINOR] = stab((10, 12, 15)); b[MAJOR] = stab((8, 9, 12))
    b[PAD] = (mm.norm(low([sum(saw(i / 4096 * q + 0.37 * q) for q in (63, 64, 65, 96)) for i in range(4096)], 0.16, 2), 0.85), 0)
    if s["voice"] == "acid":   c = [drive([saw(i / 64)], 4)[0] - 0.4 * mm.shape("sqr", 2 * i / 64, 0.2) for i in range(64)]
    elif s["voice"] == "blip": c = [mm.shape("sqr", i / 64, 0.18) for i in range(64)]
    else:                      c = [math.sin(2 * math.pi * i / 64 + 2.6 * math.sin(2 * math.pi * 7 * i / 64)) for i in range(64)]     # metal
    b[LEAD] = (mm.norm(c, 0.9), 0); b[LEAD2] = (mm.norm(low(c + c, 0.25, 2)[64:], 0.8), 0)
    return b

# i intro, A the groove, B with stab and sequence, d build, C everything, k breakdown
def grid(s):
    key = s["key"]; pats, order, names = [], [], {}; E = (0, 0, None, 0, 0); seq = s["seq"].split(); prog = [int(x) for x in s["prog"].split()]
    r = random.Random(s["seed"] + 1)
    for sec in s["order"]:
        if sec in names: order.append(names[sec]); continue
        g = [[E] * 10 for _ in range(64)]
        for row in range(64):
            bar, st = row // 16, row % 16
            def put(c, *v): g[row][c] = v
            root = key + prog[bar] + 1
            while root >= 45: root -= 12
            while root < 33: root += 12
            kick = s["kick"][st] == "x" and sec != "k" and not (sec == "d" and bar == 3)
            if kick: put(0, DRUM, KICK, None, 0, 0)
            if sec in "ABC" and s["clap"][st] == "x": put(1, DRUM, SNARE, 40, 0, 0)
            if sec == "d" and st % (8 if bar == 0 else 4 if bar == 1 else 2 if bar == 2 else 1) == 0: put(1, DRUM, SNARE, min(14 + row // 2, 48), 0, 0)
            h = s["hats"][st]
            if h != "." and not (sec == "i" and bar < 2): put(2, DRUM, OPEN if h == "o" else HAT, 42 if h == "o" else 30 if h == "x" else 14, 0, 0)
            if sec == "k":                                                       # breakdown: one soft swell a beat
                if st % 4 == 2: put(3, root, BASS, 30, 0, 0)
                elif st % 4 == 0: put(3, 0, 0, 0, 0, 0)
            elif sec != "d" or bar < 3:                                          # the rumble ducks under each kick by hand
                if st % 4 == 1: put(3, root + (1 if bar == 3 and st == 13 else 0), BASS, 22, 0, 0)
                else: put(3, 0, 0, (0, 22, 46, 34)[st % 4], 0, 0)
            if s["stab"][st] == "x" and sec in "BCk" and (bar % 2 == 0 or sec == "C"): put(4, root + 12, MINOR if bar < 3 else MAJOR, 40 if sec != "k" else 50, 0, 0)
            elif s["stab"][(st - 3) % 16] == "x" and sec in "BCk" and (bar % 2 == 0 or sec == "C"): put(4, root + 12, MINOR if bar < 3 else MAJOR, 14, 0, 0)    # its dub echo
            if sec in "BCdk":
                t = seq[row % len(seq)]
                if t != ".":
                    n = root + 24 + int(t); v = 18 + (10 if st % 4 == 2 else 0) + (min(row // 3, 20) if sec == "d" else 8 if sec == "C" else 0)
                    put(5, n, LEAD, min(v, 48), 0, 0)
                    if row + 3 < 64: g[row + 3][6] = (n, LEAD2, v // 2, 0, 0)
                elif g[row - 1][5][0]: put(5, 0, 0, None, 10, 0x0F)
                if row and g[row - 1][6][0] and not g[row][6][0]: put(6, 0, 0, None, 10, 0x0F)
            if row == 0: put(7, root + 12, PAD, {"i": 16, "A": 12, "B": 18, "d": 30, "C": 18, "k": 40}[sec], 0, 0)
            if sec in "ACB" and st % 2 == 1 and s["ghost"][st] == "x": put(8, DRUM + 7, SNARE, 7, 0, 0)
            if sec == "C" and st % 4 == 2: put(9, DRUM + 19, OPEN, 20, 0, 0)
        names[sec] = len(pats); pats.append(g); order.append(names[sec])
    return order, pats
mm.grid, mm.bank = grid, bank

X = "x...x...x...x..."
def T(n, file, tempo, key, seed, voice, **k):
    s = dict(n=n, file=file, tempo=tempo, speed=6, ch=10, key=key, seed=seed, voice=voice, tone=0, drive=2.6, stabdec=7.0, bright=0.3, prog="0 0 0 -2", order="iABdCkdC",
             kick=X, clap="....x.......x...", hats="..o...o...o...o.", stab="..........x.....", ghost=".......x.....x..", seq="0 . . 0 . . 12 . . 0 . . 3 . . .")
    s.update(k); return s
S = [
 T("TURBINE HALL", "144-turbine-hall.xm", 134, 41, 71, "blip", hats="x.o.x.o.x.o.x.o.", drive=3.2),
 T("UNTERGRUND", "145-untergrund.xm", 138, 38, 72, "acid", seq="0 0 12 0 . 0 1 0 12 . 0 3 0 . 0 13", hats=".xo..xo..xo..xo.", prog="0 0 1 0"),
 T("PLATTENBAU", "146-plattenbau.xm", 128, 43, 73, "blip", clap="....x.......x..x", seq="0 . 7 . . 12 . . 3 . . 7 . . 10 .", stab="x.....x.........", tone=3),
 T("MENGE", "147-menge.xm", 132, 40, 74, "acid", hats="x.ox..oxx.ox..ox", seq="0 . 0 . 3 . . 0 . 0 . 5 . . 1 .", drive=3.6, stab="..x.......x.....", stabdec=5.0),
 T("SUBDRUCK", "148-subdruck.xm", 126, 36, 75, "metal", kick="x...x...x...x.x.", clap="............x...", seq="0 . . . . . 6 . . . . . . . 1 .", drive=2.0, stabdec=4.0, bright=0.2),
 T("RILLE", "149-rille.xm", 130, 45, 76, "blip", seq="0 3 . 7 . 0 . 10 . 3 . 7 0 . 12 .", hats="..o...o...o...ox", stab="x.........x.....", prog="0 0 -4 -2"),
 T("INTERFERENZ", "150-interferenz.xm", 136, 39, 77, "metal", seq="0 . 1 0 . 1 0 . 1 0 . 1", hats="xxoxxxoxxxoxxxox", tone=-2),
 T("GITTER", "151-gitter.xm", 141, 37, 78, "metal", kick="x...x...x..x..x.", seq=". . 0 . . . 12 . . . 0 0 . . 6 .", drive=4.5, clap="....x.......x...", ghost=".x.....x.x.....x"),
 T("ROHRPOST", "152-rohrpost.xm", 133, 42, 79, "acid", seq="0 12 0 . 3 0 . 15 0 . 0 10 . 7 0 .", prog="0 -2 0 1", stab="............x..."),
 T("SECHZEHN", "153-sechzehn.xm", 140, 40, 80, "blip", seq="0 . . 0 . . 0 . . 0 . . 0 . 0 .", hats="..o...o...o...o.", drive=4.0, clap="....x.......x.x."),
]
if __name__ == "__main__":
    for s in S:
        d = mm.write_xm(s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes")
