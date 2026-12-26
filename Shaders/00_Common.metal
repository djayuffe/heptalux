// HEPTALUX - shared code. All .metal files are concatenated in name order and
// compiled at run time, so only this one carries the header.
#include <metal_stdlib>
using namespace metal;

struct U {
    float2 res;                         // render target size, pixels
    float time, st;                     // demo time, time inside scene (s)
    float beat, kick, snare, hat;       // beats since the scene began + envelopes from the score
    float bass, arp, lead, note;        // note: lead pitch 0..1
    float chord, chordBeats, bar, bpm;  // chord index 0..3, beats since it changed
    float phase, scene, frame, trans;   // 0..1 in scene, index, sim frame, CRT collapse
    float2 mouse;                       // -1..1
    float textLen, edr;                 // edr: display headroom, 0 = gamma-coded SDR target
    float2 jitter;                      // sub-pixel offset of this sample, in uv
};
// The last 3.2 s of (kick, snare, lead, hat). Lets a beat travel: delay it by distance.
static float4 ago(constant float4* hist, float seconds) {
    float x = clamp(seconds * 40.0, 0.0, 126.0);
    int i = int(x);
    return mix(hist[i], hist[i + 1], x - float(i));
}

struct VOut { float4 pos [[position]]; float2 uv; };

vertex VOut vs_full(uint vid [[vertex_id]], constant U& u [[buffer(0)]]) {
    VOut o;
    float2 p = float2(float((vid << 1) & 2), float(vid & 2));
    o.pos = float4(p * 2.0 - 1.0, 0.0, 1.0);
    o.uv = float2(p.x, 1.0 - p.y) + u.jitter;
    return o;
}

// The same sub-pixel shift for point sprites, in clip space.
static float2 shake(float2 clip, constant U& u) { return clip + float2(-2.0, 2.0) * u.jitter; }

constant float PI = 3.14159265;
constant float TAU = 6.28318531;

static float2x2 rot2(float a) { float c = cos(a), s = sin(a); return float2x2(c, s, -s, c); }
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
static float fbm3(float3 p) {
    float a = 0.5, s = 0.0;
    for (int i = 0; i < 4; i++) { s += a * vnoise(p); p = p * 2.03 + 17.1; a *= 0.5; }
    return s;
}
static float3 cosPal(float t, float3 phase) { return 0.5 + 0.5 * cos(TAU * (t + phase)); }
static float3 neon(float t) { return cosPal(t, float3(0.0, 0.33, 0.67)); }

// Camera ray through a pixel. mouse adds a small orbit.
static float3 camRay(float2 uv, float3 ro, float3 ta, float roll, float zoom) {
    float3 look = ta - ro;
    float3 f = dot(look,look) > 1e-12 ? normalize(look) : float3(0,0,1);
    float3 side = cross(float3(sin(roll), cos(roll), 0.0), f);
    float3 r = normalize(dot(side,side) > 1e-10 ? side : cross(float3(0,0,1), f));
    float3 up = cross(f, r);
    return normalize(uv.x * r + uv.y * up + zoom * f);
}
static float2 centred(float2 uv, float2 res) {
    return float2((uv.x * 2.0 - 1.0) * res.x / res.y, 1.0 - uv.y * 2.0);
}

// Cone pre-pass support. A 640 x 360 compute pass marches one cone per texel and stores how far
// every ray inside it can safely skip (alpha) and the glow gathered on the way (rgb).
constant float CONE = 0.012;                                             // half width of a cone at distance 1, with margin
static float4 coneSkip(texture2d<float> pre, float2 uv) {
    constexpr sampler lin(filter::linear, address::clamp_to_edge);
    float2 sz = float2(float(pre.get_width()), float(pre.get_height()));
    float2 c = (floor(uv * sz - 0.5) + 1.0) / sz, h = 0.5 / sz;            // the four texel centres around uv
    float a = min(min(pre.sample(lin, c - h).w, pre.sample(lin, c + h).w), min(pre.sample(lin, c + float2(h.x, -h.y)).w, pre.sample(lin, c + float2(-h.x, h.y)).w));
    return float4(pre.sample(lin, uv).xyz, a);
}

// 16 Commodore colours (Pepto PAL), linearised.
constant float3 C64[16] = {
    float3(0.000, 0.000, 0.000), float3(1.000, 1.000, 1.000), float3(0.138, 0.038, 0.024), float3(0.162, 0.371, 0.445),
    float3(0.159, 0.047, 0.238), float3(0.098, 0.266, 0.056), float3(0.036, 0.023, 0.191), float3(0.479, 0.571, 0.156),
    float3(0.159, 0.078, 0.019), float3(0.056, 0.041, 0.000), float3(0.323, 0.133, 0.100), float3(0.058, 0.058, 0.058),
    float3(0.150, 0.150, 0.150), float3(0.323, 0.645, 0.231), float3(0.150, 0.112, 0.462), float3(0.300, 0.300, 0.300)
};

// 5x7 column font, ASCII 32..90, bit 0 = top row.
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
// cell: x 0..6 (5 = gap), y 0..7 from the top. Returns 0 or 1.
static float glyphBit(uint ch, float2 cell) {
    if (ch < 32u || ch > 90u || cell.x < 0.0 || cell.x >= 5.0 || cell.y < 0.0 || cell.y >= 7.0) return 0.0;
    uint col = uint(FONT[(ch - 32u) * 5u + uint(cell.x)]);
    return float((col >> uint(cell.y)) & 1u);
}
