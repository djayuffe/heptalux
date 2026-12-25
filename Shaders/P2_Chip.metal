// Eight pictures of an AHX module (72-79). Nothing here imitates the music: the shaders read what each of the four voices
// was playing at any tick of the song - its waveform, pitch, volume, instrument - and the pattern data itself.
struct Chip {
    constant char* w; constant float4* i; constant uchar4* n;                      // i[0] = tick rate, ticks, rows, row rate
    int tick(float t) const { return clamp(int(t * i[0].x), 0, int(i[0].y) - 1); }
    float4 info(int v, float t) const { return i[1 + tick(t) * 4 + v]; }                // Hz, volume, instrument, seconds since its note
    float wave(int v, float t, float ph) const {                                     // one period, -1..1
        float x = fract(ph) * 64.0; int a = int(x) & 63, k = (tick(t) * 4 + v) * 64;
        return mix(float(w[k + a]), float(w[k + ((a + 1) & 63)]), x - floor(x)) / 128.0;
    }
    uchar4 note(int row, int v) const { return row < 0 || row >= int(i[0].z) ? uchar4(0) : n[row * 4 + v]; }
};
static Chip chipOf(constant char* w, constant float4* i, constant uchar4* n) { Chip c; c.w = w; c.i = i; c.n = n; return c; }
#define CHIP_ARGS constant char* cw [[buffer(5)]], constant float4* ci [[buffer(6)]], constant uchar4* cn [[buffer(7)]]
static float3 chHue(int v) { return v == 0 ? float3(1.0, 0.16, 0.05) : v == 1 ? float3(0.05, 0.42, 1.0) : v == 2 ? float3(1.0, 0.62, 0.05) : float3(0.55, 0.60, 0.70); }

// 72. LATHE - four columns turned on the sound. The cross-section at any height is the waveform that voice had at that
// moment; the top is now, and the song hangs below it as the thread of a screw.
struct LatheScene {
    Chip c;
    float now, turn;
    float map(float3 p) const {
        float k = clamp(floor(p.x / 3.0) + 0.5, -1.5, 1.5), x = p.x - 3.0 * k;
        int v = int(k + 1.6);
        float r = length(float2(x, p.z)), d;
        if (r > 1.35) d = r - 1.18;
        else {
            float t = now - (2.6 - p.y) * 0.30;
            if (t < 0.0) d = max(r - 0.30, 0.02);
            else {
                float a = atan2(p.z, x) / TAU + turn + 0.05 * p.y, vol = c.info(v, t).y;
                d = (r - 0.46 - 0.66 * sqrt(vol) * (0.12 + 0.88 * (0.5 + 0.5 * c.wave(v, t, a)))) * 0.42;
            }
            d = max(d, p.y - 2.6);
        }
        return min(d, p.y + 3.4);
    }
};
fragment float4 fs_lathe(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    LatheScene s;
    s.c = chipOf(cw, ci, cn); s.now = u.st; s.turn = 0.02 * u.beat;
    float sw = u.beat * TAU / 32.0, ang = 0.50 * sin(sw) + 2.0 * u.mouse.x, el = 0.12 + 0.16 * sin(sw * 0.7 + 1.0) + u.mouse.y, dist = 10.6 - 1.4 * sin(sw * 0.5);
    float3 ta = float3(0.0, 0.15, 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.05 * sin(sw), 2.0);
    float3 back = mix(float3(0.055, 0.045, 0.075), float3(0.008, 0.010, 0.022), smoothstep(-0.2, 0.7, uv.y + 0.3 * abs(uv.x))), col = back;
    float t = hzMarch(s, ro, rd, max(dist - 6.6, 0.1), 34.0, 84, 1.0);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.012), l = normalize(float3(-0.55, 0.75, -0.6));
        float k = clamp(floor(x.x / 3.0) + 0.5, -1.5, 1.5);
        int v = int(k + 1.6);
        bool fl = x.y < -3.37;
        float at = s.now - (2.6 - x.y) * 0.30, ao = hzOcc(s, x, n, 0.16), sh = hzShadow(s, x + n * 0.03, l, 0.06, 4.0, 14, 9.0);
        float4 f = s.c.info(v, at);
        float3 base = fl ? float3(0.10, 0.10, 0.13) : chHue(v) * 0.85;
        if (v == 3 && !fl) base = f.z < 1.5 ? float3(0.75, 0.78, 0.82) : f.z < 2.5 ? float3(0.80, 0.12, 0.30) : float3(0.10, 0.45, 0.42);
        col = hzLit(base, 1.0, fl ? 0.0 : 0.55, n, rd, l, sh, ao, float3(1.9, 1.75, 1.55), float3(0.24, 0.28, 0.40)) * 0.70;
        if (!fl) {
            col += chHue(v) * exp(-max(2.6 - x.y, 0.0) * 5.0) * (0.4 + 2.2 * f.y);                 // still hot from the tool
            col *= mix(1.0, 0.25, smoothstep(-0.5, -3.3, x.y));
            col += chHue(v) * smoothstep(0.03, 0.0, f.w) * 0.5 * step(0.5, f.z);                    // a ring where a note was struck
        } else {
            for (int i = 0; i < 4; i++) { float2 q = x.xz - float2(3.0 * float(i) - 4.5, 0.0); col += chHue(i) * 0.40 * s.c.info(i, s.now - 0.02 * length(q)).y / (1.0 + dot(q, q)); }
            col = mix(back, col, exp(-dot(x.xz, x.xz) * 0.030));
        }
    }
    for (int i = 0; i < 4; i++) {                                                               // the cutting light
        float3 q = float3(3.0 * float(i) - 4.5, 2.62, 0.0); float b = dot(q - ro, rd); float d2 = dot(q - ro, q - ro) - b * b;
        col += chHue(i) * s.c.info(i, s.now).y * 0.030 / (0.05 + d2);
    }
    return epOut(col);
}

// 73. GLENZ - glass vectors as they were meant: four convex solids inside each other, every ray cut exactly by all of
// their planes, front and back. It bounces on the beat, and its shadow is the light that came through.
static float2 gzPlanes(float3 o, float3 d, float a, float b, float e, thread int& f0, thread int& f1) {  // 26-hedron with moving cuts
    float t0 = -1e4, t1 = 1e4;
    f0 = 0; f1 = 0;
    for (int i = 0; i < 13; i++) {
        float3 n = i < 3 ? float3(i == 0, i == 1, i == 2) : i < 7 ? 0.57735 * float3(1.0, i == 4 || i == 6 ? -1.0 : 1.0, i > 4 ? -1.0 : 1.0) :
                   0.70711 * (i < 9 ? float3(1.0, i == 7 ? 1.0 : -1.0, 0.0) : i < 11 ? float3(1.0, 0.0, i == 9 ? 1.0 : -1.0) : float3(0.0, 1.0, i == 11 ? 1.0 : -1.0));
        float h = i < 3 ? a : i < 7 ? b : e, nd = dot(n, d), no = dot(n, o);
        nd = abs(nd) < 1e-5 ? 1e-5 : nd;
        float p = (-h * sign(nd) - no) / nd, q = (h * sign(nd) - no) / nd;
        if (p > t0) { t0 = p; f0 = i * 2 + (nd > 0.0 ? 1 : 0); }
        if (q < t1) { t1 = q; f1 = i * 2 + (nd > 0.0 ? 0 : 1); }
    }
    return float2(t0, t1);
}
static float3 gzFace(int f) { int i = f / 2; return i < 3 ? float3(i == 0, i == 1, i == 2) : i < 7 ? 0.57735 * float3(1.0, i == 4 || i == 6 ? -1.0 : 1.0, i > 4 ? -1.0 : 1.0) : 0.70711 * (i < 9 ? float3(1.0, i == 7 ? 1.0 : -1.0, 0.0) : i < 11 ? float3(1.0, 0.0, i == 9 ? 1.0 : -1.0) : float3(0.0, 1.0, i == 11 ? 1.0 : -1.0)); }
struct GlenzScene {
    float3x3 m[4]; float4 h[4];                                                         // rotation; three cuts and size
    float3 c; float2 squash;
    float3 light(float3 ro, float3 rd, bool shadow) const {
        float3 s = float3(squash.y, squash.x, squash.y), o = (ro - c) / s, d = rd / s, sum = shadow ? float3(1.0) : float3(0.0);
        for (int k = 0; k < 4; k++) {
            int f0, f1;
            float3 O = m[k] * o, D = m[k] * d;
            float2 t = gzPlanes(O, D, h[k].x, h[k].y, h[k].z, f0, f1);
            if (t.x >= t.y || t.y < 0.0) continue;
            float3 a = k == 0 ? float3(1.0, 0.10, 0.04) : k == 1 ? float3(0.05, 0.30, 1.0) : k == 2 ? float3(1.0, 0.62, 0.05) : float3(0.95, 0.10, 0.60);
            for (int j = 0; j < 2; j++) {
                int f = j == 0 ? f0 : f1;
                float3 n = gzFace(f), hue = f / 2 < 3 || (f / 2 > 6 && k > 1) ? float3(0.30, 0.32, 0.40) : a;
                if (shadow) { sum *= mix(float3(0.80), hue, 0.42) * 0.93; continue; }
                float g = abs(dot(normalize(D), n)), fr = pow(1.0 - g, 4.0);
                float dim = k == 0 ? 1.0 : k == 1 ? 0.62 : k == 2 ? 0.46 : 0.60;                        // or the middle burns out
                sum += dim * hue * (0.055 + 0.20 * g * g + 0.55 * fr) * (j == 0 ? 1.0 : 0.62);
                float3 r = reflect(normalize(D), n * ((f & 1) == 1 ? -1.0 : 1.0));
                sum += dim * hzStudio(r) * (0.008 + 0.14 * fr) * (j == 0 ? 1.0 : 0.25);
            }
        }
        return sum;
    }
};
fragment float4 fs_glenz(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    GlenzScene s;
    float x = fract(u.beat), hop = 4.0 * x * (1.0 - x), hit = exp(-x * 9.0) + exp(-(1.0 - x) * 20.0);
    s.c = float3(0.0, 1.30 + 0.95 * hop, 0.0); s.squash = float2(1.0 - 0.26 * hit + 0.05 * hop, 1.0 + 0.16 * hit - 0.02 * hop); s.c.y -= 0.24 * hit;
    for (int k = 0; k < 4; k++) {
        float f = float(k), sz = 1.30 - 0.29 * f, v = c.info(k, u.st).y, e = c.info(k, u.st - 0.05).y;
        v = 0.5 * (v + e);
        s.m[k] = asRot(normalize(float3(1.0, 0.7 - 0.5 * f, 0.4 * f - 0.3)), u.beat * (0.36 + 0.13 * f) * (k == 1 || k == 3 ? -1.0 : 1.0)) * asRot(float3(0.0, 1.0, 0.0), 0.31 * u.beat);
        s.h[k] = float4(sz * (0.86 + 0.14 * v), sz * (1.02 - 0.16 * v), sz * (0.98 - 0.05 * v), sz);
    }
    float ang = 0.05 * u.beat + 2.5 * u.mouse.x, el = 0.22 + 0.10 * sin(u.beat * 0.12) + u.mouse.y;
    float3 ta = float3(0.0, 1.50, 0.0), ro = ta + 5.7 * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.0, 1.85);
    float y = uv.y * 0.5 + 0.5, bar = floor(y * 46.0);                                      // copper sky, one colour per eight lines
    float3 col = mix(float3(0.10, 0.012, 0.13), float3(0.010, 0.020, 0.10), bar / 46.0) + chHue(2) * 0.10 * pow(max(cos((bar / 46.0 - 0.36 - 0.05 * sin(u.beat * 0.4)) * 9.0), 0.0), 24.0);
    float tf = rd.y < 0.0 ? -ro.y / rd.y : -1.0;
    if (tf > 0.0) {
        float3 p = ro + rd * tf, l = normalize(float3(-0.35, 1.0, -0.30));
        float2 q = floor(p.xz * 1.25), w = abs(fract(p.xz * 1.25) - 0.5);
        float3 b = gmod(q.x + q.y, 2.0) < 0.5 ? float3(0.34, 0.33, 0.42) : float3(0.035, 0.025, 0.080);
        float3 through = s.light(p, l, true);
        float age = x * 60.0 / u.bpm, r = length(p.xz);
        b *= through * (1.0 + 1.2 * exp(-pow((r - 0.7 - 5.0 * age) * 3.0, 2.0)) * exp(-age * 5.0));
        float3 g = s.light(p, float3(rd.x, -rd.y, rd.z), false);
        b += g * 0.38;
        col = mix(col, b * 0.85, exp(-r * r * 0.030));
    }
    float3 g = s.light(ro, rd, false);
    col = col * (dot(g, float3(1.0)) > 0.0 ? 0.40 : 1.0) + g;
    return epOut(col * 0.80);
}

// 74. KEFRENS SILK - the classic bars, drawn as the hardware drew them: one scan line at a time, each line laid over the
// last. Only the hand that moves them is new: the waveforms of all four voices, one line for every moment of the song.
fragment float4 fs_kefrens(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res) - 0.2 * u.mouse;
    Chip c = chipOf(cw, ci, cn);
    float asp = u.res.x / u.res.y, water = -0.66;
    bool wet = uv.y < water;
    float2 p = uv;
    if (wet) { p.y = 2.0 * water - uv.y; float d = water - uv.y; p.x += 0.045 * (vnoise2(float2(uv.x * 5.0, 1.4 / (d + 0.05) + u.time * 2.0)) - 0.5) * (0.3 + 3.0 * d); p.y += 0.05 * (vnoise2(float2(uv.x * 3.0, 2.5 / (d + 0.05) - u.time * 3.0)) - 0.5); }
    float sky = p.y * 0.5 + 0.5;
    float3 col = mix(float3(0.10, 0.020, 0.085), float3(0.004, 0.006, 0.026), smoothstep(0.1, 0.95, sky));
    col += float3(0.45, 0.10, 0.03) * exp(-abs(p.y - water) * 7.0) * (0.6 + 0.7 * u.kick);
    const float step1 = 1.0 / 58.0;
    float line = floor((1.06 - p.y) / step1);                                               // the scan line this pixel is on
    for (int k = 0; k < 92; k++) {                                                          // walk back up: the first bar found is the one on top
        float l = line - float(k);
        if (l < 0.0) break;
        int v = int(gmod(l, 4.0));
        float s = l * step1, late = s * 0.55, t = u.st - late;
        if (t < 0.0) continue;
        float4 f = c.info(v, t);
        float fv = float(v), swing = 0.50 * asp * sin(u.beat * 0.55 + s * (1.5 + 0.35 * fv) + 1.57 * fv) * (0.55 + 0.45 * sin(s * 0.9 + u.beat * 0.21));
        float x = swing + 0.50 * sqrt(f.y) * c.wave(v, t, s * 0.62 + 0.10 * u.beat + 0.25 * fv), w = 0.052 + 0.050 * f.y;
        float d = (p.x - x) / w;
        if (abs(d) < 1.0) {
            float z = sqrt(1.0 - d * d), hi = pow(max(z * 0.80 - d * 0.60, 0.0), 26.0), lo = 0.10 + 0.90 * max(z * 0.8 - d * 0.55, 0.0);
            float3 h = chHue(v); if (v == 3) h = float3(0.70, 0.10, 0.85);
            col = h * lo * (0.42 + 1.5 * f.y) + float3(1.0) * hi * 0.9 + h * 0.7 * pow(1.0 - z, 3.0);
            col *= 1.0 - 0.42 * float(k) / 92.0;
            col += h * 1.6 * smoothstep(0.05, 0.0, f.w) * step(0.5, f.z);
            break;
        }
    }
    if (wet) col = col * mix(float3(0.55, 0.60, 0.75), float3(0.25, 0.28, 0.40), smoothstep(water, -1.0, uv.y)) + float3(0.004, 0.006, 0.016);
    return epOut(col * 0.95);
}

// 75. SNAKE CHARMER - unlimited bobs, except that each is a real mirror ball in space and there are four voices of them.
// A bob's size is how loud its voice was when it passed; its height is the note.
fragment float4 fs_snakes(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float ang = 0.07 * u.beat + 2.5 * u.mouse.x, el = 0.34 + 0.16 * sin(u.beat * 0.09) + u.mouse.y;
    float3 ta = float3(0.0, 0.55, 0.0), ro = ta + 6.9 * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.0, 1.75), l = normalize(float3(-0.5, 0.8, -0.45));
    float best = rd.y < 0.0 ? (-1.9 - ro.y) / rd.y : 1e4, floorT = best;
    float3 F = best < 1e3 ? ro + rd * best : float3(0.0), nc = float3(0.0), glow = float3(0.0);
    float shade = 1.0, nr = 1.0; int who = -1;
    float3 under = float3(0.0);
    for (int v = 0; v < 4; v++) {
        float fv = float(v), a = fv * TAU / 4.0;
        for (int k = 0; k < 24; k++) {
            float late = 0.036 * float(k), t = u.st - late;
            if (t < 0.0) break;
            float4 f = c.info(v, t);
            float b = (u.beat - late * u.bpm / 60.0) * 0.42;
            float lift = f.x > 1.0 ? clamp(log2(f.x / (v == 0 ? 90.0 : v == 3 ? 200.0 : 350.0)), -1.0, 1.0) : 0.0;
            float R = 1.9 + 0.7 * sin(b * 1.7 + a), th = b * (1.0 + 0.12 * fv) + a;
            float3 q = float3(R * cos(th), 0.45 + 0.75 * lift * (1.0 - 0.02 * float(k)) + 0.70 * sin(b * 2.3 + a * 2.0), R * sin(th));
            float r = (0.10 + 0.42 * sqrt(f.y)) * (1.0 - 0.022 * float(k));
            float3 o = ro - q; float bb = dot(o, rd), dd = bb * bb - dot(o, o) + r * r;
            if (dd > 0.0) { float h = -bb - sqrt(dd); if (h > 0.0 && h < best) { best = h; nc = q; nr = r; who = v * 32 + k; } }
            if (k == 0) glow += chHue(v) * f.y * 0.016 / (0.03 + max(dot(o, o) - bb * bb, 0.0));
            float3 w = F - q; float2 s2 = w.xz - l.xz / l.y * (w.y); float d2 = dot(s2, s2);
            shade *= 1.0 - 0.75 * smoothstep(r * 1.25, r * 0.7, sqrt(d2));
            under += chHue(v) * r * r * f.y / (0.35 + dot(w.xz, w.xz) + w.y * w.y);
        }
    }
    float3 back = mix(float3(0.060, 0.018, 0.045), float3(0.006, 0.010, 0.032), smoothstep(-0.15, 0.55, rd.y)), col = back;
    if (who >= 0) {
        float3 x = ro + rd * best, n = (x - nc) / nr, r = reflect(rd, n), h = chHue(who / 32);
        float fr = 0.05 + 0.95 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0), k = float(who & 31) / 24.0;
        float3 env = hzStudio(r);
        if (r.y < 0.0) { float3 g = x - r * (x.y + 1.9) / r.y; float2 q = floor(g.xz); env = (gmod(q.x + q.y, 2.0) < 0.5 ? float3(0.42, 0.36, 0.44) : float3(0.03, 0.03, 0.07)) * exp(-dot(g.xz, g.xz) * 0.02) + back * 0.3; }
        col = env * mix(h * 0.95, float3(1.0), fr) * 0.75 + h * (0.10 + 0.55 * max(dot(n, l), 0.0)) * 0.35 + float3(1.4) * pow(max(dot(n, normalize(l - rd)), 0.0), 160.0);
        col += h * 0.9 * exp(-k * 9.0) * c.info(who / 32, u.st).y;
    } else if (floorT < 1e3) {
        float2 q = floor(F.xz), w = abs(fract(F.xz) - 0.5);
        col = (gmod(q.x + q.y, 2.0) < 0.5 ? float3(0.42, 0.36, 0.44) : float3(0.030, 0.030, 0.070)) * shade * (1.0 - 0.25 * smoothstep(0.47, 0.5, max(w.x, w.y))) + under * 0.8;
        col = mix(back, col, exp(-dot(F.xz, F.xz) * 0.016));
    }
    return epOut((col + glow) * 0.92);
}

// 76. SIX PLANES - what a picture was on that machine: six sheets of single bits. Each hangs at its own depth, lit in its
// own colour, scaled to line up from exactly one place in the room. On every other bar the camera passes through it.
static float3 plPic(float2 p, constant U& u, Chip c) {                                     // the picture, in full colour
    float hz = -0.16;
    float3 col = mix(float3(1.0, 0.42, 0.12), float3(0.08, 0.05, 0.35), clamp((p.y - hz) * 1.05, 0.0, 1.0));
    float2 s = p - float2(0.34, 0.30); float sun = length(s);
    if (sun < 0.36 && (s.y > 0.02 || fract(s.y * 14.0 - 0.25 * u.beat) > 0.38 - 0.9 * s.y)) col = mix(float3(1.0, 0.86, 0.30), float3(1.0, 0.20, 0.36), clamp(0.5 - s.y * 1.6, 0.0, 1.0));
    float m = hz + 0.30 * ikRidge(p.x * 0.9 + 0.012 * u.beat, 6.0) - 0.05;
    if (p.y < m) col = mix(float3(0.10, 0.03, 0.30), float3(0.65, 0.18, 0.45), clamp((p.y - hz) * 3.2, 0.0, 1.0));
    for (int v = 0; v < 3; v++) {                                                         // the voices, as light over the ridge
        float y = 0.62 - 0.17 * float(v) + 0.10 * sqrt(c.info(v, u.st).y) * c.wave(v, u.st, p.x * 0.75);
        if (abs(p.y - y) < 0.012) col = v == 0 ? float3(1.0, 0.3, 0.2) : v == 1 ? float3(0.3, 0.9, 1.0) : float3(1.0, 1.0, 0.4);
    }
    if (p.y < hz) {
        float z = 0.36 / (hz - p.y); float2 g = float2(p.x * z, z + 0.9 * u.beat);
        col = gmod(floor(g.x * 1.6) + floor(g.y * 0.8), 2.0) < 0.5 ? float3(0.95, 0.35, 0.60) : float3(0.10, 0.04, 0.32);
        col = mix(float3(0.9, 0.34, 0.20), col, clamp((hz - p.y) * 4.5, 0.0, 1.0));
    }
    float hop = abs(sin(u.beat * PI * 0.5));
    float2 q = (p - float2(-0.62 + 0.10 * sin(u.beat * 0.4), -0.40 + 0.62 * hop)) / 0.34; float r2 = dot(q, q);
    float2 sh = (p - float2(-0.62 + 0.10 * sin(u.beat * 0.4), -0.76)) / float2(0.34, 0.065);
    if (dot(sh, sh) < 1.0) col *= 0.35;
    if (r2 < 1.0) {
        float3 n = float3(q, sqrt(1.0 - r2)); n.xy = rot2(0.3) * n.xy;
        float a = atan2(n.x, n.z) + u.beat * 0.8, b = asin(clamp(n.y, -1.0, 1.0));
        float li = 0.22 + 0.85 * max(dot(n, float3(0.45, 0.60, 0.66)), 0.0);
        col = (gmod(floor(a * 8.0 / TAU * 2.0) + floor(b * 8.0 / PI), 2.0) < 0.5 ? float3(0.10, 0.75, 0.70) : float3(1.0, 0.96, 0.90)) * li + pow(max(dot(n, normalize(float3(0.45, 0.60, 1.4))), 0.0), 40.0);
    }
    return clamp(col, float3(0.0), float3(1.0));
}
fragment float4 fs_planes(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float ph = u.beat / 8.0, away = pow(abs(sin(ph * PI)), 1.5) * smoothstep(0.0, 4.0, u.beat), side = gmod(floor(ph), 2.0) * 2.0 - 1.0, tier = floor(ph);
    float3 home = float3(0.0, 0.0, -4.0);
    float ang = side * away * (0.75 + 0.35 * hash11(tier)) + 1.6 * u.mouse.x, el = away * (0.42 - 0.75 * hash11(tier + 4.0)) + u.mouse.y;
    float3 mid = float3(0.0, 0.0, 1.9 * away), ro = mid + (home - mid) * 1.0, d0 = ro - mid;
    d0.xz = rot2(ang) * d0.xz; d0.yz = rot2(el) * d0.yz;
    ro = mid + d0 * (1.0 + 0.28 * away);
    float3 rd = camRay(uv, ro, float3(0.0, 0.0, 1.9 * away), 0.10 * side * away, mix(3.75, 2.0, away));
    float3 col = float3(0.006, 0.007, 0.014) + float3(0.02, 0.02, 0.05) * exp(-dot(uv, uv));
    const float2 grid = float2(230.0, 130.0);
    for (int k = 0; k < 6; k++) {
        float z = 0.95 * float(k) * smoothstep(0.0, 4.0, u.beat), t = (z - ro.z) / rd.z;
        if (t <= 0.0) continue;
        float scale = (z - home.z) / 4.0;                                                 // farther sheets are larger, so that they coincide from home
        float2 p = (ro + rd * t).xy / scale, e = float2(1.78, 1.0) - abs(p);
        if (min(e.x, e.y) < 0.0) { col += float3(0.0); continue; }
        float2 cell = floor(p * grid / 3.56), f = fract(p * grid / 3.56) - 0.5;
        float3 pic = plPic((cell + 0.5) * 3.56 / grid, u, c);
        int2 b = int2(int(gmod(cell.x, 4.0)), int(gmod(cell.y, 4.0)));                      // ordered dither, 4 x 4
        int bx = b.x ^ b.y, by = b.y, bay = ((bx & 1) << 3) | ((by & 1) << 2) | ((bx & 2)) | ((by & 2) >> 1);
        float3 lev = floor(sqrt(pic) * 3.0 + (float(bay) + 0.5) / 16.0);                      // two bits each of red, green, blue
        int ch = k / 2; float val = min(ch == 0 ? lev.x : ch == 1 ? lev.y : lev.z, 3.0);
        float hiBit = step(2.0, val), bit = (k & 1) == 0 ? hiBit : val - 2.0 * hiBit, wt = (k & 1) == 0 ? 2.0 / 3.0 : 1.0 / 3.0;
        float near1 = away * smoothstep(0.50, 0.30, max(abs(f.x), abs(f.y))) + (1.0 - away);
        float3 own = ch == 0 ? float3(1.0, 0.06, 0.02) : ch == 1 ? float3(0.06, 1.0, 0.10) : float3(0.04, 0.10, 1.0);
        own = mix(ch == 0 ? float3(1.0, 0.0, 0.0) : ch == 1 ? float3(0.0, 1.0, 0.0) : float3(0.0, 0.0, 1.0), own, away);
        col += own * bit * wt * near1 * (0.92 + away * 1.3 * ago(hist, 0.05 * float(k) + 0.04).x);
        col += own * away * 0.8 * smoothstep(0.012, 0.0, min(e.x, e.y));                      // edge-lit frame
        col += own * away * 0.05;
    }
    col = mix(col * col * 0.62 + col * 0.03, col, 0.30 * away);
    return epOut(col);
}

// 77. MINTERMS - the blitter could combine three pictures in 256 ways. Here are all of them at once, a wall of sixteen by
// sixteen, and the set pixels of any one of them are made of the whole wall again. The zoom never ends.
static float mtCell(float2 q, int m, constant U& u, Chip c, float px) {                       // q in -0.5..0.5; one of 256 logic functions
    float2 a = rot2(u.beat * PI / 16.0) * q, b = q - 0.17 * float2(sin(u.beat * PI / 8.0), cos(u.beat * PI / 8.0));
    float A = 0.27 - max(abs(a.x), abs(a.y)), B = 0.25 + 0.03 * u.kick - length(b);
    float C = 0.24 * sqrt(c.info(2, u.st).y + c.info(1, u.st).y * 0.5) * c.wave(c.info(2, u.st).y > 0.05 ? 2 : 1, u.st, q.x * 1.02 + 0.5) - q.y;
    float3 w = smoothstep(float3(-px), float3(px), float3(A, B, C)); float s = 0.0;
    for (int i = 0; i < 8; i++) if (((m >> i) & 1) == 1) s += ((i & 4) ? w.x : 1.0 - w.x) * ((i & 2) ? w.y : 1.0 - w.y) * ((i & 1) ? w.z : 1.0 - w.z);
    return s;
}
fragment float4 fs_minterms(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float cyc = u.beat / 16.0, k = floor(cyc), f = cyc - k, z = pow(16.0, f + 0.012 * u.kick);        // one level deeper every four bars
    // dive at a set pixel: the cell's centre row, a place where its function is on
    float2 aim = float2(4.0 + floor(8.0 * hash11(k + 0.3)), 4.0 + floor(8.0 * hash11(k + 7.7))) + 0.5, prev = float2(4.0 + floor(8.0 * hash11(k - 0.7)), 4.0 + floor(8.0 * hash11(k + 6.7))) + 0.5;
    float2 p = rot2(0.25 * sin(u.beat * TAU / 64.0) + 0.6 * u.mouse.x) * uv * 7.6;
    float2 centre = mix(float2(8.0), aim, 1.0 - pow(1.0 - f, 3.0) * step(k, 0.5) - (k > 0.5 ? pow(1.0 - f, 3.0) : 0.0));
    float2 x = centre + p / z; float px = 7.6 * 2.0 / (u.res.y * z);
    float3 col = float3(0.0); float mask = 1.0;
    for (int lv = 0; lv < 3 && mask > 0.003; lv++) {
        float2 id = floor(x), q = x - id - 0.5; id = float2(gmod(id.x, 16.0), gmod(id.y, 16.0));
        int m = int(id.y) * 16 + int(id.x);
        float vis = smoothstep(0.42, 0.08, px), line = smoothstep(0.5 - 0.035 - px, 0.5 - 0.022, max(abs(q.x), abs(q.y)));
        float s = mix(0.5, mtCell(q / 0.94, m, u, c, max(px * 1.1, 0.002)), vis) * (1.0 - line);
        float beat = ago(hist, 0.022 * length(id - aim)).x, on = float(int(floor(u.beat * 2.0) * 37.0) % 256 == m);
        float3 hue = cosPal(id.x / 40.0 + id.y / 23.0 + 0.02 * u.beat + 0.31 * float(lv), float3(0.02, 0.20, 0.52));
        hue = mix(float3(dot(hue, float3(0.33))), hue, 1.25);
        float deep = smoothstep(2.0, 9.0, z) * (lv == 0 ? 1.0 : 0.0) + (lv == 1 ? smoothstep(20.0, 60.0, z) : 0.0);     // the set area opens into the next wall
        col += mask * (1.0 - s) * (float3(0.004, 0.004, 0.012) + hue * 0.010);
        col += mask * s * (1.0 - deep) * hue * (0.42 + 0.75 * beat * beat + 1.2 * on * vis);
        mask *= s * deep;
        x = (q + 0.5) * 16.0; px *= 16.0;
    }
    col *= smoothstep(2.6, 0.6, length(uv));
    return epOut(max(col, float3(0.0)) * 1.05);
}

// 78. TRACKER - the module itself, as a road. Four channels wide, a step for every row; what the player will read next
// comes towards us, the row under the light is the one you hear. Notes, instruments and commands are the real ones.
constant uchar TR_NOTE[24] = { 'C','-','C','#','D','-','D','#','E','-','F','-','F','#','G','-','G','#','A','-','A','#','B','-' };
static uint trChar(uchar4 n, int at) {                                                   // "C#3 05 C40"
    int no = int(n.x) - 1;
    if (at < 3) { if (n.x == 0) return uint('-'); return at < 2 ? uint(TR_NOTE[(no % 12) * 2 + at]) : uint('1') + uint(no / 12); }
    int d = at == 4 ? int(n.y) / 16 : at == 5 ? int(n.y) & 15 : at == 7 ? int(n.z) & 15 : at == 8 ? int(n.w) >> 4 : at == 9 ? int(n.w) & 15 : -1;
    return d < 0 ? 32u : d < 10 ? uint('0') + uint(d) : uint('A') + uint(d - 10);
}
fragment float4 fs_tracker(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float row = u.st * ci[0].w, sw = u.beat * TAU / 32.0;
    float3 ro = float3(0.9 * sin(sw) + 2.0 * u.mouse.x, 2.35 + 0.5 * sin(sw * 1.5) + 1.5 * u.mouse.y, -3.6), rd = camRay(uv, ro, float3(0.35 * sin(sw), 0.35, 4.6), 0.10 * sin(sw), 1.45);
    float3 back = mix(float3(0.13, 0.030, 0.10), float3(0.006, 0.010, 0.040), smoothstep(-0.02, 0.45, rd.y)), col = back;
    if (rd.y > -0.02) for (int v = 0; v < 4; v++) {                                          // four scopes over the horizon
        float4 f = c.info(v, u.st); float x = rd.x / rd.z, y = rd.y / rd.z;
        float w = 0.075 + 0.085 * float(v) + 0.060 * sqrt(f.y) * c.wave(v, u.st, x * (0.8 + 0.25 * float(v)));
        col += chHue(v) * (0.0022 / (0.0022 + abs(y - w)) * (0.12 + 1.1 * f.y)) * smoothstep(1.7, 0.5, abs(x));
    }
    const float2 cs = float2(1.75, 0.80);                                                 // a cell: one channel, one row
    // blocks: walk the cells under the ray between the tallest block and the road
    float t0 = rd.y < 0.0 ? max((1.75 - ro.y) / rd.y, 0.0) : 0.0, tf = rd.y < 0.0 ? -ro.y / rd.y : 1e4, te = min(tf, 46.0), hitT = 1e5; float3 n = float3(0.0, 1.0, 0.0), base = float3(0.0); float hot = 0.0, high = 0.0;
    float2 o = float2((ro.x + 2.0 * cs.x) / cs.x, ro.z / cs.y + row), d = float2(rd.x / cs.x, rd.z / cs.y);
    d += float2(abs(d.x) < 1e-5 ? 1e-5 : 0.0, abs(d.y) < 1e-5 ? 1e-5 : 0.0);
    float2 g = floor(o + d * t0), sg = sign(d), inv = 1.0 / abs(d), sd = ((g - o) * sg + 0.5 + 0.5 * sg) * inv;
    for (int i = 0; i < 74; i++) {
        float tn = min(sd.x, sd.y);
        if (g.x >= 0.0 && g.x < 4.0 && g.y >= 0.0) {
            uchar4 q = c.note(int(g.y), int(g.x));
            if (q.x > 0) {
                float age = (row - g.y) / ci[0].w, played = step(0.0, age), H = 0.16 + (g.x > 2.5 ? (q.y == 1 ? 0.75 : q.y == 2 ? 0.95 : 0.30) : 0.028 * float(q.x));
                H = H * (1.0 + 0.9 * played * exp(-age * 9.0)) * (1.0 - 0.75 * smoothstep(0.25, 1.4, age));
                float3 lo = float3((g.x - 2.0) * cs.x + 0.14, 0.0, (g.y - row) * cs.y + 0.12), hi = float3((g.x - 1.0) * cs.x - 1.22, H, (g.y + 1.0 - row) * cs.y - 0.12);
                float3 r = float3(d.x * cs.x, abs(rd.y) < 1e-5 ? 1e-5 : rd.y, d.y * cs.y), a = (lo - ro) / r, b = (hi - ro) / r, mn = min(a, b), mx = max(a, b);
                float e = max(mn.x, max(mn.y, mn.z)), l = min(mx.x, min(mx.y, mx.z));
                if (e < l && e > 0.0) {
                    hitT = e; n = e <= mn.x ? float3(-sign(r.x), 0.0, 0.0) : e <= mn.y ? float3(0.0, -sign(r.y), 0.0) : float3(0.0, 0.0, -sign(r.z));
                    base = chHue(int(g.x)); if (g.x > 2.5) base = q.y == 1 ? float3(0.85, 0.88, 0.95) : q.y == 2 ? float3(0.95, 0.10, 0.45) : float3(0.08, 0.62, 0.55);
                    hot = played * exp(-age * 6.0); high = H; break;
                }
            }
        }
        if (tn > te) break;
        if (sd.x < sd.y) { g.x += sg.x; sd.x += inv.x; } else { g.y += sg.y; sd.y += inv.y; }
    }
    float3 l = normalize(float3(-0.5, 0.8, -0.4)); float far = 1e5;
    if (hitT < 1e4) {
        float3 x = ro + rd * hitT; far = hitT;
        col = hzLit(base * 0.8, 0.8, 0.0, n, rd, l, 1.0, clamp(0.35 + x.y / max(high, 0.1), 0.0, 1.0), float3(1.2, 1.1, 1.0), float3(0.20, 0.22, 0.34)) * 0.62 + base * hot * 2.6;
    } else if (tf < 90.0) {
        float3 x = ro + rd * tf; far = tf;
        float2 q = float2(x.x / cs.x + 2.0, x.z / cs.y + row), id = floor(q), f = q - id;
        bool road = id.x >= 0.0 && id.x < 4.0;
        col = road ? (gmod(id.y, 4.0) < 0.5 ? float3(0.055, 0.050, 0.095) : float3(0.020, 0.020, 0.042)) : float3(0.008, 0.008, 0.018);
        if (road && id.y >= 0.0 && id.y < ci[0].z) {
            uchar4 nn = c.note(int(id.y), int(id.x));
            float age = (row - id.y) / ci[0].w, now = age >= 0.0 ? exp(-age * 5.0) : 0.0;
            float2 ch = float2((f.x - 0.335) * 97.0, (1.0 - f.y) * 11.5 - 2.2); float at = floor(ch.x / 6.0);
            float fade = smoothstep(26.0, 9.0, tf);
            if (at >= 0.0 && at < 10.0) col += (nn.x > 0 || at > 2.5 ? chHue(int(id.x)) * (nn.x > 0 ? 1.0 : 0.22) : float3(0.12)) * glyphBit(trChar(nn, int(at)), float2(ch.x - at * 6.0, ch.y)) * (0.75 + 4.0 * now) * fade;
            col += chHue(int(id.x)) * now * 0.12 * step(0.5, float(nn.x));
        }
        float bar1 = exp(-abs(x.z - 0.4) * 16.0); col += float3(1.0, 0.85, 0.55) * bar1 * (0.35 + 0.8 * u.kick) * (abs(x.x) < 3.6 ? 1.0 : exp(-(abs(x.x) - 3.6) * 2.0));
        float rail = min(min(abs(x.x), abs(abs(x.x) - cs.x)), abs(abs(x.x) - 2.0 * cs.x));
        col += float3(0.35, 0.30, 0.65) * smoothstep(0.022 + 0.0012 * tf, 0.006, rail) * step(abs(x.x), 3.6) * 0.8;
        col += back * 0.25 * pow(1.0 - max(-rd.y, 0.0), 6.0);
    }
    if (far < 1e4) col = mix(back, col, exp(-pow(far / 27.0, 2.0)));
    return epOut(col);
}

// 79. SLOW SOUND - what the air would look like if sound took seconds to cross the room. Each voice is a point in a lake
// of gold; the rings are its true waveform, as loud as it was when they left, and they add where they meet, like air does.
struct SoundScene {
    Chip c; float st, beat;
    float2 src(int v) const { float a = float(v) * PI * 0.5 + 0.10 * beat; return (2.1 + 0.6 * sin(0.07 * beat + float(v))) * float2(cos(a), sin(a)); }
    float h(float2 p) const {
        float s = 0.0;
        for (int v = 0; v < 4; v++) {
            float d = length(p - src(v)), t = st - d * 0.26;
            if (t < 0.0) continue;
            float4 f = c.info(v, t);
            float k = v == 0 ? 1.1 : v == 3 ? 0.9 : 1.5 + 0.6 * clamp(log2(max(f.x, 60.0) / 300.0), -1.0, 1.0);
            s += c.wave(v, t, (st - d * 0.26) * k * 1.9) * f.y * f.y / (0.75 + 0.30 * d);
        }
        return 0.15 * s;
    }
};
fragment float4 fs_slowsound(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    SoundScene s;
    s.c = chipOf(cw, ci, cn); s.st = u.st; s.beat = u.beat;
    float ang = 0.045 * u.beat + 2.5 * u.mouse.x, el = 0.42 + 0.16 * sin(u.beat * 0.10) + u.mouse.y, dist = 8.6 - 1.2 * sin(u.beat * 0.07);
    float3 ta = float3(0.0, 0.0, 0.0), ro = dist * float3(sin(ang) * cos(el), sin(max(el, 0.12)), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.0, 1.45), l = normalize(float3(-0.45, 0.35, 0.8));
    l.xz = rot2(-ang) * l.xz;                                                              // the sun stays ahead of us
    float3 sky0 = float3(0.52, 0.20, 0.10), sky1 = float3(0.020, 0.030, 0.10);
    float3 col = mix(sky0, sky1, smoothstep(-0.05, 0.42, rd.y)) + float3(1.0, 0.55, 0.22) * (pow(max(dot(rd, l), 0.0), 60.0) * 0.8 + pow(max(dot(rd, l), 0.0), 6.0) * 0.18);
    if (rd.y < -0.001) {
        float t = -ro.y / rd.y;
        for (int i = 0; i < 3; i++) { float3 q = ro + rd * t; t += (q.y - s.h(q.xz)) / max(-rd.y, 0.12) * 0.7; }
        float3 x = ro + rd * t;
        float e = 0.022 + 0.0040 * t, h0 = s.h(x.xz), hx = s.h(x.xz + float2(e, 0.0)) - h0, hz = s.h(x.xz + float2(0.0, e)) - h0;
        float calm = exp(-t * 0.085);
        float3 n = normalize(float3(-hx / e * calm, 1.0, -hz / e * calm)), r = reflect(rd, n); r.y = abs(r.y);
        float fr = 0.55 + 0.45 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0);
        float3 env = mix(sky0 * 1.5, sky1 * 1.8, smoothstep(0.0, 0.50, r.y)) + float3(0.75, 0.80, 1.0) * smoothstep(0.55, 0.95, r.y) * 0.65;
        float sp = max(dot(r, l), 0.0);
        env += float3(1.0, 0.62, 0.28) * (pow(sp, 10.0) * 0.7 + pow(sp, 260.0) * 7.0);
        float3 gold = mix(float3(1.0, 0.55, 0.16), float3(1.0, 0.80, 0.52), smoothstep(-0.06, 0.08, h0));
        float3 c1 = env * gold * fr;
        for (int v = 0; v < 4; v++) { float d = length(x.xz - s.src(v)); float4 f = s.c.info(v, u.st - d * 0.26); c1 += chHue(v) * f.y * f.y * 0.16 * exp(-d * 0.55) * (0.4 + smoothstep(0.0, 0.10, h0)); }
        col = mix(col, c1, exp(-pow(t / 26.0, 2.0)));
    }
    for (int v = 0; v < 4; v++) {                                                            // the four voices, hovering
        float2 q = s.src(v); float4 f = s.c.info(v, u.st); float3 p = float3(q.x, 0.32 + 0.25 * f.y, q.y), o = ro - p; float b = dot(o, rd), d2 = dot(o, o) - b * b, r = 0.13 + 0.06 * f.y;
        if (d2 < r * r) { float3 n = (o + rd * (-b - sqrt(r * r - d2))) / r; col = hzStudio(reflect(rd, n)) * 0.45 * mix(chHue(v), float3(1.0), 0.3) + chHue(v) * (0.25 + 3.2 * f.y); }
        col += chHue(v) * f.y * 0.018 / (0.015 + d2);
    }
    return epOut(col * 0.92);
}
