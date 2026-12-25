#!/usr/bin/env python3
"""Metal allows no overloaded entry points, and every scene name in main.m must exist. Fails on either."""
import collections, glob, os, re, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
src = "".join(open(f).read() + "\n" for f in sorted(glob.glob(root + "/Shaders/*.metal")))
src = re.sub(r"//[^\n]*", "", src)
names = collections.Counter(re.findall(r"^\s*(?:fragment|vertex|kernel)\s+[\w<>]+\s+(\w+)\s*\(", src, re.M))
host = open(root + "/Sources/main.m").read()
bad = ["duplicate entry point " + n for n, c in names.items() if c > 1]
bad += ["missing entry point " + n for n in sorted(set(re.findall(r'@"((?:fs|vs)_\w+)"', host))) if n not in names]
print("\n".join(bad) or "%d shader entry points, all unique, all scenes present" % len(names))
sys.exit(bool(bad))
