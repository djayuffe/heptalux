#!/usr/bin/env python3
"""Writes the ten modules of scenes 118-127, each in another original tracker format. Songs and samples are made here:
no recordings, every sample is calculated. Needs only Python."""
import importlib.util, math, os, random, struct
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("ahx", os.path.join(ROOT, "tools", "make-ahx.py")); ahx = importlib.util.module_from_spec(spec); spec.loader.exec_module(ahx)
KICK, SNARE, HAT, OPEN, BASS, MINOR, MAJOR, PAD, LEAD, LEAD2 = range(1, 11)      # the picture reads these numbers
DRUM = 73                                                                       # drums are recorded an octave up: 16.7 kHz

# ---------------------------------------------------------------- samples: (values -1..1, loop start or None)
def shape(kind, x, w=0.5):
    x -= math.floor(x)
    if kind == "sqr": return sum(math.sin(2 * math.pi * k * x) / k * math.sin(math.pi * k * w) * 1.6 for k in range(1, 12)) * 0.62
    if kind == "saw": return sum(math.sin(2 * math.pi * k * x) / k for k in range(1, 13)) * 0.55
    if kind == "tri": return sum((-1) ** (k // 2) * math.sin(2 * math.pi * k * x) / k ** 2 for k in range(1, 12, 2)) * 0.80
    if kind == "org": return (math.sin(2 * math.pi * x) + 0.6 * math.sin(4 * math.pi * x) + 0.4 * math.sin(6 * math.pi * x) + 0.3 * math.sin(16 * math.pi * x)) * 0.45
    if kind == "reed": return sum(math.sin(2 * math.pi * k * x) * math.exp(-((k - 4) / 2.5) ** 2) for k in range(1, 10)) * 0.42
    return math.sin(2 * math.pi * x)
def norm(d, g=0.96):
    m = max(abs(x) for x in d) or 1
    return [x / m * g for x in d]
def drums(seed, tone):
    r = random.Random(seed); n = lambda: r.uniform(-1, 1); R = 16726.0; out = {}
    ph = 0; d = []
    for i in range(4600): t = i / R; ph += (46 + tone + 230 * math.exp(-t * 42)) / R; d.append((math.sin(2 * math.pi * ph) * math.exp(-t * 9) + n() * math.exp(-t * 260) * 0.5) * min(1, (4600 - i) / 400))
    out[KICK] = (norm(d), None); ph = 0; d = []; hp = 0; last = 0
    for i in range(3600): t = i / R; ph += (178 + 2 * tone + 90 * math.exp(-t * 60)) / R; x = n(); hp = 0.6 * (hp + x - last); last = x; d.append((math.sin(2 * math.pi * ph) * math.exp(-t * 26) * 0.8 + hp * math.exp(-t * 15) * 1.1) * min(1, (3600 - i) / 300))
    out[SNARE] = (norm(d), None)
    for k, ln, dec in ((HAT, 900, 75), (OPEN, 4000, 14)):
        d = []; a = b = la = 0
        for i in range(ln): t = i / R; x = n() * 0.7 + 0.5 * math.copysign(1, math.sin(2 * math.pi * 5230 * t)) * math.copysign(1, math.sin(2 * math.pi * 7411 * t)); a = 0.45 * (a + x - la); la = x; d.append(a * math.exp(-t * dec) * min(1, (ln - i) / 100))
        out[k] = (norm(d, 0.8), None)
    return out
def cycle(kind, n=32, w=0.5): return (norm([shape(kind, i / n, w) for i in range(n)], 0.9), 0)
def chord(kind, ratio, w=0.5):                                                    # three notes in one loop: 10:12:15 or 4:5:6
    n = 32 * ratio[0]; return (norm([sum(shape(kind, i / n * q, w) for q in ratio) for i in range(n)], 0.95), 0)
def wide(kind, w=0.5):                                                           # 64 periods, three a little apart
    return (norm([sum(shape(kind, i / 2048 * q + 0.3 * q, w) for q in (63, 64, 65)) for i in range(2048)], 0.95), 0)
def bell(parts, dec, n=9000):                                                     # struck metal; partials decay on their own
    return (norm([sum(a * math.sin(2 * math.pi * 8363 / 32 * f * i / 8363) * math.exp(-i / 8363 * dec * (0.6 + 0.4 * f)) for f, a in parts) * min(1, i / 20) * min(1, (n - i) / 800) for i in range(n)]), None)
def bank(s):
    b = drums(s["seed"], s["tone"]); k = s["kinds"]
    b[BASS] = cycle(k[0], 64, 0.4); b[MINOR] = chord(k[1], (10, 12, 15), 0.3); b[MAJOR] = chord(k[1], (4, 5, 6), 0.3); b[PAD] = wide(k[2]); b[LEAD] = k[3] if isinstance(k[3], tuple) else cycle(k[3], 32, 0.25); b[LEAD2] = k[4] if isinstance(k[4], tuple) else wide(k[4])
    return b
BELL = bell(((1, 1), (2.0, .5), (2.99, .45), (4.2, .25), (5.4, .2)), 2.6); GLASS = bell(((1, 1), (2.76, .5), (5.4, .3)), 2.0); PIANO = bell(((1, 1), (2.001, .7), (3.003, .5), (4.01, .35), (5.02, .22), (6.03, .15), (7.05, .1)), 1.9)

# ---------------------------------------------------------------- songs
# key is a midi note, progression in semitones with m/M; bass and stabs are sixteenths of a bar; leads are 32 eighths
S = [
 dict(n="MUSIC BOX", file="118-music-box.thx", kind="thx", speed=7, key=60, prog="0M -3m 5M 7M", bass="0.....0...7.....", arp="x...x.x...x.x...", drums="k...h...k..h.h..", fill="k...h.h.k.h.s.h.", lead=10, grit=0, bright=20, phrases=5,
  A="24 . 19 16 24 . 19 .  21 . 16 12 21 . 24 .  17 . 21 24 29 . 24 21  19 . 23 26 31 . . .", B="28 . 26 24 28 . 31 .  28 . 24 21 24 . . .  29 . 28 26 24 . 21 .  26 . 23 19 23 . 26 ."),
 dict(n="STONE CHOIR", file="119-stone-choir.hvl", kind="hvl", speed=8, key=50, prog="0m -4M 3M -2M", bass="0.......0...7...", arp="x.....x...x.....", drums="k.....h.s.....h.", fill="k.....k.s..sk.ss", lead=9, grit=5, bright=18, phrases=4,
  A="12 . . . 14 . 15 .  12 . . . 8 . . .  7 . . . 10 . 15 .  14 . . . 10 . . .", B="19 . . . 20 . 19 .  15 . . . 12 . 15 .  19 . 22 . 19 . 15 .  17 . . . 14 . 10 ."),
 dict(n="BALLISTICS", file="120-ballistics.mod", kind="st15", tempo=140, speed=6, key=52, prog="0m 0m 3M -2M", bass="0..0..0..0..0.3.", arp="x..x..x..x..x.x.", drums="k..k..s..k..s.h.", fill="k..k..s.s.k.ssss", ch=4, seed=20, tone=6, kinds=("saw", "sqr", "saw", "sqr", "tri"), order="iAABbBCe",
  A="12 . 12 15 . 12 . 19  . 17 . 15 . 12 . 10  15 . 15 19 . 15 . 22  . 21 . 17 . 14 . 10", B="24 . 22 . 19 . 24 .  27 . 26 . 24 . 19 .  22 . 19 . 15 . 22 .  26 . 24 . 22 . 17 ."),
 dict(n="GRAND ACTION", file="121-grand-action.mod", kind="mk", tempo=132, speed=6, key=57, prog="0m 5m -2M 3M", bass="0...7...o...7...", arp="..x...x...x..x.x", drums="k...h.k.s...h.h.", fill="k...h.k.s.k.s.ss", ch=4, seed=21, tone=0, kinds=("tri", "tri", "org", PIANO, PIANO), order="iABAbBCe",
  A="12 15 19 24 22 19 15 12  17 20 24 29 27 24 20 17  14 17 22 26 24 22 17 14  15 19 22 27 26 22 19 15", B="24 . 23 24 27 . 24 .  29 . 27 24 20 . 24 .  26 . 24 22 17 . 22 .  27 26 24 22 19 . 14 ."),
 dict(n="CONTAINER PORT", file="122-container-port.mod", kind="flt8", tempo=116, speed=6, key=53, prog="0m -5m -4M -2M", bass="0..o..0...o.0.7.", arp="..x..x....x..x..", drums="k.....k...k.....", snare="....s.......s...", hats="h.h.h.ohh.h.h.oh", ch=8, seed=22, tone=-4, kinds=("sqr", "saw", "saw", "saw", "sqr"), order="iABAbBCe",
  A="12 . . 10 12 . 15 .  7 . . 5 7 . 10 .  8 . . 12 15 . 19 .  17 . . 14 10 . . .", B="19 . 19 20 19 . 15 .  14 . 14 15 14 . 10 .  12 . 15 . 20 . 24 .  22 . 17 . 22 . 26 ."),
 dict(n="FIREWORKS", file="123-fireworks.mod", kind="8chn", tempo=126, speed=6, key=55, prog="0M 5M -3m 7M", bass="0.0.0.0.7.0.o.7.", arp="x..x..x.x..x..x.", drums="k...k...k...k.k.", snare="....s.......s..s", hats="..o...o...o...o.", ch=8, seed=23, tone=2, kinds=("saw", "sqr", "org", "sqr", BELL), order="iABAbBCe",
  A="16 . 19 24 . 19 16 .  17 . 21 24 . 21 17 .  12 . 16 21 . 16 12 .  14 . 19 23 . 26 . .", B="28 . . 26 24 . 19 .  29 . . 28 24 . 21 .  28 . . 24 21 . 24 .  26 . 23 . 19 . 31 ."),
 dict(n="STRIP CHART", file="124-strip-chart.s3m", kind="s3m", tempo=136, speed=6, key=50, prog="0m 1M 0m -2m", bass="0.00.0.00.0.0010", arp="....x.......x.x.", drums="k..k..k...k..k..", snare="....s.......s...", hats="hhohhhohhhohhhoh", ch=8, seed=24, tone=4, kinds=("saw", "sqr", "saw", "reed", "saw"), order="iABAbBCe",
  A="12 . . 13 . . 12 .  17 . . 13 . . 8 .  12 . . 15 . . 19 .  10 . . 13 . . 17 .", B="24 . 25 24 . 19 . .  25 . 24 20 . 17 . .  24 . 27 24 . 19 . .  22 . 25 22 . 17 . 13"),
 dict(n="LIFTS", file="125-lifts.xm", kind="xm", tempo=122, speed=6, key=57, prog="0m 3M 5m -4M", bass="0.o.0..o.0o.0.7.", arp=".x..x..x..x..x..", drums="k...k...k...k...", snare="....s.......s...", hats="..o...o.h.o.h.oh", ch=10, seed=25, tone=1, kinds=("sqr", "saw", "saw", "org", "reed"), order="iABAbBCe",
  A="12 . 19 . 17 . 15 .  15 . 22 . 19 . 15 .  17 . 24 . 20 . 17 .  12 . 15 . 20 . 24 .", B="24 . 27 . 31 . 29 27  27 . 22 . 19 . 22 .  29 . 24 . 20 . 24 .  27 . 24 . 20 . 19 ."),
 dict(n="STILL WATER", file="126-still-water.it", kind="it", tempo=84, speed=6, key=52, prog="0m -4M 3M -2s", bass="0.......7.......", arp="x...............", drums="k.........k.....", snare="........s.......", hats="....h.......h.h.", ch=8, seed=26, tone=-6, kinds=("tri", "tri", "org", GLASS, BELL), order="iABAbBe",
  A="24 . 19 . 15 . 19 .  20 . 15 . 12 . 15 .  27 . 22 . 19 . 22 .  26 . 22 . 17 . 14 .", B="31 . . 27 24 . . 19  32 . . 27 24 . . 20  34 . . 31 27 . . 22  29 . . 26 22 . . 17"),
 dict(n="TYPEWRITER", file="127-typewriter.stm", kind="stm", tempo=125, speed=5, key=55, prog="0M 9m 2m 7M", bass="0...7...0..07...", arp="..x...x...x...x.", drums="k.h.s.hhk.k.s.h.", fill="k.h.s.hhk.s.ssss", ch=4, seed=27, tone=3, kinds=("tri", "sqr", "sqr", "sqr", "tri"), order="iABAbBCe",
  A="19 . 21 19 16 . 12 .  21 . 24 21 16 . 12 .  17 . 21 17 14 . 9 .  19 . 23 19 14 . 11 .", B="24 23 24 28 . 24 19 .  24 23 24 28 . 21 . .  26 25 26 29 . 26 21 .  26 25 26 31 . 23 . ."),
]

def grid(s):                                                                      # order and patterns: rows of cells (note, ins, vol, fx, par); fx as in ProTracker
    prog = [(int(x[:-1]), x[-1]) for x in s["prog"].split()]; ch, pats, order, names = s["ch"], [], [], {}; key = s["key"]; e = (0, 0, None, 0, 0)
    for sec in s["order"]:
        if sec in names: order.append(names[sec]); continue
        g = [[e] * ch for _ in range(64)]; quiet, brk = sec in "ie", sec == "b"; tune = {"A": s["A"], "B": s["B"], "b": s["A"], "C": s["B"]}.get(sec, "").split(); last = {}
        for r in range(64):
            bar, st = r // 16, r % 16; root, q = prog[bar]; full = not (sec == "i" and bar < 2) and not (sec == "e" and bar > 1); fill = bar == 3 and sec not in "i"
            low = key + root + 1; low -= 12 * ((low - 37) // 12) if low >= 49 else 0
            while low < 49: low += 12
            bass = {"0": 0, "o": 12, "7": 7, "3": 3, "1": 1}.get(s["bass"][st]); stab = s["arp"][st] == "x"; ci = MINOR if q == "m" else MAJOR if q == "M" else PAD
            hi = key + root + 1
            while hi < 58: hi += 12
            while hi > 70: hi -= 12
            put = lambda c, *v: g[r].__setitem__(c, v)
            if ch == 4:
                d = (s["fill"] if fill else s["drums"])[st]
                if brk and bar < 3 and d in "ks" and st: d = "h"
                if sec == "i" and bar < 1 and d == "s": d = "h"
                if d != ".": i = " ksho".index(d); put(0, DRUM, i, None, *((14, 0x93) if d == "s" and fill and st > 12 else (0, 0)))
                if bass is not None and not (brk and bar < 2) and full: put(1, low + bass, BASS, None, 0, 0)
                elif bass is None and st and g[r - 1][1][1]: put(1, 0, 0, None, 10, 0x04)
                if stab and not (sec == "i" and bar < 2): put(2, hi, ci, 40, 10, 0x05)
                elif g[r - 1][2][1] and st: put(2, 0, 0, None, 10, 0x04)
            else:
                if s["drums"][st] == "k" and not (brk and bar < 2): put(0, DRUM, KICK, None, 0, 0)
                sn = s["snare"][st] == "s" or (fill and st > 11 and sec in "ABC")
                if sn and full and not (sec == "i"): put(1, DRUM, SNARE, 40 + 2 * st if fill and st > 11 else None, 0, 0)
                h = s["hats"][st]
                if h != "." and full: put(2, DRUM, OPEN if h == "o" else HAT, 44 if st % 4 == 2 else 30, 0, 0)
                if bass is not None and not (brk and bar < 2): put(3, low + bass, BASS, None, 0, 0)
                elif st and g[r - 1][3][1]: put(3, 0, 0, None, 10, 0x05)
                if stab and not (sec == "i" and bar < 2): put(4, hi, ci, 42, 10, 0x04)
                elif st and g[r - 1][4][1]: put(4, 0, 0, None, 10, 0x03)
                if st == 0 and sec in "bCBe": put(7, hi if hi < 66 else hi - 12, PAD, 20, 0, 0)
                elif sec in "bCBe": put(7, 0, 0, None, 10, 0x10 if st < 6 and st % 2 else 0x01 if st > 8 else 0)
                if ch > 8 and st in (0, 6, 12) and sec not in "i": put(8, low + 12 + (0, 7, 12)[st // 6], PAD, 26, 10, 0x02)
                if ch > 9 and st in (3, 9, 14) and sec in "BC": put(9, hi + (7, 12, 3 if q == "m" else 4)[(3, 9, 14).index(st)], LEAD, 22, 10, 0x02)
            if tune and r % 2 == 0:
                t = tune[r // 2]; c = 3 if ch == 4 else 5; ins = LEAD2 if sec in "BC" else LEAD
                if t != ".":
                    n = key + int(t) + 1 - (12 if key + int(t) + 1 > 84 else 0); held = all(x == "." for x in tune[r // 2 + 1:r // 2 + 3]); tie = sec == "C" and r % 16 == 6 and last.get("n")
                    put(c, n, ins, None, 3, 0x30) if tie else put(c, n, ins, None, 0, 0); last["n"] = n; last["r"] = r
                    if ch > 4 and r + 3 < 64: g[r + 3][6] = (n, ins, 22, 0, 0)
                elif last and r - last["r"] >= 3: put(c, 0, 0, None, 4, 0x46)
        if sec == "i": g[0][0] = (DRUM, KICK, None, 0, 0)
        names[sec] = len(pats); pats.append(g); order.append(names[sec])
    return order, pats

s8 = lambda d: bytes(max(-127, min(127, round(x * 127))) & 255 for x in d)
pad = lambda t, n: t.encode()[:n].ljust(n, b"\0")
NAMES = [None, "kick", "snare", "hat", "open hat", "bass", "minor chord", "major chord", "pad", "lead", "second lead"]
VOLS = {KICK: 64, SNARE: 56, HAT: 34, OPEN: 32, BASS: 54, MINOR: 40, MAJOR: 40, PAD: 30, LEAD: 44, LEAD2: 44}

def write_mod(s):
    order, pats = grid(s); b = bank(s); st15 = s["kind"] == "st15"; period = lambda n: round(428 * 2 ** ((61 - n) / 12)); out = [pad("HEPTALUX " + s["n"], 20)]; data = []
    for i in range(1, 16 if st15 else 32):
        d, lp = b.get(i, ([], None)); d = s8(d); d += b"\0" * (len(d) & 1); data.append(d); out.append(pad(NAMES[i] if i < 11 else "", 22) + struct.pack(">HBBHH", len(d) // 2, 0, VOLS.get(i, 0), 0 if lp is None else lp if st15 else lp // 2, 1 if lp is None else len(d) // 2))
    flt = s["kind"] == "flt8"; o = [x * 2 if flt else x for x in order]; out.append(bytes([len(o), 120 if st15 else 127]) + bytes(o).ljust(128, b"\0")); out.append({"st15": b"", "mk": b"M.K.", "flt8": b"FLT8", "8chn": b"8CHN"}[s["kind"]])
    def cell(c, r):
        n, i, v, f, p = c
        if v is not None and not (f == 10 and p) : f, p = 12, v
        elif v is not None and n: f, p = 12, v
        if r == 0 and not (n or f): f, p = 15, s["speed"]
        per = period(n) if n else 0; return bytes([i & 0xF0 | per >> 8, per & 255, (i & 15) << 4 | f, p])
    for k, g in enumerate(pats):
        rows = [[cell(c, 9) for c in r] for r in g]
        if k == 0:                                                                # tempo and speed on the first two rows, where nothing else happens
            for r, val in ((0, s["speed"]), (1, s["tempo"])):
                c = next(c for c in range(s["ch"] - 1, -1, -1) if not g[r][c][3] and g[r][c][2] is None); x = rows[r][c]; rows[r][c] = x[:2] + bytes([x[2] & 0xF0 | 15, val])
        for part in ((range(0, 4), range(4, 8)) if flt else (range(s["ch"]),)): out += [rows[r][c] for r in range(64) for c in part]
    return b"".join(out + data)

def st3(f, p, first):                                                              # ProTracker to Scream Tracker letters
    if f == 10: return (4, p) if p else (4, 0)
    if f == 3: return 7, p
    if f == 4: return 8, p
    if f == 14 and p >> 4 == 9: return 17, p & 15
    return 0, 0
def write_stm(s):
    order, pats = grid(s); b = bank(s); at = 1168 + 1024 * len(pats); ins, data = [], []
    for i in range(1, 32):
        d, lp = b.get(i, ([], None)); d = s8(d); d += b"\0" * (-len(d) % 16); real = len(b[i][0]) if i in b else 0
        ins.append(pad((NAMES[i] if i < 11 else "").replace(" ", "")[:8], 12) + b"\0\0" + struct.pack("<HHHHBBH", at >> 4 if d else 0, real, 0, real if lp is not None else 0xFFFF, VOLS.get(i, 0), 0, 8363) + b"\0" * 6); data.append(d); at += len(d)
    head = pad("HEPTALUX " + s["n"], 20) + b"!Scream!" + bytes([0x1A, 2, 2, 21, s["speed"] << 4, len(pats), 64]) + b"\0" * 13; body = b""
    for g in pats:
        for r in g:
            for n, i, v, f, p in r:
                fx, q = st3(f, p, 0)
                if fx == 4 and not q: fx = 0
                if fx == 17: fx = q = 0
                v = 65 if v is None else v; note = (n - 37) // 12 << 4 | (n - 37) % 12 if n else 255; body += bytes([note, i << 3 | v & 7, (v & 0x78) << 1 | fx, q])
    return head + b"".join(ins) + bytes(order).ljust(128, b"\x63") + body + b"".join(data)
def write_s3m(s):
    order, pats = grid(s); b = bank(s); order = order + [255] * (2 - len(order) % 2 if len(order) % 2 == 0 else 1); n = 10; ptr = 0x60 + len(order) + 2 * n + 2 * len(pats) + 32; blob = b""; base = (ptr + 15) // 16 * 16
    def add(d): nonlocal blob; o = base + len(blob); blob += d + b"\0" * (-len(d) % 16); return o >> 4
    P = []
    for g in pats:
        d = b""
        for k, r in enumerate(g):
            for c, (nt, i, v, f, p) in enumerate(r):
                fx, q = st3(f, p, 0)
                if c == 5 and fx == 8 and k % 8 > 4: fx, q = 21, 0x86                    # fine vibrato at the end of long notes
                if fx == 4 and not q: fx = 0
                w = c | (32 if nt else 0) | (64 if v is not None else 0) | (128 if fx else 0)
                if w > 31: d += bytes([w]) + (bytes([(nt - 13) // 12 << 4 | (nt - 13) % 12, i]) if nt else b"") + (bytes([v]) if v is not None else b"") + (bytes([fx, q]) if fx else b"")
            d += b"\0"
        P.append(add(struct.pack("<H", len(d) + 2) + d))
    I = []
    for i in range(1, 11):
        d, lp = b[i]; o = add(s8(d) if False else bytes((x + 128) & 255 for x in s8(d))); I.append(add(b"\1" + pad(NAMES[i].replace(" ", "")[:8], 12) + bytes([o >> 16]) + struct.pack("<HIIIBBBBI", o & 0xFFFF, len(d), lp or 0, len(d) if lp is not None else 0, VOLS[i], 0, 0, 1 if lp is not None else 0, 8363) + b"\0" * 12 + pad(NAMES[i], 28) + b"SCRS"))
    h = pad("HEPTALUX " + s["n"], 28) + b"\x1a\x10\0\0" + struct.pack("<HHHHHH", len(order), n, len(pats), 0, 0x1320, 2) + b"SCRM" + bytes([64, s["speed"], s["tempo"], 0xB0, 16, 252]) + b"\0" * 10 + bytes([0, 1, 8, 2, 9, 3, 10, 11] + [255] * 24)
    h += bytes(order) + b"".join(struct.pack("<H", x) for x in I + P) + bytes([32 | x for x in (8, 7, 10, 8, 4, 10, 3, 12)] + [0] * 24); return h.ljust(base, b"\0") + blob
def write_xm(s):
    order, pats = grid(s); b = bank(s); out = b"Extended Module: " + pad("HEPTALUX " + s["n"], 20) + b"\x1a" + pad("HEPTALUX", 20) + struct.pack("<HIHHHHHHHH", 0x104, 276, len(order), 0, s["ch"], len(pats), 10, 1, s["speed"], s["tempo"]) + bytes(order).ljust(256, b"\0")
    for g in pats:
        d = b""
        for r in g:
            for c, (n, i, v, f, p) in enumerate(r):
                vol = 0 if v is None else v + 16; x = 0x80 | (1 if n else 0) | (2 if i else 0) | (4 if vol else 0) | (8 if f else 0) | (16 if p and f else 0); d += bytes([x]) + b"".join(bytes([q]) for q, k in ((n - 12, 1), (i, 2), (vol, 4), (f, 8), (p, 16)) if x & k)
        out += struct.pack("<IBHH", 9, 0, 64, len(d)) + d
    env = lambda pts: b"".join(struct.pack("<HH", *q) for q in pts).ljust(48, b"\0")
    E = {BASS: ([(0, 64), (6, 44), (40, 20), (60, 0)], 1, 400), MINOR: ([(0, 64), (10, 30), (60, 0)], 1, 0), MAJOR: ([(0, 64), (10, 30), (60, 0)], 1, 0), PAD: ([(0, 0), (12, 64), (40, 50), (90, 30)], 3, 600), LEAD: ([(0, 64), (8, 46), (120, 26)], 3, 900), LEAD2: ([(0, 40), (4, 64), (30, 44), (120, 30)], 3, 900)}
    for i in range(1, 11):
        d, lp = b[i]; v, ty, fade = E.get(i, ([(0, 64), (100, 64)], 0, 0)); pn = [(0, 32), (24, 12), (48, 32), (72, 52), (96, 32)] if i in (LEAD2, PAD) else [(0, 32)]; raw = s8(d); dl = bytes((raw[k] - (raw[k - 1] if k else 0)) & 255 for k in range(len(raw)))
        out += struct.pack("<I", 263) + pad(NAMES[i], 22) + b"\0" + struct.pack("<HI", 1, 40) + b"\0" * 96 + env(v) + env(pn) + bytes([len(v), len(pn), len(v) - 1, 0, 0, 0, 0, len(pn) - 1, ty, 5 if len(pn) > 1 else 0, 0, 40 if i in (LEAD, LEAD2) else 0, 5 if i in (LEAD, LEAD2) else 0, 10]) + struct.pack("<H", fade) + b"\0" * 22
        out += struct.pack("<IIIBbBBbB", len(d), 0, len(d) if lp is not None else 0, VOLS[i], 0, 1 if lp is not None else 0, {HAT: 160, OPEN: 100, MINOR: 90, MAJOR: 90, LEAD: 150}.get(i, 128), 0, 0) + pad(NAMES[i], 22) + dl
    return out
def write_it(s):
    order, pats = grid(s); b = bank(s); order = order + [255]; ni = 10; hd = 0xC0 + len(order) + 4 * (ni + ni + len(pats)); blob = b""; off = {"i": [], "s": [], "p": []}
    def add(k, d): nonlocal blob; off[k].append(hd + len(blob)); blob += d
    env = lambda fl, pts, sus=0: (bytes([fl, len(pts), 0, 0, sus, sus]) + b"".join(struct.pack("<bH", y, x) for x, y in pts)).ljust(82, b"\0")
    for i in range(1, 11):
        long1 = i in (PAD, MINOR, MAJOR, LEAD, LEAD2); v = {BASS: env(5, [(0, 64), (20, 40), (60, 0)], 1), MINOR: env(1, [(0, 0), (4, 64), (90, 20), (170, 0)]), MAJOR: env(1, [(0, 0), (4, 64), (90, 20), (170, 0)]), PAD: env(5, [(0, 0), (30, 64), (200, 0)], 1)}.get(i, env(0, [(0, 64), (10, 64)])); pit = env(0x81, [(0, 24), (30, 0), (150, -20)]) if i in (MINOR, MAJOR, PAD) else env(0, [(0, 0), (10, 0)])
        keys = b"".join(bytes([n, i]) for n in range(120)); add("i", b"IMPI" + pad(NAMES[i].replace(" ", ""), 12) + b"\0" + bytes([3 if long1 else 0, 2 if i > BASS else 0, 0]) + struct.pack("<H", 14 if long1 else 60) + bytes([256 - 0 & 255, 60, 128, 32 | 128, 0, 0]) + b"\0" * 4 + pad(NAMES[i], 26) + bytes([0x80 | 96 if i in (MINOR, MAJOR, PAD) else 0, 0x80 | 30 if i in (MINOR, MAJOR) else 0, 0, 0, 0, 0]) + keys + v + env(0, [(0, 0), (10, 0)]) + pit + b"\0" * 4)
    raw = {i: s8(b[i][0]) for i in range(1, 11)}; sp = hd + len(blob) + 80 * 10
    for i in range(1, 11):
        lp = b[i][1]; add("s", b"IMPS" + pad(NAMES[i].replace(" ", ""), 12) + b"\0" + bytes([64, 1 | (16 if lp is not None else 0), VOLS[i]]) + pad(NAMES[i], 26) + bytes([1, 0]) + struct.pack("<IIIIIII", len(raw[i]), lp or 0, len(raw[i]) if lp is not None else 0, 8363, 0, 0, sp) + b"\0" * 4); sp += len(raw[i])
    blob += b"".join(raw[i] for i in range(1, 11))
    for g in pats:
        d = b""
        for k, r in enumerate(g):
            for c, (n, i, v, f, p) in enumerate(r):
                fx, q = st3(f, p, 0)
                if fx == 4 and (not q or c in (4, 7)): fx = 0                              # envelopes do it here
                if c == 5 and n: fx, q = 24, 128 + int(90 * math.sin(k * 0.7))              # each note of the tune from another side
                m = (1 if n else 0) | (2 if i else 0) | (4 if v is not None else 0) | (8 if fx else 0)
                if m: d += bytes([c + 1 | 128, m]) + (bytes([n - 1]) if n else b"") + (bytes([i]) if i else b"") + (bytes([v]) if v is not None else b"") + (bytes([fx, q]) if fx else b"")
            d += b"\0"
        add("p", struct.pack("<HHI", len(d), 64, 0) + d)
    h = b"IMPM" + pad("HEPTALUX " + s["n"], 26) + b"\x04\x10" + struct.pack("<HHHHHHHH", len(order), ni, ni, len(pats), 0x214, 0x200, 1 | 4 | 8, 0) + bytes([128, 48, s["speed"], s["tempo"], 128, 0]) + b"\0" * 10 + bytes([32, 30, 40, 32, 20, 40, 14, 50] + [160] * 56) + bytes([64] * 64) + bytes(order)
    return h + b"".join(struct.pack("<I", x) for k in "isp" for x in off[k]) + blob

def thx(s):                                                                       # the AHX songs come from make-ahx, as revision 0 or as HVL with eight voices
    song = (s["n"], 1, s["speed"], s["key"], s["prog"], s["bass"], s["arp"], s["drums"], s["fill"], s["A"], s["B"], s["lead"], s["grit"], s["bright"], s["phrases"]); d = bytearray(ahx.build(song))
    if s["kind"] == "thx": d[3] = 0; return bytes(d)
    pos, trk, insn = d[7], d[11], d[12]; o = 14; posd = [[(d[o + 8 * p + 2 * v], 0) for v in range(4)] for p in range(pos)]; o += 8 * pos; T = [[(0, 0, 0, 0)] * 64]
    for _ in range(trk): T.append([(d[o + 3 * r] >> 2, (d[o + 3 * r] & 3) << 4 | d[o + 3 * r + 1] >> 4, d[o + 3 * r + 1] & 15, d[o + 3 * r + 2]) for r in range(64)]); o += 192
    add = lambda t: T.append(t) or len(T) - 1; key = s["key"]; prog = [(int(x[:-1]), x[-1]) for x in s["prog"].split()]; third = {"m": 3, "M": 4, "s": 5}
    for p in range(pos):                                                          # four more singers: two that answer the tune, two that hold the harmony
        lead = T[posd[p][2][0]]; echo = [(0, 0, 0, 0)] * 6 + [((n[0], n[1], 12, 26) if n[0] else (0, 0, 0, 0)) for n in lead[:58]]; low = [((n[0] - 12, 10, 12, 34) if n[0] > 12 and p > 1 else (0, 0, 0, 0)) for n in lead]
        hold = lambda k: [((lambda q: (q if q < 49 else q - 12, 10, 12, 30))(key + prog[r // 16][0] + (third[prog[r // 16][1]] if k else 7) + 1 - 36 + 12) if r % 16 == (4 if k else 8) and p else (0, 0, 0, 0)) for r in range(64)]
        posd[p] += [(add(echo), 0), (add(low), 0), (add(hold(1)), 0), (add(hold(0)), 0)]
    body = b"".join(bytes([t, x]) for q in posd for t, x in q); body += b"".join(b"\x3f" if c == (0, 0, 0, 0) else bytes([c[0], c[1], c[2] << 4, c[3], 0]) for t in T[1:] for c in t)
    for _ in range(insn):
        n = d[o + 21]; body += bytes(d[o:o + 22]); o += 22
        for _ in range(n): a, b_, x, y = d[o:o + 4]; o += 4; un = lambda v: {6: 12, 7: 15}.get(v, v); body += bytes([un(a >> 2 & 7), un(a >> 5 & 7) << 3 | (a << 1 & 6 | b_ >> 7), b_ & 0x7F, x, y])
    return b"HVL\1" + (16 + len(body)).to_bytes(2, "big") + (0x8000 | pos).to_bytes(2, "big") + bytes([4 << 2, 0, 64, len(T) - 1, insn, 0, 0x50, 2]) + body + bytes(d[o:])

W = dict(st15=write_mod, mk=write_mod, flt8=write_mod, stm=write_stm, s3m=write_s3m, xm=write_xm, it=write_it, thx=thx, hvl=thx); W["8chn"] = write_mod
if __name__ == "__main__":
    for s in S:
        d = W[s["kind"]](s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes")
