#!/usr/bin/env python3
"""The five XM songs of the Lifts family, scenes 134-138: ten channels, their own samples, their own arranger.
Channels: kick, snare, hats, bass, arpeggio, lead, echo, pad, counter-line, percussion. Needs only Python."""
import importlib.util, os
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
spec = importlib.util.spec_from_file_location("mm", os.path.join(ROOT, "tools", "make-modules.py")); mm = importlib.util.module_from_spec(spec); spec.loader.exec_module(mm)
KICK, SNARE, HAT, OPEN, BASS, MINOR, MAJOR, PAD, LEAD, LEAD2, DRUM = mm.KICK, mm.SNARE, mm.HAT, mm.OPEN, mm.BASS, mm.MINOR, mm.MAJOR, mm.PAD, mm.LEAD, mm.LEAD2, mm.DRUM

# order: i intro, A verse, B chorus, d drop (no kick, rising), b break, C chorus with everything, e end
def grid(s):
    prog = [(int(x[:-1]), x[-1]) for x in s["prog"].split()]; key = s["key"]; pats, order, names = [], [], {}; E = (0, 0, None, 0, 0)
    for sec in s["order"]:
        if sec in names: order.append(names[sec]); continue
        g = [[E] * 10 for _ in range(64)]; tune = (s["B"] if sec in "BC" else s["A"]).split(); last = None
        for r in range(64):
            bar, st = r // 16, r % 16; root, q = prog[bar]
            def put(c, *v): g[r][c] = v
            low = key + root + 1
            while low >= 49: low -= 12
            while low < 37: low += 12
            hi = low
            while hi < 61: hi += 12
            tones = (0, 3 if q == "m" else 4, 7, 12, 15 if q == "m" else 16)
            kick = s["kick"][st] == "x" and sec not in "db" and not (sec == "i" and bar < 2)
            if sec == "d" and bar >= 2 and st % (4 if bar == 2 else 2) == 0: put(1, DRUM, SNARE, 18 + r // 2, 0, 0)
            if sec == "d" and bar == 3 and st >= 12: put(1, DRUM, SNARE, 36 + st, 14, 0x92)
            if kick: put(0, DRUM, KICK, None, 0, 0)
            if s["snare"][st] == "x" and sec in "ABCe": put(1, DRUM, SNARE, None, 0, 0)
            if sec in "ABC" and bar == 3 and st >= 13: put(1, DRUM, SNARE, 30 + st, 14 if st == 15 else 0, 0x93 if st == 15 else 0)
            h = s["hats"][st]
            if h != "." and sec not in "d" and not (sec == "i" and bar < 1): put(2, DRUM, OPEN if h == "o" else HAT, 40 if st % 4 == 2 else 22 + 3 * (st % 3), 0, 0)
            b = s["bass"][st]
            if b != "." and sec not in "d" and not (sec == "i" and bar < 2): put(3, low + {"0": 0, "o": 12, "7": 7, "3": 3, "1": 1, "5": 5}[b], BASS, None, 0, 0)
            elif st and g[r - 1][3][1]: put(3, 0, 0, None, 10, 0x06)
            a = s["arp"][st]
            if a != "." and (sec in "BCdb" or (sec in "Ai" and st % 2 == 0)):
                note = hi + tones[int(a)] + (12 if sec in "Cd" and bar % 2 else 0); put(4, note, LEAD2 if sec == "b" else LEAD, min(14 + (r // 3 if sec == "d" else 8) + (8 if st % 4 == 0 else 0), 44), 10, 0x08)
            if tune and r % 2 == 0 and sec in "ABCbe":
                t = tune[r // 2 % len(tune)]
                if t != ".":
                    n = key + int(t) + 1
                    while n > 84: n -= 12
                    put(5, n, LEAD2 if sec in "BC" else LEAD, None, 3 if sec == "C" and st == 6 and last else 0, 0x28 if sec == "C" and st == 6 and last else 0); last = r
                    if r + 6 < 64: g[r + 3][6] = (n, LEAD, 20, 0, 0); g[r + 6][6] = (n, LEAD, 9, 0, 0)
                elif last is not None and r - last >= 4: put(5, 0, 0, None, 4, 0x47)
            if st == 0: put(7, hi - (12 if hi > 66 else 0), MINOR if q == "m" and sec in "Ai" else MAJOR if q == "M" and sec in "Ai" else PAD, 24 if sec != "d" else 34, 0, 0)
            elif st in (8, 10, 12, 14): put(7, 0, 0, None, 10, 0x02)
            if sec in "CBb" and st in s.get("counter", (6, 14)): put(8, hi + tones[(st // 4 + bar) % 4], LEAD2, 18, 10, 0x03)
            if s["perc"][st] == "x" and sec in "ABCd": put(9, DRUM + 7 + (st % 5) * 2, HAT, 16, 0, 0)
        if sec == "e": g[48] = [(DRUM, KICK, None, 0, 0)] + [(0, 0, 0, 10, 0x0F)] * 9
        names[sec] = len(pats); pats.append(g); order.append(names[sec])
    return order, pats
mm.grid = grid

S = [
 dict(n="SHAFT BLOOM", file="134-shaft-bloom.xm", tempo=128, speed=6, key=45, prog="0m -4M 3M -2M", ch=10, seed=41, tone=2, kinds=("saw", "saw", "saw", "org", "reed"), order="iABdCbdC",
      kick="x...x...x...x...", snare="....x.......x...", hats="..o...o...o...ox", bass="..0..0o...0..07o", arp="0213021302431243", perc="...x..x....x.x..",
      A="24 . . 26 . . 27 .  20 . . 24 . . 19 .  15 . . 19 . . 22 .  17 . . 22 . 26 . .", B="31 . 29 27 . 26 27 .  32 . 27 24 . . 20 .  31 . 27 22 . 19 22 .  29 . 26 22 . 17 . ."),
 dict(n="PATERNOSTER", file="135-paternoster.xm", tempo=112, speed=6, key=50, prog="0m 5M 0m -2M", ch=10, seed=42, tone=0, kinds=("tri", "sqr", "saw", "org", mm.PIANO), order="iAABAbBA",
      kick="x.......x.x.....", snare="....x.......x...", hats="h.hhh.hoh.hhh.ho", bass="0...3...5...7...", arp="0.2.1.3.2.4.3.1.", perc="x..x..x..x..x.x.",
      A="12 . 14 15 . . 19 .  17 . 21 . 17 . 14 .  12 . 15 19 . . 24 .  22 . 17 . 14 . 10 .", B="24 . . . 22 . 19 .  21 . . . 17 . 14 .  19 . . . 22 . 24 .  26 . . . 22 . 17 .", counter=(2, 10)),
 dict(n="DEEP SHAFT", file="136-deep-shaft.xm", tempo=150, speed=6, key=40, prog="0m 1M 0m -2m", ch=10, seed=43, tone=5, kinds=("sqr", "saw", "sqr", "sqr", "reed"), order="iABdCABC",
      kick="x.....x...x.....", snare="....x.......x..x", hats="hhhhohhhhhhhohhh", bass="00.0.00.0o.0.01.", arp="0303131302021424", perc="..x...x...x...xx",
      A="24 . . . 25 . . .  29 . . . 25 . . .  24 . 27 . 31 . . .  29 . 27 . 25 . 22 .", B="36 . 37 36 . 31 . .  37 . 36 32 . 29 . .  36 . 39 36 . 31 . .  34 . 37 34 . 29 . 25"),
 dict(n="COUNTERWEIGHT", file="137-counterweight.xm", tempo=100, speed=6, key=48, prog="0m -5m -4M -2M", ch=10, seed=44, tone=8, kinds=("saw", "tri", "saw", mm.BELL, mm.GLASS), order="iAABdCCe",
      kick="x.........x.....", snare="........x.......", hats="..h...h...h...oh", bass="0......0..o...7.", arp="0..2..1..3..2..4", perc="......x.......x.",
      A="12 . . . . . 15 .  7 . . . . . 10 .  8 . . . 15 . . .  14 . . . 10 . . .", B="24 . . 27 . . 31 .  19 . . 22 . . 26 .  20 . . 24 . . 27 .  22 . . 26 . . 29 .", counter=(4, 12)),
 dict(n="MELT", file="138-melt.xm", tempo=136, speed=6, key=42, prog="0m 3M -2M 5m", ch=10, seed=45, tone=3, kinds=("saw", "saw", "saw", "reed", "org"), order="iAbBdCBC",
      kick="x..x..x.x..x..x.", snare="....x.......x...", hats="h.ohh.ohh.ohh.oh", bass="0..0..o.0..0..7.", arp="0120123012341232", perc="x....x....x..x..",
      A="24 . 19 . . 22 . .  27 . 22 . . 19 . .  22 . 17 . . 26 . .  29 . 24 . 20 . 17 .", B="31 29 . 27 . 24 . 27  34 . 31 . 27 . . .  29 27 . 26 . 22 . 26  32 . 29 . 24 . 20 .", counter=(3, 11)),
]
if __name__ == "__main__":
    for s in S:
        d = mm.write_xm(s); open(os.path.join(ROOT, "Modules", s["file"]), "wb").write(d); print(s["file"], len(d), "bytes")
