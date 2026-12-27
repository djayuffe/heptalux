#!/usr/bin/env python3
"""Metal allows no overloaded entry points, and every scene name in main.m must exist. Fails on either."""
import collections, glob, os, re, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
src = "".join(open(f).read() + "\n" for f in sorted(glob.glob(root + "/Shaders/*.metal")))
src = re.sub(r"//[^\n]*", "", src)
names0 = collections.Counter(re.findall(r"^\s*(?:fragment|vertex|kernel)\s+[\w<>]+\s+(\w+)\s*\(", src, re.M))
host = open(root + "/Sources/main.m").read()
bad = ["duplicate entry point " + n for n, c in names0.items() if c > 1]
bad += ["missing entry point " + n for n in sorted(set(re.findall(r'@"((?:fs|vs)_\w+)"', host))) if n not in names0]
read = lambda f: open(root + "/Sources/" + f).read()
table = lambda name, text, item: dict((int(i), v) for i, v in re.findall(r"\[(\d+)\] = " + item, text[re.search(r"\b" + name + r"\[\w+\]\s*=\s*\{", text).end():].split("};")[0]))
show = [int(x) for x in re.search(r"hx_show\[HX_SHOW\] = \{([^}]*)\}", read("Synth.c"))[1].split(",")]
names, scenes = table("kNames", read("Names.h"), r'"([^"]+)"'), table("fs", host, r'@"(fs_\w+)"')
inks = re.search(r"INKS\[(\d+)\]\s*=\s*\{([^}]*)\}", src)
if len(re.findall(r"\d+", inks[2])) != int(inks[1]) or int(inks[1]) <= max(show): bad.append("INKS is too short")
if len(show) != int(re.search(r"#define HX_SHOW (\d+)", read("Synth.h"))[1]) or len(set(show)) != len(show): bad.append("hx_show and HX_SHOW differ")
for i in show: bad += ["effect %d has no %s" % (i, w) for w, t in (("name", names), ("shader", scenes)) if i not in t]
print("\n".join(bad) or "%d shader entry points, all unique, %d effects in the show, all present" % (len(names0), len(show)))
sys.exit(bool(bad))
