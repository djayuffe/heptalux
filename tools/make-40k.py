#!/usr/bin/env python3
"""Cuts the shader for the 40k intro out of the show's own shaders, so there is one source. Writes intro40k/shader.metal."""
import os, re
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
def read(n): return open(os.path.join(ROOT, "Shaders", n)).read()
def part(src, start, stop): a = src.index(start); return src[a:src.index(stop, a)]
common, epic, chip, tr, morph = read("00_Common.metal"), read("P0_Epic.metal"), read("P2_Chip.metal"), read("P9_Tracks.metal"), read("PD_Morph.metal")
out = ["#include <metal_stdlib>\nusing namespace metal;\n",
       part(common, "struct U {", "// The last 3.2 s"), part(common, "struct VOut", "// The same sub-pixel shift"),
       part(common, "constant float PI", "static float2x2 rot2"), part(common, "static float gmod", "static float fbm3"),
       part(common, "static float2 centred", "// Cone pre-pass"),
       "".join(l + "\n" for l in chip.split("\n") if re.match(r"constant float3 (INK|PAPER|RED) ", l)),
       # the show grades in a post pass; here every fragment does it on its way out
       "static float4 epOut(float3 c) { c = max(c, float3(0.0)); float g = max(dot(c, float3(0.2627, 0.678, 0.0593)), 1e-4); return float4(c * pow(g / 0.2, 0.12), 1.0); }\n",
       next(l for l in epic.split("\n") if l.startswith("static float epFbm")) + "\n",
       part(tr, "struct Trk {", "static float tkLane"),
       next(l for l in tr.split("\n") if l.startswith("#define TRACK_ARGS")) + "\n",
       morph[:morph.index("fragment float4 fs_mf_bloom")],
       "fragment float4 fs_sky(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) { return epOut(mfSkyOf(in.uv, u, fr)); }\n",
       morph[morph.index("fragment float4 fs_mf_mesh"):],
       part(common, "// 5x7 column font", "// cell: x 0..6")]
src = "".join(out)
# the font and the glyphs stand before the intro's own code, which comes last
src = "".join(out[:-1]) + out[-1] + part(common, "// cell: x 0..6", "\n}") + "\n}\n" + open(os.path.join(ROOT, "intro40k", "extra.metal")).read()
src = re.sub(r"//[^\n]*", "", src)
src = "\n".join(l.strip() for l in src.split("\n") if l.strip()) + "\n"
src = re.sub(r"[ \t]+", " ", src)
open(os.path.join(ROOT, "intro40k", "shader.metal"), "w").write(src)
print("shader.metal", len(src), "bytes")
