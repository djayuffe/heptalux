#!/usr/bin/env python3
"""The five hard XM songs of the shaft family, scenes 139-143: driven kick and snare, clipped bass, power chords, a screaming
lead. Ten channels: kick, snare, hats, bass, stabs, lead, octave, drone, ghost drums, metal. Needs only Python."""
import importlib.util, math, os, random
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("mm", os.path.join(ROOT, "tools", "make-modules.py")); mm = importlib.util.module_from_spec(spec); spec.loader.exec_module(mm)
KICK, SNARE, HAT, OPEN, BASS, MINOR, MAJOR, PAD, LEAD, LEAD2, DRUM = mm.KICK, mm.SNARE, mm.HAT, mm.OPEN, mm.BASS, mm.MINOR, mm.MAJOR, mm.PAD, mm.LEAD, mm.LEAD2, mm.DRUM

def drive(d, g): return [math.tanh(x * g) / math.tanh(g) for x in d]
def bank(s):
    r = random.Random(s["seed"]); R = 16726.0; b = mm.drums(s["seed"], s["tone"])
    ph = 0; d = []                                                                # kick: a fast drop into a clipped tail
    for i in range(5200): t = i / R; ph += (44 + s["tone"] + 300 * math.exp(-t * 55)) / R; d.append((math.sin(2 * math.pi * ph) * math.exp(-t * 6.5) + r.uniform(-1, 1) * math.exp(-t * 320) * 0.7) * min(1, (5200 - i) / 300))
    b[KICK] = (mm.norm(drive(mm.norm(d), s["kickdrive"]), 0.98), None)
    b[SNARE] = (mm.norm(drive(b[SNARE][0], 3.2), 0.95), None)
    cyc = lambda n, f, g: (mm.norm(drive([f(i / n) for i in range(n)], g), 0.92), 0)
    saw = lambda x: mm.shape("saw", x); sqr = lambda x: mm.shape("sqr", x, 0.3)
    b[BASS] = cyc(64, lambda x: saw(x) + 0.7 * sqr(x) + 0.5 * math.sin(2 * math.pi * x), s["bassdrive"])
    power = lambda f: cyc(128, lambda x: f(x * 4) + f(x * 6) + 0.7 * f(x * 8), 2.6)              # root, fifth, octave
    b[MINOR] = power(saw); b[MAJOR] = power(sqr)
    b[PAD] = (mm.norm(drive([sum(saw(i / 2048 * q + 0.31 * q) for q in (63, 64, 65)) for i in range(2048)], 2.0), 0.9), 0)
    b[LEAD] = cyc(64, lambda x: saw(x) + sqr(x * 2) * 0.6 + math.sin(2 * math.pi * x * 3) * 0.3, 3.5)
    b[LEAD2] = (mm.norm(drive([saw(i / 2048 * 64) + saw(i / 2048 * 65 + 0.4) + sqr(i / 2048 * 127) * 0.4 for i in range(2048)], 3.0), 0.9), 0)
    return b

# i intro, A riff, B riff with tune, d build, C everything, k half-time breakdown
def grid(s):
    key = s["key"]; prog = [int(x) for x in s["prog"].split()]; pats, order, names = [], [], {}; E = (0, 0, None, 0, 0)
    for sec in s["order"]:
        if sec in names: order.append(names[sec]); continue
        g = [[E] * 10 for _ in range(64)]; tune = (s["T2"] if sec == "C" else s["T1"]).split()
        for r in range(64):
            bar, st = r // 16, r % 16; root = prog[bar]
            def put(c, *v): g[r][c] = v
            low = key + root + 1
            while low >= 49: low -= 12
            while low < 37: low += 12
            hi = low + 24
            if sec == "k": kick = st in (0, 3, 10) or (bar == 3 and st in (12, 13))
            elif sec == "d": kick = st % (4 if bar < 2 else 2) == 0 and bar < 3
            else: kick = s["kick"][st] == "x"
            if kick: put(0, DRUM, KICK, None, 0, 0)
            if sec in "ABC" and s["snare"][st] == "x": put(1, DRUM, SNARE, None, 0, 0)
            if sec == "k" and st == 8: put(1, DRUM, SNARE, None, 0, 0)
            if sec == "d" and st % (8 if bar == 0 else 4 if bar == 1 else 2 if bar == 2 else 1) == 0: put(1, DRUM, SNARE, min(24 + r // 2, 56), 0, 0)
            if sec in "BC" and bar == 3 and st >= 12: put(1, DRUM, SNARE, 34 + st, 14, 0x93)          # retriggered fill
            h = s["hats"][st]
            if h != "." and sec in "iABC": put(2, DRUM, OPEN if h == "o" else HAT, 40 if h == "o" else 34 if st % 4 == 2 else 20, 0, 0)
            b = s["bass"][st]
            if b != "." and sec in "iABCk": put(3, low + {"0": 0, "o": 12, "1": 1, "6": 6, "7": 7}[b], BASS, None, 0, 0)
            elif sec == "d" and st % 2 == 0: put(3, low + bar, BASS, 30 + 8 * bar, 0, 0)
            elif st and g[r - 1][3][1]: put(3, 0, 0, None, 10, 0x0A)
            a = s["stab"][st]
            if a == "x" and sec in "ABCk": put(4, low + 12, MINOR if bar % 2 == 0 else MAJOR, 36 if sec != "k" else 46, 10, 0x08)
            elif st and g[r - 1][4][1]: put(4, 0, 0, None, 10, 0x0F)
            if r % 2 == 0 and sec in "BCk":
                t = tune[r // 2 % len(tune)]
                if t != ".":
                    n = key + int(t) + 13
                    while n > 88: n -= 12
                    put(5, n, LEAD, None, 3 if st in (6, 14) else 0, 0x60 if st in (6, 14) else 0)
                    if sec == "C": put(6, n + 12 if n + 12 <= 88 else n - 12, LEAD2, 18, 0, 0)
                elif sec == "k" and st % 8 == 6: put(5, 0, 0, None, 10, 0x06)
            if sec == "A" and st % 4 == 2: put(6, hi + (0, 1, 6, 1)[(st // 4 + bar) % 4], LEAD2, 14, 10, 0x0A)
            if st == 0 and sec in "idCk": put(7, low + 12, PAD, 22 if sec != "d" else 36, 2 if sec == "d" else 0, 1 if sec == "d" else 0)
            elif st == 8 and sec not in "idCk": put(7, 0, 0, None, 10, 0x08)
            if sec in "ABC" and st % 2 == 1 and s["ghost"][st] == "x": put(8, DRUM, SNARE, 8, 0, 0)
            if sec in "BCd" and s["metal"][st] == "x": put(9, DRUM + 13 + st % 3 * 5, HAT, 22, 0, 0)
        if sec == "i": g[0][9] = (DRUM - 12, OPEN, 40, 0, 0)
        names[sec] = len(pats); pats.append(g); order.append(names[sec])
    return order, pats
mm.grid, mm.bank = grid, bank

S = [
 dict(n="HAMMER SHAFT", file="139-hammer-shaft.xm", tempo=172, speed=6, ch=10, key=40, seed=51, tone=4, kickdrive=4.0, bassdrive=5.0, prog="0 0 1 -2", order="iABdCkdC",
      kick="x...x...x...x...", snare="....x.......x...", hats="..o...o...o...o.", bass=".00..00..00..01.", stab="x.....x.....x...", ghost=".......x.x.....x", metal="...x......x.....",
      T1="12 . 12 13 . 12 . 15  . 13 12 . 8 . 7 .", T2="24 . 25 24 19 . 24 27  25 . 24 . 20 19 . 13"),
 dict(n="RIFLED BORE", file="140-rifled-bore.xm", tempo=165, speed=6, ch=10, key=38, seed=52, tone=0, kickdrive=3.0, bassdrive=7.0, prog="0 -4 0 6", order="iAABdCCk",
      kick="x.....x.x.x.....", snare="....x.......x...", hats="hhohhhohhhohhhoh", bass="0.00.0o0.00.1.6.", stab="x..x..x.....x.x.", ghost=".x.......x...x..", metal="x.......x..x....",
      T1="12 . . 18 . . 13 .  12 . 19 . 18 . 13 .", T2="24 12 25 . 30 . 31 .  24 12 27 . 25 . 18 ."),
 dict(n="IRIS GATE", file="141-iris-gate.xm", tempo=178, speed=6, ch=10, key=42, seed=53, tone=6, kickdrive=5.0, bassdrive=4.0, prog="0 3 1 -1", order="iABdCBdC",
      kick="x..x..x...x.x...", snare="....x.......x..x", hats="h.ohh.ohh.ohh.oh", bass="000.000.000.0o01", stab="x.......x.....x.", ghost=".....x.....x....", metal="..x...x...x...xx",
      T1="19 . 20 . 19 . 15 .  19 . 22 . 20 . 19 .", T2="31 31 . 32 31 . 27 .  31 31 . 34 32 . 31 26"),
 dict(n="SHRAPNEL", file="142-shrapnel.xm", tempo=174, speed=6, ch=10, key=37, seed=54, tone=2, kickdrive=6.0, bassdrive=8.0, prog="0 1 0 -5", order="ikABdCkC",
      kick="x.x...x.x.x...xx", snare="....x.......x...", hats="ohhhohhhohhhohhh", bass="0..0..0.00.0..11", stab="x.x...x.........", ghost="...x...x...x.x.x", metal="x..x..x..x..x.x.",
      T1="12 . 0 . 13 . 0 .  18 . 0 . 13 . 12 1", T2="24 25 24 . 30 . 25 24  36 . 31 30 25 . 24 13"),
 dict(n="GRINDER", file="143-grinder.xm", tempo=160, speed=6, ch=10, key=39, seed=55, tone=-2, kickdrive=4.5, bassdrive=9.0, prog="0 0 -2 1", order="iAkBdCkC",
      kick="x..xx...x..xx...", snare="....x.......x...", hats="h.h.o.h.h.h.o.hh", bass="0000.0000.0000.6", stab="x...x...x.x.....", ghost=".......x.....x.x", metal="....x.......x...",
      T1="0 . 1 . 6 . 7 .  0 . 1 . 13 . 12 .", T2="24 . . 30 . . 31 .  25 . . 24 . 19 18 13"),
]
if __name__ == "__main__":
    for s in S:
        d = mm.write_xm(s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes")
