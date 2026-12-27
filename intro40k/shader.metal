#include <metal_stdlib>
using namespace metal;
struct U {
float2 res;
float time, st;
float beat, kick, snare, hat;
float bass, arp, lead, note;
float chord, chordBeats, bar, bpm;
float phase, scene, frame, trans;
float2 mouse;
float textLen, edr;
float2 jitter;
};
struct VOut { float4 pos [[position]]; float2 uv; };
vertex VOut vs_full(uint vid [[vertex_id]], constant U& u [[buffer(0)]]) {
VOut o;
float2 p = float2(float((vid << 1) & 2), float(vid & 2));
o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
o.uv = float2(p.x, 1.0 - p.y) + u.jitter;
return o;
}
constant float PI = 3.14159265;
constant float TAU = 6.28318531;
static float gmod(float a, float b) { return a - b * floor(a / b); }
static float hash11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
static float hash21(float2 p) {
float3 q = fract(float3(p.x, p.y, p.x) * 0.1031);
q += dot(q, q.yzx + 33.33);
return fract((q.x + q.y) * q.z);
}
static float hash31(float3 p) {
p = fract(p * 0.1031);
p += dot(p, p.zyx + 31.32);
return fract((p.x + p.y) * p.z);
}
static float vnoise(float3 p) {
float3 i = floor(p), f = fract(p);
f = f * f * (3.0 - 2.0 * f);
float a = mix(mix(hash31(i), hash31(i + float3(1, 0, 0)), f.x),
mix(hash31(i + float3(0, 1, 0)), hash31(i + float3(1, 1, 0)), f.x), f.y);
float b = mix(mix(hash31(i + float3(0, 0, 1)), hash31(i + float3(1, 0, 1)), f.x),
mix(hash31(i + float3(0, 1, 1)), hash31(i + float3(1, 1, 1)), f.x), f.y);
return mix(a, b, f.z);
}
static float vnoise2(float2 p) {
float2 i = floor(p), f = fract(p);
f = f * f * (3.0 - 2.0 * f);
return mix(mix(hash21(i), hash21(i + float2(1, 0)), f.x), mix(hash21(i + float2(0, 1)), hash21(i + float2(1, 1)), f.x), f.y);
}
static float2 centred(float2 uv, float2 res) {
return float2((uv.x * 2.0 - 1.0) * res.x / res.y, 1.0 - uv.y * 2.0);
}
constant float3 INK = float3(0.0085, 0.0085, 0.0090);
constant float3 PAPER = float3(0.72, 0.695, 0.635);
constant float3 RED = float3(0.60, 0.026, 0.009);
static float4 epOut(float3 c) { c = max(c, float3(0.0)); float g = max(dot(c, float3(0.2627, 0.678, 0.0593)), 1e-4); return float4(c * pow(g / 0.2, 0.12), 1.0); }
static float epFbm(float2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vnoise2(p); p = float2(1.6 * p.x + 1.2 * p.y, -1.2 * p.x + 1.6 * p.y) + 7.3; a *= 0.5; } return s; }
struct Trk {
constant char* w; constant float4* i; constant float4* e;
int voices() const { return int(i[0].z); }
int events() const { return int(i[0].w); }
int at(float t) const { return 2 + clamp(int(t * i[0].x), 0, int(i[0].y) - 1) * (1 + 2 * int(i[0].z)); }
float4 head(float t) const { return i[at(t)]; }
float4 now(int v, float t) const { return i[at(t) + 1 + 2 * v]; }
float4 next(int v, float t) const { return i[at(t) + 2 + 2 * v]; }
float4 note(int k) const { return k < 0 || k >= int(i[0].w) ? float4(-99.0, 0.0, 0.0, 0.0) : e[k]; }
float wave(int v, float t, float ph) const { float x = fract(ph) * 64.0; int a = int(x) & 63, k = (clamp(int(t * i[0].x), 0, int(i[0].y) - 1) * int(i[0].z) + v) * 64; return mix(float(w[k + a]), float(w[k + ((a + 1) & 63)]), x - floor(x)) / 127.0; }
};
static Trk trkOf(constant char* w, constant float4* i, constant float4* e) { Trk t; t.w = w; t.i = i; t.e = e; return t; }
static int tkRole(float4 n) { return int(fract(n.w) * 256.0 + 0.5); }
#define TRACK_ARGS constant char* cw [[buffer(5)]], constant float4* ci [[buffer(6)]], constant float4* ce [[buffer(7)]]
struct MfF { float3 ro, r, up, f; float zoom, m, pulse, spin, travel, roll, dk, ds, dh, db, dl, kage, sage, beatNo; int sa, sb, V, var; float lift[12]; float arr[12]; };
struct MfX { float3 p, x, y, e; float round; };
struct MfV { float4 pos [[position]]; float3 w; float3 n; float3 col; float2 q; float hot; float kind; };
constant int MF_N = 4096;
static float3 mfRot(float3 p, float3 ax, float a) { float c = cos(a), s = sin(a); return p * c + cross(ax, p) * s + ax * dot(ax, p) * (1.0 - c); }
static float3 mfTurb(float3 p, float t) { return float3(sin(p.y * 0.17 + t) + sin(p.z * 0.11 - t * 1.3), sin(p.z * 0.15 + t * 0.9) + sin(p.x * 0.13 + t * 1.1), sin(p.x * 0.19 - t * 0.7) + sin(p.y * 0.09 + t)); }
static MfX mfMake(float3 p, float3 x, float3 y, float3 e, float round) { MfX o; o.p = p; o.y = normalize(y); float3 t = x - o.y * dot(x, o.y); o.x = dot(t, t) > 1e-8 ? normalize(t) : normalize(cross(o.y, float3(0.3, 0.5, 0.8))); o.e = e; o.round = round; return o; }
static float3 mfFib(int i, int n) { float y = 1.0 - 2.0 * (float(i) + 0.5) / float(n), r = sqrt(max(1.0 - y * y, 0.0)), a = 2.399963 * float(i); return float3(r * cos(a), y, r * sin(a)); }
static float3 mfKnot(float t, float p, float q) { float r = 2.0 + cos(q * t); return float3(r * cos(p * t), sin(q * t) * 1.25, r * sin(p * t)); }
static MfX mfShape(int var, int s, int i, float t, float pulse) {
float h = hash11(float(i) * 0.713 + 1.0); float3 up = float3(0.0, 1.0, 0.0), X = float3(1.0, 0.0, 0.0), Z = float3(0.0, 0.0, 1.0);
if (var == 0 || var == 4) {
if (s == 0) { int cx = i % 16, fl = (i / 16) % 64, dz = i / 1024; float3 p = float3((float(cx) - 7.5) * 2.5 + (cx >= 8 ? 2.0 : -2.0), (float(fl) - 31.5) * 1.15, (float(dz) - 1.5) * 2.6); if (var == 4) { float a = float(cx) / 16.0 * TAU + float(dz) * 0.1 + t * 0.2; p = float3(cos(a) * (19.0 + 2.6 * float(dz)), p.y, sin(a) * (19.0 + 2.6 * float(dz))); } return mfMake(p, X, up, float3(1.0, 0.45, 1.05), 0.12); }
if (s == 1) { float3 d = mfFib(i, MF_N); d = mfRot(d, up, t * 0.25); float bulge = 1.0 + 0.16 * sin(d.y * 9.0 + t * 4.0) * pulse + 0.10 * sin(d.x * 7.0 - t * 2.0); float R = var == 4 ? 30.0 : 24.0; return mfMake(d * R * bulge, cross(up, d), d, float3(0.62, 0.55 + 2.2 * pow(vnoise(d * 3.0 + t * 0.7), 3.0), 0.62), 0.25); }
if (s == 2) { float a = float(i % 128) / 128.0 * TAU + t * 0.18, b = float(i / 128) / 32.0 * TAU + a * 3.0; float R = var == 4 ? 31.0 : 26.0, rr = 8.0 + 1.6 * sin(a * 6.0 + t * 3.0) * pulse; float3 rad = float3(cos(a), 0.0, sin(a)), n = rad * cos(b) + up * sin(b); return mfMake(rad * R + n * rr, float3(-sin(a), 0.0, cos(a)), n, float3(0.62, 0.35 + 0.5 * h, 0.78), 0.18); }
float side = i % 2 == 0 ? 0.0 : PI; float f = float(i / 2) / float(MF_N / 2), a = f * TAU * 5.0 + side + t * 0.6; float across = float((i / 2) % 8) - 3.5; float R = 14.0 + across * 1.5; float3 rad = float3(cos(a), 0.0, sin(a)); return mfMake(rad * R + float3(0.0, (f - 0.5) * 74.0, 0.0), rad, up, float3(0.68, 0.26, 0.9), 0.15);
}
if (var == 1) {
int tr = i % 8; float u = fract(float(i / 8) / 512.0 + t * (0.020 + 0.003 * float(tr)) * (tr % 2 == 0 ? 1.0 : -1.0)), a = u * TAU, k = float(tr) - 3.5; float3 p, q, nrm; float d = 0.002 * TAU;
if (s == 0) { float w = 3.0, H = 30.0; float ex = 0.35; p = float3(sign(cos(a)) * pow(abs(cos(a)), ex) * w + k * 7.6, sign(sin(a)) * pow(abs(sin(a)), 0.8) * H, k * k * 0.5); q = float3(sign(cos(a + d)) * pow(abs(cos(a + d)), ex) * w + k * 7.6, sign(sin(a + d)) * pow(abs(sin(a + d)), 0.8) * H, k * k * 0.5); return mfMake(p, Z, q - p, float3(1.15, 0.20, 1.25), 0.2); }
if (s == 1) { float sc = 9.5 + float(tr) * 0.35; float3 off = mfRot(float3(2.6, 0.0, 0.0), normalize(float3(0.2, 1.0, 0.1)), float(tr) * 0.785); p = mfRot(mfKnot(a, 2.0, 3.0) * sc + off, up, float(tr) * 0.09 + t * 0.15); q = mfRot(mfKnot(a + d, 2.0, 3.0) * sc + off, up, float(tr) * 0.09 + t * 0.15); nrm = p - q; return mfMake(p, cross(nrm, up), nrm, float3(0.6, 0.28, 0.85), 0.3); }
if (s == 2) { float ph = float(tr) * 0.09; p = float3(sin(3.0 * a + ph) * 29.0, sin(4.0 * a + ph * 2.0 + 0.8) * 22.0, sin(5.0 * a - ph) * 22.0); q = float3(sin(3.0 * (a + d) + ph) * 29.0, sin(4.0 * (a + d) + ph * 2.0 + 0.8) * 22.0, sin(5.0 * (a + d) - ph) * 22.0); return mfMake(p, cross(q - p, p), q - p, float3(0.8, 0.5, 0.8), 0.45); }
float3 ax = normalize(float3(sin(float(tr) * 1.7), cos(float(tr) * 0.9), sin(float(tr) * 2.3 + 1.0))); float3 e1 = normalize(cross(ax, float3(0.1, 1.0, 0.3))), e2 = cross(ax, e1); float R = 8.0 + 3.6 * float(tr); float3 rad = e1 * cos(a) + e2 * sin(a); p = mfRot(rad * R, up, t * 0.3); return mfMake(p, mfRot(ax, up, t * 0.3), mfRot(rad, up, t * 0.3), float3(1.5, 0.35, 0.55), 0.1);
}
if (var == 2) {
int seg = i % 64, ring = i / 64; float z = gmod(float(ring) * 3.0 - t * 17.0, 192.0) - 12.0, a = (float(seg) + (ring % 2 == 0 ? 0.0 : 0.5)) / 64.0 * TAU, rad = 11.0;
if (s == 0) rad = 10.0 / max(abs(cos(a)), abs(sin(a)));
if (s == 2) rad = 8.5 + 7.0 * pow(abs(cos(a * 2.5)), 3.0);
if (s == 3) { float w = gmod(a + PI / 3.0, TAU / 3.0) - PI / 3.0; rad = 8.0 / cos(w); }
rad *= 1.0 + 0.14 * pulse * step(0.5, fract(float(ring) * 0.25)); a += z * (s == 1 ? 0.012 : s == 3 ? -0.030 : 0.020) + (s == 2 ? t * 0.4 : 0.0);
float3 n = float3(cos(a), sin(a), 0.0); float deep = 0.3 + 1.9 * pow(hash11(float(i) * 1.37), 4.0);
return mfMake(float3(n.x * (rad + deep * 0.5), n.y * (rad + deep * 0.5), z), Z, -n, float3(1.15, deep, rad * 0.047), 0.14);
}
int gx = i % 64, gz = i / 64; float2 g = float2(float(gx) - 31.5, float(gz) - 31.5); float d = length(g);
if (s == 0) { float w = sin(d * 0.34 - t * 3.0) * 3.0 + sin(g.x * 0.21 + t * 1.7) * sin(g.y * 0.17 - t) * 4.0; float hgt = max(0.6, 3.0 + w + 7.0 * exp(-d * 0.10) * pulse); return mfMake(float3(g.x * 1.25, -12.0 + hgt * 0.5, g.y * 1.25), X, up, float3(0.52, hgt, 0.52), 0.08); }
if (s == 1) { int a = i % 16, b = (i / 16) % 16, c = i / 256; float3 p = (float3(float(a), float(b), float(c)) - 7.5) * 3.2; p = mfRot(p, normalize(float3(0.3, 1.0, 0.2)), t * 0.3); return mfMake(p, mfRot(X, normalize(float3(0.3, 1.0, 0.2)), t * 0.3 + h * pulse), mfRot(up, normalize(float3(0.3, 1.0, 0.2)), t * 0.3), float3(0.72, 0.72, 0.72) * (0.6 + 0.8 * h), 0.3); }
if (s == 2) { float f = float(i) / float(MF_N), arm = float(i % 3) * TAU / 3.0, r = 4.0 + 40.0 * f, a = arm + r * 0.17 - t * (0.9 - f * 0.5) + (h - 0.5) * 0.5; float3 p = float3(cos(a) * r, (hash11(h * 31.0) - 0.5) * 9.0 * (1.0 - f) + sin(r * 0.3 - t * 4.0) * 2.5, sin(a) * r); return mfMake(p, float3(-sin(a), 0.0, cos(a)), up, float3(2.6 * (1.0 - 0.5 * f), 0.8 + 3.5 * pow(vnoise(float3(r * 0.2, a, t)), 3.0), 1.0 * (1.0 - 0.4 * f)), 0.3); }
float3 n = mfFib(i, MF_N); float w = sin(acos(clamp(n.y, -1.0, 1.0)) * 11.0 - t * 5.0); n = mfRot(n, up, t * 0.22); return mfMake(n * (23.0 + 3.6 * w * (0.4 + pulse)), cross(up, n), n, float3(0.6, 0.4 + 1.3 * max(w, 0.0), 0.6), 0.2);
}
static float mfSection(int s, float a) {
if (s == 0) return 10.0 / max(abs(cos(a)), abs(sin(a)));
if (s == 2) return 8.5 + 7.0 * pow(abs(cos(a * 2.5)), 3.0);
if (s == 3) { float w = gmod(a + PI / 3.0, TAU / 3.0) - PI / 3.0; return 8.0 / cos(w); }
return 11.0;
}
static MfX mfShaft(int var, int s, int i, float travel, float roll, float dk, float ds, float db, float beatNo, thread float& struck) {
int seg = i % 64, ring = i / 64; float h = hash11(float(i) * 0.713 + 1.0); float z = gmod(float(ring) * 3.0 - travel, 192.0) - 12.0;
float a = (float(seg) + (ring % 2 == 0 ? 0.0 : 0.5)) / 64.0 * TAU, rad = mfSection(s, a), width = rad * 0.047, deep = 0.5 + 1.4 * pow(h, 4.0), tilt = 0.0, out = 0.0; struck = 0.0;
float3 Z = float3(0.0, 0.0, 1.0);
if (var == 5) {
float pick = step(0.72, hash21(float2(float(seg / 4), float(ring / 2)) + beatNo * 7.31)); struck = pick * dk; deep = 0.7 + 5.5 * struck; a += roll * 0.196;
} else if (var == 6) {
float land = seg % 8 < 2 ? 1.0 : 0.0; deep = 0.35 + land * (2.6 + 2.2 * db); a += z * 0.055 + roll * 0.393; struck = land * (seg / 8 == int(gmod(beatNo, 8.0)) ? 1.0 : 0.0); width *= 1.05;
} else if (var == 7) {
if (ring % 4 == 0) { float reach = rad * 0.82 * (1.0 - 0.85 * dk); deep = max(reach * 0.5, 0.4); tilt = 0.75; width = 0.62; struck = seg % 8 == 0 ? dk : 0.0; z += float(seg % 4) * 0.24; a += roll * 0.393 + float(ring) * 0.11; }
else { deep = 0.4 + 0.5 * h; a -= roll * 0.196; }
} else if (var == 8) {
out = dk * dk * (1.0 + 7.0 * hash11(h * 17.0 + beatNo)); deep = 1.0 + 3.5 * h * h; width *= 0.55; a += z * 0.02 + roll * 0.1; struck = step(0.9, hash11(h * 5.0 + beatNo)) * dk;
} else {
if (ring % 2 == 0 && seg % 2 == 0) { rad = 5.2 + (seg % 8 == 0 ? -1.2 * db : 0.0); a = float(seg) / 64.0 * TAU - roll * 0.9 + z * 0.04; deep = 0.5 + (seg % 8 == 0 ? 1.6 * db : 0.0); width = 0.42; struck = seg % 8 == 0 ? db : 0.0; }
else { rad *= 1.3; a += roll * 0.45 - z * 0.015; deep = 0.6 + 2.2 * pow(h, 3.0); width = rad * 0.047; struck = ds * step(0.93, h); }
}
float3 n = float3(cos(a), sin(a), 0.0), tg = float3(-n.y, n.x, 0.0), ax = -n * cos(tilt) + tg * sin(tilt);
float3 p = var == 7 && tilt > 0.0 ? float3(n.x * rad, n.y * rad, z) + ax * deep : float3(n.x * (rad + deep * 0.5 + out), n.y * (rad + deep * 0.5 + out), z);
float3 x = Z, y = ax;
if (var == 8) { float3 spin = normalize(float3(h - 0.5, hash11(h * 3.0) - 0.5, 0.4)); x = mfRot(Z, spin, dk * dk * (h - 0.5) * 9.0); y = mfRot(ax, spin, dk * dk * (h - 0.5) * 9.0); }
return mfMake(p, x, y, float3(var == 7 && tilt > 0.0 ? 0.35 : 1.15, deep, width), var == 8 ? 0.06 : 0.12);
}
kernel void mf_prepare(constant U& u [[buffer(0)]], TRACK_ARGS, device MfF* out [[buffer(1)]], uint id [[thread_position_in_grid]]) {
Trk k = trkOf(cw, ci, ce); MfF F; F.var = int(u.scene + 0.5) - 133; F.V = clamp(k.voices(), 1, 12);
float now = u.st, phr = u.beat / 8.0; F.sa = int(floor(phr)) % 4; F.sb = (F.sa + 1) % 4; F.m = clamp((fract(phr) * 8.0 - 5.0) / 3.0, 0.0, 1.0); F.spin = now; bool deepV = F.var == 2 || F.var >= 5;
float age[5]; for (int j = 0; j < 5; j++) age[j] = 99.0;
int head = int(k.head(now).y), found = 0;
for (int n = head - 1; n >= 0 && n > head - 160 && found < 5; n--) {
float4 e = k.note(n); int role = tkRole(e), j = role == 1 ? 0 : role == 2 ? 1 : role == 3 || role == 4 ? 2 : role == 5 ? 3 : role == 7 ? 4 : -1;
if (j >= 0 && e.x <= now && age[j] > 90.0) { age[j] = now - e.x; found++; }
}
F.dk = exp(-age[0] * 8.0); F.ds = exp(-age[1] * 6.0); F.dh = exp(-age[2] * 22.0); F.db = exp(-age[3] * 9.0); F.dl = exp(-age[4] * 5.0); F.kage = age[0]; F.sage = age[1]; F.pulse = F.dk; F.beatNo = floor(u.beat);
float lurch = floor(u.beat) + (1.0 - exp(-6.0 * fract(u.beat))) / (1.0 - exp(-6.0)); F.travel = lurch * (F.var == 2 ? 6.0 : 7.5);
float two = max(u.beat - 1.0, 0.0) / 2.0; F.roll = floor(two) + (1.0 - exp(-14.0 * fract(two))) / (1.0 - exp(-14.0));
for (int i = 0; i < 12; i++) { int v = i % F.V; float4 a = k.now(v, now), nx = k.next(v, now); float A = clamp((nx.z - 40.0) / 44.0, 0.0, 1.0), B = nx.y > 0.5 ? clamp((nx.y - 40.0) / 44.0, 0.0, 1.0) : A; if (nx.z < 0.5) A = B; float go = min(0.45, 0.75 * (a.w + nx.x)), q = nx.x < go ? 1.0 - nx.x / max(go, 0.02) : 0.0; q = q * q * (3.0 - 2.0 * q); F.lift[i] = mix(A, B, q); F.arr[i] = nx.z > 0.5 ? exp(-a.w * 4.0) : 0.0; }
float span = F.var >= 5 ? 8.0 : 16.0, cut = gmod(floor(u.beat / span), 3.0), b = gmod(u.beat, span), an = now * 0.16 + cut * 2.1; float3 ro, ta = float3(0.0); float zoom = 1.5, roll = 0.0;
if (deepV) { ro = float3(sin(now * 0.7) * 3.0, cos(now * 0.53) * 3.0, -6.0); ta = float3(sin(now * 0.7 + 1.0) * 2.0, cos(now * 0.53 + 1.0) * 2.0, 40.0); zoom = cut == 1.0 ? 0.8 : 1.15; roll = now * 0.22 + 0.5 * sin(u.beat * PI / 8.0); if (cut == 2.0) { ro = float3(-5.0, -3.0, -6.0); ta = float3(2.0, 2.0, 30.0); zoom = 0.95; } }
else {
float dist = cut < 0.5 ? 74.0 - 1.0 * b : cut < 1.5 ? 52.0 + 0.6 * b : 66.0, hgt = cut < 0.5 ? 14.0 : cut < 1.5 ? -18.0 + 1.6 * b : 56.0 - b;
if (F.var == 3) { hgt = cut < 0.5 ? 30.0 : cut < 1.5 ? 15.0 + 0.6 * b : 66.0; dist = cut < 1.5 ? 56.0 - b : 30.0; ta = float3(0.0, -4.0, 0.0); }
ro = float3(sin(an) * dist, hgt, -cos(an) * dist); zoom = 1.55; roll = cut == 1.0 ? 0.18 * sin(now * 0.6) : 0.0;
}
ro += float3(14.0 * u.mouse.x, 10.0 * u.mouse.y, 0.0) * (deepV ? 0.2 : 1.0);
ro += float3(hash11(F.beatNo * 3.1) - 0.5, hash11(F.beatNo * 5.7) - 0.5, 0.0) * F.dk * (deepV ? 1.6 : 3.0);
zoom *= 1.0 - (deepV ? 0.16 : 0.07) * F.dk; roll += deepV ? 0.07 * F.ds * (gmod(F.beatNo, 4.0) < 2.0 ? 1.0 : -1.0) : 0.0;
F.ro = ro; F.f = normalize(ta - ro); F.r = normalize(cross(float3(sin(roll), cos(roll), 0.0), F.f)); F.up = cross(F.f, F.r); F.zoom = zoom; out[id] = F;
}
static float4 mfProject(thread const MfF& F, float3 p, constant U& u) { float3 d = p - F.ro; float x = dot(d, F.r), y = dot(d, F.up), z = dot(d, F.f); return float4(x * F.zoom * u.res.y / u.res.x, y * F.zoom, (z - 0.5) * 2000.0 / 1999.5, z); }
vertex MfV vs_mf_block(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
MfF F = fr[0]; int i = int(iid), var = F.var; float h = hash11(float(i) * 0.713 + 1.0);
float mi = clamp(F.m * 1.7 - 0.7 * hash11(h * 63.0), 0.0, 1.0); mi = mi * mi * (3.0 - 2.0 * mi);
bool deepV = var == 2 || var >= 5; float struck = 0.0, struckB = 0.0, tm = var == 2 ? F.travel / 17.0 : F.spin;
MfX A; if (var >= 5) A = mfShaft(var, F.sa, i, F.travel, F.roll, F.dk, F.ds, F.db, F.beatNo, struck); else A = mfShape(var, F.sa, i, tm, F.pulse);
MfX o = A;
if (mi > 0.0) {
MfX B; if (var >= 5) B = mfShaft(var, F.sb, i, F.travel, F.roll, F.dk, F.ds, F.db, F.beatNo, struckB); else B = mfShape(var, F.sb, i, tm, F.pulse);
float mid = sin(mi * PI); float3 p = mix(A.p, B.p, mi); p += mfTurb(p, F.spin * 2.0 + h * 2.0) * mid * (deepV ? 1.2 : 4.5);
o = mfMake(p, mfRot(mix(A.x, B.x, mi), normalize(float3(h - 0.5, 0.7, 0.2)), mid * (h - 0.5) * 6.0), mfRot(mix(A.y, B.y, mi) + float3(1e-3, 2e-3, 0.0), normalize(float3(h - 0.5, 0.7, 0.2)), mid * (h - 0.5) * 6.0), mix(A.e, B.e, mi) * (1.0 - 0.3 * mid), mix(mix(A.round, B.round, mi), 0.55, mid));
if (deepV) o.e *= 1.0 - 0.75 * mid * (1.0 - smoothstep(2.0, 30.0, p.z));
}
int col = deepV ? (i % 64) / 8 : var == 1 ? i % 8 : var == 3 ? (i % 64) * F.V / 64 : (i % 16) * F.V / 16; int v = col % F.V;
float floorAt = deepV ? fract((float(i / 64) * 3.0 - F.travel) / 96.0) : var == 1 ? fract(float(i / 8) / 64.0) : var == 3 ? float(i / 64) / 64.0 : float((i / 16) % 64) / 64.0;
float hot = smoothstep(0.038, 0.012, abs(floorAt - F.lift[v])) * (0.65 + 0.35 * F.arr[v]);
hot = max(hot, struck * 0.8);
if (deepV) hot = max(hot, exp(-pow((o.p.z - F.sage * 120.0) * 0.45, 2.0)) * F.ds);
else { float beatOn = hash11(float(i) * 4.7 + F.beatNo); o.e *= 1.0 + F.dk * 0.6 * step(0.7, beatOn); o.p += o.y * F.ds * 2.2 * step(0.8, fract(beatOn * 7.0)); }
if (deepV) hot *= smoothstep(3.0, 19.0, o.p.z);
o.e *= 1.0 + 0.35 * hot + 0.55 * hot * F.arr[v]; if (var < 5) o.p += o.y * hot * (var == 2 ? 2.6 : 1.4);
int q = int(vid) / 6, c = int(vid) % 6, face = q / 9, iu = q % 9 % 3, iv = q % 9 / 3; int du = c == 1 || c == 4 || c == 5 ? 1 : 0, dv = c == 2 || c == 3 || c == 5 ? 1 : 0;
float rr = clamp(o.round, 0.04, 0.96), in1 = 1.0 - rr; float su = float(iu + du), sv = float(iv + dv); float cu = su < 0.5 ? -1.0 : su < 1.5 ? -in1 : su < 2.5 ? in1 : 1.0, cv = sv < 0.5 ? -1.0 : sv < 1.5 ? -in1 : sv < 2.5 ? in1 : 1.0;
float s = face % 2 == 0 ? 1.0 : -1.0; int ax = face / 2; float3 cube = ax == 0 ? float3(s, cu, cv) : ax == 1 ? float3(cv, s, cu) : float3(cu, cv, s);
float3 inner = clamp(cube, float3(-in1), float3(in1)), nl = cube - inner; nl = normalize(nl); float3 pl = inner + nl * rr;
float3 z = cross(o.x, o.y), w = o.p + o.x * pl.x * o.e.x + o.y * pl.y * o.e.y + z * pl.z * o.e.z;
float3 nw = o.x * nl.x / max(o.e.x, 0.05) + o.y * nl.y / max(o.e.y, 0.05) + z * nl.z / max(o.e.z, 0.05);
float tone = hash11(float(i) * 2.17 + 3.0); float3 col3 = tone < 0.55 ? PAPER * 0.82 : tone < 0.80 ? float3(0.20, 0.195, 0.178) : INK * 4.0;
if (var == 5) col3 = struck > 0.05 ? PAPER : tone < 0.6 ? INK * 6.0 : float3(0.22, 0.21, 0.19);
if (var == 6) col3 = (i % 64) % 8 < 2 ? PAPER * 0.9 : INK * 5.0;
if (var == 7) col3 = i / 64 % 4 == 0 ? PAPER * 0.55 : float3(0.09, 0.088, 0.082);
if (var == 9) col3 = (i / 64) % 2 == 0 && i % 2 == 0 ? PAPER * 0.9 : tone < 0.5 ? INK * 7.0 : float3(0.18, 0.17, 0.155);
if (var == 1) col3 = v % 2 == 0 ? PAPER * 0.85 : float3(0.11, 0.107, 0.10); if (var == 4) col3 = tone < 0.7 ? INK * 5.0 : PAPER * 0.7;
col3 = mix(col3, RED * 1.5, deepV ? smoothstep(0.22, 0.42, hot) : clamp(hot * 1.4, 0.0, 1.0));
MfV out; out.w = w; out.n = nw; out.col = col3; out.q = float2(ax == 1 ? cube.x : cube.x + cube.z, ax == 1 ? cube.z : cube.y); out.hot = max(hot * F.arr[v], deepV ? smoothstep(0.22, 0.42, hot) * 0.18 : 0.0); out.kind = ax == 1 ? 1.0 : 0.0; out.pos = mfProject(F, w, u); return out;
}
static float3 mfSkin(int s, float a, float b, float t, float pulse) {
float A = a * TAU, B = b * TAU;
if (s == 0) { float y = (b - 0.5) * 50.0, cap = smoothstep(0.0, 0.04, b) * smoothstep(1.0, 0.96, b); float c = cos(A), sn = sin(A), R = 9.0 / pow(pow(abs(c), 8.0) + pow(abs(sn), 8.0), 0.125) * cap * (1.0 - 0.18 * step(0.82, fract(b * 16.0))); float tw = b * 0.9 * sin(t * 0.7); return float3(R * cos(A + tw), y, R * sin(A + tw)); }
if (s == 1) { float3 p = mfKnot(B, 2.0, 3.0) * 6.6, q = mfKnot(B + 0.01, 2.0, 3.0) * 6.6, d = normalize(q - p), e1 = normalize(cross(d, float3(0.0, 1.0, 0.0))), e2 = cross(d, e1); float r = 3.6 + 0.9 * sin(B * 14.0 - t * 6.0) * (0.3 + pulse); return p + (e1 * cos(A) + e2 * sin(A)) * r; }
float3 n = float3(cos(A) * sin(b * PI), cos(b * PI), sin(A) * sin(b * PI));
if (s == 2) { float d = vnoise(n * 2.1 + float3(0.0, -t * 0.9, t * 0.4)) + 0.45 * vnoise(n * 5.0 + t); return n * (11.0 + 11.0 * d + 2.5 * pulse); }
float r = 6.0 + 3.0 * pow(abs(sin(A * 3.0 + B * 2.0)), 0.5), R = 17.0; float3 rad = float3(cos(B), 0.0, sin(B)); return rad * (R + r * cos(A + B * 3.0)) + float3(0.0, r * sin(A + B * 3.0) * 1.4, 0.0);
}
vertex MfV vs_mf_skin(uint vid [[vertex_id]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
MfF F = fr[0]; int q = int(vid) / 6, c = int(vid) % 6, nu = 256, iu = q % nu, iv = q / nu; int du = c == 1 || c == 4 || c == 5 ? 1 : 0, dv = c == 2 || c == 3 || c == 5 ? 1 : 0; float a = float(iu + du) / 256.0, b = float(iv + dv) / 192.0;
float m = clamp(F.m * 1.6 - 0.6 * b, 0.0, 1.0); m = m * m * (3.0 - 2.0 * m);
float3 p = mfSkin(F.sa, a, b, F.spin, F.pulse), pa = mfSkin(F.sa, a + 0.003, b, F.spin, F.pulse), pb = mfSkin(F.sa, a, b + 0.003, F.spin, F.pulse);
if (m > 0.0) { p = mix(p, mfSkin(F.sb, a, b, F.spin, F.pulse), m); pa = mix(pa, mfSkin(F.sb, a + 0.003, b, F.spin, F.pulse), m); pb = mix(pb, mfSkin(F.sb, a, b + 0.003, F.spin, F.pulse), m); float k = sin(m * PI) * 2.0; p += mfTurb(p * 1.4, F.spin * 2.0) * k; pa += mfTurb(pa * 1.4, F.spin * 2.0) * k; pb += mfTurb(pb * 1.4, F.spin * 2.0) * k; }
float3 n = cross(pa - p, pb - p); n = dot(n, n) > 1e-14 ? normalize(n) : float3(0.0, 1.0, 0.0);
int v = int(a * float(F.V)) % F.V; float floorAt = b, hot = smoothstep(0.035, 0.012, abs(floorAt - F.lift[v])) * step(0.12, fract(a * float(F.V))) * step(fract(a * float(F.V)), 0.88) * (0.6 + 0.4 * F.arr[v]);
float ang = F.spin * 0.35; float3 w = mfRot(p + n * hot * 1.6, float3(0.0, 1.0, 0.0), ang); n = mfRot(n, float3(0.0, 1.0, 0.0), ang);
MfV out; out.w = w; out.n = n; out.col = mix(PAPER * 0.80, RED * 1.5, clamp(hot * 1.5, 0.0, 1.0)); out.q = float2(a * 64.0, b * 96.0); out.hot = hot * F.arr[v]; out.kind = 2.0; out.pos = mfProject(F, w, u); return out;
}
static float3 mfBack(int var, float2 uv, float beat, float kick, float3 rd) {
float2 p = uv; float grain = epFbm(p * 2.2 + float2(beat * 0.03, 0.0));
if (var == 0) return float3(0.50, 0.485, 0.445) * (0.55 + 0.55 * smoothstep(1.7, 0.0, length(p)) + 0.12 * grain);
if (var == 1) { float band = step(0.5, fract(p.y * 9.0 + beat * 0.25)); return float3(0.115, 0.112, 0.105) * (0.6 + 0.3 * band * smoothstep(0.2, 1.4, abs(p.x)) + 0.6 * grain); }
if (var == 2 || var >= 5) return float3(0.012, 0.012, 0.012) + float3(0.55, 0.53, 0.48) * exp(-length(p) * 7.0) * (0.6 + 0.8 * kick);
if (var == 3) return mix(float3(0.11, 0.108, 0.10), float3(0.40, 0.39, 0.36), smoothstep(-0.6, 0.9, rd.y + 0.15 * grain));
float sun = smoothstep(0.012, 0.0, length(p - float2(0.85, 0.30)) - 0.55 - 0.03 * kick); return mix(float3(0.020, 0.019, 0.018) * (1.0 + grain), RED * (0.75 + 0.25 * grain), sun);
}
static float3 mfSkyOf(float2 uv, constant U& u, constant MfF* fr) { MfF F = fr[0]; float2 p = centred(uv, u.res); float3 rd = normalize(p.x * F.r + p.y * F.up + F.zoom * F.f); float3 c = mfBack(F.var, p, u.beat, F.dk, rd); return F.var == 2 || F.var >= 5 ? c + RED * F.ds * exp(-length(p) * 3.5) * 1.4 + float3(0.10, 0.096, 0.088) * F.dk * exp(-length(p) * 2.0) : c; }
fragment float4 fs_sky(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) { return epOut(mfSkyOf(in.uv, u, fr)); }
fragment float4 fs_mf_mesh(MfV in [[stage_in]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
MfF F = fr[0]; int var = F.var; float3 n = normalize(in.n), d = F.ro - in.w; float dist = length(d); float3 view = d / max(dist, 1e-3); if (dot(n, view) < 0.0) n = -n;
float3 col = in.col, l = normalize(float3(-0.55, 0.66, -0.42));
if (in.kind > 1.5) {
float2 g = fract(in.q); float frame = step(g.x, 0.12) + step(g.y, 0.18), win = step(0.5, hash21(floor(in.q) + floor(u.beat) * 0.0));
col *= frame > 0.5 ? 1.0 : win > 0.5 ? 0.10 : 0.42; if (frame < 0.5 && in.hot > 0.05) col = RED * 2.4;
} else if (in.kind < 0.5) { float2 a = abs(in.q); if (a.x < 0.55 && a.y < 0.45) col *= var == 2 || var >= 5 ? 0.45 : 0.30; if (a.x < 0.05 && a.y < 0.45) col *= 2.4; }
float lit = max(dot(n, l), 0.0), back = max(dot(n, normalize(float3(0.7, -0.25, 0.5))), 0.0), rim = pow(1.0 - max(dot(n, view), 0.0), 3.0);
float3 c = col * (float3(1.95, 1.89, 1.76) * lit + float3(0.20, 0.20, 0.205) * (0.7 + 0.3 * n.y) + float3(0.20, 0.17, 0.14) * back);
c += float3(0.30, 0.29, 0.265) * rim + float3(0.5, 0.48, 0.44) * pow(max(dot(reflect(-view, n), l), 0.0), 30.0);
if (var == 2 || var >= 5) {
float head = max(dot(n, view), 0.0) * 1.9 * exp(-dist * 0.026); float ring = smoothstep(0.90, 1.0, fract((in.w.z + F.travel) / 48.0)); c = col * (min(head * (1.0 + 0.45 * F.dk), 1.15) + 0.05 + 1.6 * ring * (0.3 + F.dl)) + float3(0.30, 0.29, 0.265) * rim * exp(-dist * 0.02);
}
c += RED * in.hot * 1.6;
float2 p = float2(dot(in.w - F.ro, F.r), dot(in.w - F.ro, F.up)) * F.zoom / max(dot(in.w - F.ro, F.f), 1.0);
float fog = var == 2 || var >= 5 ? exp(-pow(dist * 0.0085, 2.0)) : exp(-pow(max(dist - 45.0, 0.0) * 0.0085, 1.6));
return epOut(mix(mfBack(var, p, u.beat, F.dk, -view), c, fog));
}
constant uchar FONT[295] = {
0,0,0,0,0, 0,0,0x5F,0,0, 0,7,0,7,0, 0x14,0x7F,0x14,0x7F,0x14, 0x24,0x2A,0x7F,0x2A,0x12,
0x23,0x13,8,0x64,0x62, 0x36,0x49,0x56,0x20,0x50, 0,8,7,3,0, 0,0x1C,0x22,0x41,0, 0,0x41,0x22,0x1C,0,
0x2A,0x1C,0x7F,0x1C,0x2A, 8,8,0x3E,8,8, 0,0x40,0x30,0x10,0, 8,8,8,8,8, 0,0,0x60,0x60,0,
0x20,0x10,8,4,2, 0x3E,0x51,0x49,0x45,0x3E, 0,0x42,0x7F,0x40,0, 0x72,0x49,0x49,0x49,0x46,
0x21,0x41,0x49,0x4D,0x33, 0x18,0x14,0x12,0x7F,0x10, 0x27,0x45,0x45,0x45,0x39, 0x3C,0x4A,0x49,0x49,0x31,
0x41,0x21,0x11,9,7, 0x36,0x49,0x49,0x49,0x36, 0x46,0x49,0x49,0x29,0x1E, 0,0,0x14,0,0, 0,0x40,0x34,0,0,
0,8,0x14,0x22,0x41, 0x14,0x14,0x14,0x14,0x14, 0,0x41,0x22,0x14,8, 2,1,0x59,9,6, 0x3E,0x41,0x5D,0x59,0x4E,
0x7C,0x12,0x11,0x12,0x7C, 0x7F,0x49,0x49,0x49,0x36, 0x3E,0x41,0x41,0x41,0x22, 0x7F,0x41,0x41,0x41,0x3E,
0x7F,0x49,0x49,0x49,0x41, 0x7F,9,9,9,1, 0x3E,0x41,0x41,0x51,0x73, 0x7F,8,8,8,0x7F, 0,0x41,0x7F,0x41,0,
0x20,0x40,0x41,0x3F,1, 0x7F,8,0x14,0x22,0x41, 0x7F,0x40,0x40,0x40,0x40, 0x7F,2,0x1C,2,0x7F,
0x7F,4,8,0x10,0x7F, 0x3E,0x41,0x41,0x41,0x3E, 0x7F,9,9,9,6, 0x3E,0x41,0x51,0x21,0x5E, 0x7F,9,0x19,0x29,0x46,
0x26,0x49,0x49,0x49,0x32, 3,1,0x7F,1,3, 0x3F,0x40,0x40,0x40,0x3F, 0x1F,0x20,0x40,0x20,0x1F,
0x3F,0x40,0x38,0x40,0x3F, 0x63,0x14,8,0x14,0x63, 3,4,0x78,4,3, 0x61,0x59,0x49,0x4D,0x43
};
static float glyphBit(uint ch, float2 cell) {
if (ch < 32u || ch > 90u || cell.x < 0.0 || cell.x >= 5.0 || cell.y < 0.0 || cell.y >= 7.0) return 0.0;
uint col = uint(FONT[(ch - 32u) * 5u + uint(cell.x)]);
return float((col >> uint(cell.y)) & 1u);
}
static MfF msCam(MfF F, float t) {
float3 ro, ta;
if (F.var == 10) { float c = gmod(floor(F.beatNo / 8.0), 3.0); ro = float3(sin(t * 0.37) * (c == 1.0 ? 3.0 : 9.0), c == 0.0 ? 34.0 : c == 1.0 ? 9.0 : 62.0, -8.0); ta = float3(sin(t * 0.37 + 1.2) * 6.0, c == 2.0 ? -10.0 : 6.0, 60.0); }
else { float a = t * 0.22 + floor(F.beatNo / 8.0) * 1.9, d = gmod(floor(F.beatNo / 8.0), 2.0) < 1.0 ? 96.0 - gmod(F.beatNo, 8.0) * 3.0 : 58.0; ro = float3(sin(a) * d, 26.0 * sin(t * 0.17), -cos(a) * d); ta = float3(0.0); }
ro += float3(hash11(F.beatNo * 3.1) - 0.5, hash11(F.beatNo * 5.7) - 0.5, 0.0) * F.dk * 1.6;
float roll = 0.12 * sin(t * 0.4) + 0.06 * F.ds;
F.ro = ro; F.f = normalize(ta - ro); F.r = normalize(cross(float3(sin(roll), cos(roll), 0.0), F.f)); F.up = cross(F.f, F.r); F.zoom = 1.35 * (1.0 - 0.13 * F.dk); return F;
}
static float msRadius(int s, float3 d, float t) {
float th = atan2(d.z, d.x), ph = acos(clamp(d.y, -1.0, 1.0));
float k = s == 0 ? sin(6.0 * th) * sin(5.0 * ph) : s == 1 ? sin(3.0 * th + ph * 6.0) : s == 2 ? abs(sin(ph * 9.0 - t * 2.0)) - 0.5 : sin(9.0 * th) * sin(2.0 * ph) + sin(12.0 * ph);
return 25.0 * (1.0 + 0.34 * k);
}
vertex MfV vs_mass(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
MfF F = msCam(fr[0], u.frame); int i = int(iid); float h = hash11(float(i) * 0.713 + 1.0), t = u.frame, hot = 0.0;
float3 p, ax = float3(1.0, 0.0, 0.0), ay = float3(0.0, 1.0, 0.0), e, col = h < 0.6 ? INK * 7.0 : h < 0.85 ? float3(0.22, 0.21, 0.19) : PAPER * 0.8;
if (F.var == 10) {
int gx = i % 128, gz = i / 128; float x = (float(gx) - 63.5) * 2.5, z = gmod(float(gz) * 2.5 - F.travel * 1.3, 320.0) - 12.0;
float road = step(5.0, abs(x)), hgt = (0.5 + 30.0 * pow(hash11(h * 91.0), 6.0) + 5.0 * h) * road + 0.15;
hgt *= 1.0 + road * (F.dk * 0.45 * step(0.6, fract(h * 13.0)) + F.db * 0.3 * max(sin(x * 0.11 + z * 0.07), 0.0));
float grow = clamp((300.0 - z) / 60.0, 0.0, 1.0); hgt *= grow;
float ring = exp(-pow((length(float2(x, z)) - F.sage * 190.0) * 0.22, 2.0)) * F.ds;
hot = max(ring, road < 0.5 && fract(z * 0.05 + t * 0.7) < 0.12 ? 0.9 : 0.0);
p = float3(x, -16.0 + hgt * 0.5, z); e = float3(1.0, hgt * 0.5, 1.0);
} else {
if (i < 12288) {
float y = 1.0 - 2.0 * (float(i) + 0.5) / 12288.0, r = sqrt(max(1.0 - y * y, 0.0)), a = 2.399963 * float(i); float3 d = float3(r * cos(a), y, r * sin(a));
float R = mix(msRadius(F.sa, d, t), msRadius(F.sb, d, t), smoothstep(0.0, 1.0, F.m));
float spike = step(0.94, hash11(h * 7.0 + F.beatNo)) * F.dk;
ay = d; ax = normalize(cross(float3(0.01, 1.0, 0.0), d)); e = float3(0.55, 0.9 + 9.0 * spike + 1.5 * pow(h, 6.0), 0.55);
p = d * (R + e.y * 0.5 + sin(F.m * PI) * 9.0 * (h - 0.3));
hot = max(spike, exp(-pow((d.y - 1.0 + F.sage * 5.0) * 9.0, 2.0)) * F.ds);
} else {
int k = (i - 12288) % 3; float a = float((i - 12288) / 3) / 1365.333 * TAU + t * (k == 1 ? -0.3 : 0.22), R = 43.0 + 7.0 * float(k);
float3 n = normalize(float3(sin(float(k) * 2.1 + t * 0.11), 1.0, cos(float(k) * 1.3))), e1 = normalize(cross(n, float3(0.0, 0.3, 1.0))), e2 = cross(n, e1), d = e1 * cos(a) + e2 * sin(a);
p = d * (R + (h - 0.5) * 3.5); ax = cross(n, d); ay = n; e = float3(0.2 + 0.5 * h, 0.2 + 1.6 * F.db * step(0.7, h), 0.4); hot = step(0.985, fract(a / TAU * 3.0 - t * 0.4));
}
}
int q = int(vid) / 6, c = int(vid) % 6, face = q; float cu = c == 1 || c == 4 || c == 5 ? 1.0 : -1.0, cv = c == 2 || c == 3 || c == 5 ? 1.0 : -1.0, s = face % 2 == 0 ? 1.0 : -1.0; int k = face / 2;
float3 cube = k == 0 ? float3(s, cu, cv) : k == 1 ? float3(cv, s, cu) : float3(cu, cv, s), az = cross(ax, ay);
float3 w = p + ax * cube.x * e.x + ay * cube.y * e.y + az * cube.z * e.z, nl = k == 0 ? float3(s, 0.0, 0.0) : k == 1 ? float3(0.0, s, 0.0) : float3(0.0, 0.0, s);
MfV o; o.w = w; o.n = ax * nl.x + ay * nl.y + az * nl.z; o.col = mix(col, RED * 1.5, smoothstep(0.25, 0.5, hot)); o.q = float2(cube.x + cube.z, k == 1 ? 0.0 : cube.y * e.y); o.hot = hot; o.kind = k == 1 ? 1.0 : 0.0; o.pos = mfProject(F, w, u); return o;
}
static float3 msBack(float2 p, constant U& u, float dk) {
float sun = smoothstep(0.015, 0.0, length(p - float2(0.0, 0.12)) - 0.55 - 0.04 * dk) * step(0.0, sin((p.y - u.frame * 0.05) * 90.0) + (p.y - 0.05) * 5.0);
return mix(float3(0.010, 0.010, 0.010) + float3(0.10, 0.09, 0.08) * exp(-abs(p.y + 0.1) * 4.0), RED * 0.9, sun);
}
fragment float4 fs_mass(MfV in [[stage_in]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
MfF F = msCam(fr[0], u.frame); float3 n = normalize(in.n), d = F.ro - in.w; float dist = length(d); float3 view = d / max(dist, 1e-3), l = normalize(float3(-0.5, 0.7, -0.45));
float3 col = in.col; if (F.var == 10 && in.kind < 0.5 && fract(in.q.y * 0.8) < 0.45 && hash21(floor(float2(in.q.x * 3.0, in.q.y * 0.8)) + floor(in.w.xz * 0.4)) > 0.7) col = PAPER * (1.3 + 1.2 * F.dh);
float3 c = col * (float3(1.7, 1.65, 1.55) * max(dot(n, l), 0.0) + 0.22) + PAPER * 0.35 * pow(1.0 - max(dot(n, view), 0.0), 3.0) + RED * in.hot * 1.2;
float2 p = float2(dot(-d, F.r), dot(-d, F.up)) * F.zoom / max(dot(-d, F.f), 1.0);
return epOut(mix(msBack(p, u, F.dk), c, exp(-pow(max(dist - 30.0, 0.0) * (F.var == 10 ? 0.0062 : 0.0045), 1.7))));
}
fragment float4 fs_skyx(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
MfF F = fr[0]; float2 p = centred(in.uv, u.res); float3 c = F.var >= 10 ? msBack(p, u, F.dk) : mfSkyOf(in.uv, u, fr);
float a = atan2(p.y, p.x) / TAU * 160.0, cell = floor(a), r = length(p), z = fract(hash11(cell + 7.0) - u.frame * (0.25 + 0.5 * hash11(cell)) - F.dk * 0.03);
float star = smoothstep(0.09 + 0.1 * F.dk, 0.0, abs(r * z - 0.11)) * step(abs(fract(a) - 0.5), 0.09) * step(0.45, hash11(cell + 3.0));
if (F.var == 2 || F.var == 4 || F.var >= 5) c += PAPER * star * min(r, 1.0) * 1.3;
return epOut(c);
}
static float msText(constant uchar* s, int len, float2 p, bool wrap) {
if (p.y < 0.0 || p.y >= 7.0) return 0.0;
int i = int(floor(p.x / 6.0)); if (wrap) i = ((i % len) + len) % len; else if (i < 0 || i >= len) return 0.0;
return glyphBit(uint(s[i]), float2(floor(gmod(p.x, 6.0)), floor(p.y)));
}
fragment float4 fs_fx(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant uchar* name [[buffer(1)]], constant uchar* scroll [[buffer(2)]]) {
float2 xy = in.uv * u.res; float W = u.res.x, H = u.res.y, t = u.frame, a = 0.0; float3 c = float3(0.0);
for (int i = 0; i < 10; i++) {
float fi = float(i), y = (i < 5 ? 0.045 : 0.955) + 0.03 * sin(u.beat * PI * 0.25 + fi * 0.7), d = abs(in.uv.y - y) / 0.008;
if (d < 1.0) { c = mix(i % 5 < 2 ? RED * 1.6 : PAPER, INK, d * d) * (1.0 + 0.5 * exp(-fract(u.beat) * 5.0)); a = 1.0; }
}
float px = max(floor(H / 120.0), 2.0); float x = xy.x / px + t * 42.0;
float y = (xy.y - H * 0.815) / px + 5.0 * sin(x * 0.045 + t * 3.0);
if (msText(scroll, int(u.chord), float2(x, y), true) > 0.5) { c = mix(PAPER * 1.3, RED * 1.5, step(3.5, y)); a = 1.0; }
else if (msText(scroll, int(u.chord), float2(x - 1.0, y - 1.0), true) > 0.5) { c = INK; a = 1.0; }
if (t < 9.0) {
float q = floor(W / 60.0); float2 l = float2((xy.x - W * 0.5) / q + 24.0, (xy.y - H * 0.38) / q); int i = int(floor(l.x / 6.0));
l.y -= -3.0 * sin(t * 4.0 + float(i) * 0.6) - 40.0 * pow(clamp(1.0 - t * 1.4 + float(i) * 0.07, 0.0, 1.0), 2.0) + 40.0 * pow(clamp(t - 8.0, 0.0, 1.0), 2.0);
const float2 sh = float2(0.45, 0.45);
if (msText(name, 8, l, false) > 0.5) { c = mix(PAPER * 1.5, RED * 1.6, step(0.5, fract(l.y * 0.5 - t * 2.0))); a = 1.0; }
else if (msText(name, 8, l - sh, false) > 0.5) { c = INK; a = 1.0; }
} else {
float2 l = (xy - float2(px * 8.0, H * 0.12)) / px;
if (u.st < 3.0 && msText(name, int(u.textLen), l, false) > 0.5) { c = PAPER; a = 1.0; }
}
float flash = exp(-u.st * 9.0) * step(1.0, t), fade = max(1.0 - smoothstep(0.0, 0.6, t), smoothstep(u.time - 0.12, u.time, u.st));
c = mix(c, PAPER * 1.4, flash * 0.6); a = max(a, flash * 0.6);
return float4(mix(c, float3(0.0), fade), max(a, fade));
}
