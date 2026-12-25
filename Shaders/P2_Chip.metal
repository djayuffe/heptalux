// Eight pictures of an AHX module (72-79), in ink, ash, paper and one red. Nothing here imitates the music: the shaders read what each of the four voices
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
constant float3 INK = float3(0.0085, 0.0085, 0.0090);
constant float3 ASH = float3(0.170, 0.167, 0.160);
constant float3 PAPER = float3(0.72, 0.695, 0.635);
constant float3 RED = float3(0.60, 0.026, 0.009);

// 72. LATHE - four towers turned on the sound. The cross-section at any height is the waveform that voice had at that
// moment; the top is now, and the last seconds of the song stand below it in stone. The people are people.
struct LatheScene {
    Chip c;
    float now, turn;
    float man(float3 p, float x, float z, float s) const { p -= float3(x, -3.4, z); p /= s; float a = clamp(p.y, 0.10, 0.36); return min(length(float3(p.x, (p.y - a) * 0.9, p.z)) - 0.062 - 0.02 * smoothstep(0.36, 0.1, p.y), length(p - float3(0.0, 0.50, 0.0)) - 0.052) * s * 0.8; }
    float map(float3 p) const {
        float k = clamp(floor(p.x / 3.0) + 0.5, -1.5, 1.5), x = p.x - 3.0 * k, z = p.z - 1.1 * k * k * 0.0 - 1.9 * (k + 1.5) * 0.75;
        int v = int(k + 1.6);
        float r = length(float2(x, z)), d;
        if (r > 1.45) d = r - 1.25;
        else {
            float t = now - (8.6 - p.y) * 0.27;
            if (t < 0.0) d = max(r - 0.42, 0.02);
            else {
                float a = atan2(z, x) / TAU + turn, vol = c.info(v, t).y;
                d = (r - 0.50 - 0.72 * sqrt(vol) * (0.10 + 0.90 * (0.5 + 0.5 * c.wave(v, t, a)))) * 0.42;
            }
            d = max(d, p.y - 8.6);
        }
        d = min(d, p.y + 3.4);
        return p.y < -2.9 ? min(d, min(man(p, -2.9, -2.1, 0.62), min(man(p, -2.72, -2.0, 0.60), man(p, 1.6, -0.9, 0.62)))) : d;
    }
};
fragment float4 fs_lathe(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    LatheScene s;
    s.c = chipOf(cw, ci, cn); s.now = u.st; s.turn = 0.012 * u.beat;
    float cut = gmod(floor(u.beat / 16.0), 2.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro = cut < 0.5 ? float3(-6.6 + 0.10 * b, -2.75, -6.4 + 0.08 * b) : float3(7.2 - 0.05 * b, -2.2 + 0.05 * b, -3.6), ta = cut < 0.5 ? float3(0.4, 2.1, 2.6) : float3(-0.4, 3.0, 2.2);
    ro += float3(4.0 * u.mouse.x, 3.0 * max(u.mouse.y, -0.1), 0.0);
    float3 rd = camRay(uv, ro, ta, cut < 0.5 ? -0.06 : 0.0, 1.25), l = normalize(float3(-0.80, 0.42, -0.34));
    float3 back = mix(float3(0.42, 0.41, 0.385), float3(0.20, 0.20, 0.197), smoothstep(-0.05, 0.75, rd.y)), col = back;
    float tf = rd.y < 0.0 ? (-3.4 - ro.y) / rd.y : 1e4, t = hzMarch(s, ro, rd, 0.2, min(tf, 44.0), 92, 1.0);
    bool fl = t < 0.0 || t > tf - 0.02 * tf * 0.1;
    if (fl) t = tf;
    if (t < 200.0) {
        fl = fl || (ro + rd * t).y < -3.37 + 0.001 * t;
        float3 x = ro + rd * t, n = fl ? float3(0.0, 1.0, 0.0) : hzNormal(s, x, 0.010 + 0.0008 * t);
        float k = clamp(floor(x.x / 3.0) + 0.5, -1.5, 1.5); int v = int(k + 1.6);
        float at = s.now - (8.6 - x.y) * 0.27, sh = hzShadow(s, x + n * 0.03, l, 0.06, 7.0, 18, 16.0), ao = hzOcc(s, x, n, 0.22);
        float4 f = s.c.info(v, at);
        bool folk = !fl && x.y < -2.9 && length(float2(x.x - 3.0 * k, x.z - 1.425 * (k + 1.5))) > 1.3;
        float3 base = fl ? float3(0.36, 0.35, 0.325) : folk ? INK : PAPER * 0.80;
        base *= 0.88 + 0.16 * vnoise(x * float3(2.0, 9.0, 2.0));
        if (!fl && !folk && f.z > 0.5 && f.w < 0.045 && v != 3) base = RED;                       // one course of brick where a note was struck
        if (!fl && !folk && v == 3 && f.z > 1.5 && f.z < 2.5) base = RED;                         // the snare is all red
        col = base * (float3(2.1, 2.03, 1.88) * max(dot(n, l), 0.0) * sh + float3(0.23, 0.235, 0.235) * (0.62 + 0.38 * n.y) * ao);
        col = mix(back, col, exp(-pow(t * 0.030, 2.0)));
    }
    return epOut(col);
}

// 73. GLENZ - four convex solids of smoked glass inside each other, one of them red. Every ray is cut exactly by all of
// their planes and loses ink at each; what is left of the light after them lies on the paper.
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
    float3x3 m[4]; float4 h[4];
    float3 c; float2 squash;
    // xyz = what comes through, w = light off the facets
    float4 through(float3 ro, float3 rd) const {
        float3 s = float3(squash.y, squash.x, squash.y), o = (ro - c) / s, d = rd / s, T = float3(1.0);
        float sp = 0.0;
        for (int k = 0; k < 4; k++) {
            int f0, f1;
            float3 O = m[k] * o, D = m[k] * d;
            float2 t = gzPlanes(O, D, h[k].x, h[k].y, h[k].z, f0, f1);
            if (t.x >= t.y || t.y < 0.0) continue;
            float3 Dn = normalize(D);
            for (int j = 0; j < 2; j++) {
                int f = j == 0 ? f0 : f1;
                float3 n = gzFace(f); float g = abs(dot(Dn, n)), open1 = f / 2 < 3 ? 1.0 : f / 2 < 7 ? 0.45 : 0.72;
                float ink = open1 * (0.26 + 0.55 * pow(1.0 - g, 1.5));
                T *= k == 1 ? mix(float3(1.0), float3(0.86, 0.060, 0.025), min(ink * 1.5, 1.0)) : mix(float3(1.0), float3(0.20, 0.20, 0.205), ink);
                float3 r = reflect(Dn, n * ((f & 1) == 1 ? -1.0 : 1.0));
                sp += (j == 0 ? 1.0 : 0.25) * (0.03 + 0.80 * pow(1.0 - g, 5.0)) * smoothstep(0.45, 0.80, r.y) * dot(T, float3(0.33));
            }
        }
        return float4(T, sp);
    }
};
fragment float4 fs_glenz(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    GlenzScene s;
    float x = fract(u.beat), hop = 4.0 * x * (1.0 - x), hit = exp(-x * 9.0) + exp(-(1.0 - x) * 20.0);
    s.c = float3(0.0, 1.62 + 0.42 * hop - 0.26 * hit, 0.0); s.squash = float2(1.0 - 0.20 * hit + 0.03 * hop, 1.0 + 0.12 * hit);
    for (int k = 0; k < 4; k++) {
        float f = float(k), sz = 1.62 - 0.36 * f, v = 0.5 * (c.info(k, u.st).y + c.info(k, u.st - 0.05).y);
        s.m[k] = asRot(normalize(float3(1.0, 0.7 - 0.5 * f, 0.4 * f - 0.3)), u.beat * (0.20 + 0.09 * f) * (k == 1 || k == 3 ? -1.0 : 1.0)) * asRot(float3(0.0, 1.0, 0.0), 0.17 * u.beat);
        s.h[k] = float4(sz * (0.80 + 0.20 * v), sz * (1.04 - 0.22 * v), sz * (0.98 - 0.06 * v), sz);
    }
    float cut = gmod(floor(u.beat / 8.0), 4.0), ang = 1.3 * cut + 0.02 * u.beat + 2.5 * u.mouse.x, el = (cut == 1.0 ? 0.95 : cut == 3.0 ? 0.50 : 0.10) + u.mouse.y, dist = cut == 2.0 ? 3.4 : 5.4;
    float3 ta = float3(cut == 0.0 ? 0.9 : 0.0, cut == 1.0 ? 0.9 : 1.45, 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, cut == 2.0 ? 0.35 : 0.0, 1.95);
    float3 back = PAPER * mix(0.98, 0.70, smoothstep(-0.2, 1.1, rd.y)), col = back, l = normalize(float3(-0.62, 0.80, -0.25));
    if (rd.y < 0.0) {
        float3 p = ro + rd * (-ro.y / rd.y); float r2 = dot(p.xz, p.xz);
        float contact = 1.0 - 0.45 * exp(-dot(p.xz, p.xz) * 0.5) * exp(-hop * 2.0);
        col = mix(back, PAPER * 0.98 * s.through(p, l).xyz * contact, exp(-r2 * 0.012));
    }
    float4 g = s.through(ro, rd);
    return epOut(col * g.xyz + g.w * float3(1.0, 0.98, 0.93));
}

// 74. KEFRENS SILK - the classic bars, drawn as the hardware drew them: one scan line at a time, each laid over the last.
// The hand that moves them is the module: four waveforms, one line for every moment. Black, ash, paper; drums in red.
fragment float4 fs_kefrens(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 p = centred(in.uv, u.res) - 0.2 * u.mouse;
    Chip c = chipOf(cw, ci, cn);
    float asp = u.res.x / u.res.y, cut = floor(u.beat / 16.0), lean = (gmod(cut, 2.0) - 0.5) * 0.34;
    p = rot2(lean) * p;
    float3 col = PAPER * (0.92 - 0.10 * p.y);
    const float step1 = 1.0 / 30.0;
    float line = floor((1.42 - p.y) / step1), shade = 1.0;
    for (int k = 0; k < 84; k++) {                                                          // walk back up: the first bar found is the one on top
        float l = line - float(k);
        if (l < 0.0) break;
        int v = int(gmod(l, 4.0));
        float s = l * step1, t = u.st - s * 0.62;
        if (t < 0.0) continue;
        float4 f = c.info(v, t);
        float fv = float(v), h = hash11(l * 0.37 + 0.2);
        float x = 0.62 * asp * sin(u.beat * 0.20 + s * (0.75 + 0.22 * fv) + 1.57 * fv) + 0.46 * sqrt(f.y) * c.wave(v, t, s * 0.40 + 0.05 * u.beat + 0.25 * fv), w = (v == 3 ? 0.020 : 0.045) + (0.10 + 0.13 * h) * f.y;
        float d = (p.x - x) / w, side = (p.x - x + 0.05) / w;
        if (abs(d) < 1.0) {
            float z = sqrt(1.0 - d * d), lam = max(z * 0.60 - d * 0.80, 0.0);
            float3 h1 = v == 0 ? INK * 2.2 : v == 1 ? ASH : v == 2 ? PAPER : RED;
            float top = clamp((1.42 - s - p.y) / 0.5, 0.0, 1.0);                                // the cut end at the top is where it was laid
            col = h1 * (0.20 + 1.25 * lam) * mix(1.0, 0.55, top) + float3(0.05) * pow(lam, 12.0);
            break;
        }
        if (abs(d) < 1.55 && d > 0.0) shade = min(shade, mix(0.42, 1.0, smoothstep(1.0, 1.55, d)));   // each stands a little in front of the next
    }
    return epOut(col * shade);
}

// 75. SNAKE CHARMER - unlimited bobs, except that each is a plaster ball with weight. Four voices: size is how loud a
// voice was when the ball passed, height is the note. The melody is the blue one.
fragment float4 fs_snakes(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float cut = gmod(floor(u.beat / 8.0), 4.0), b0 = u.beat - 8.0 * floor(u.beat / 8.0);
    float ang = 1.9 * cut + 0.03 * b0 + 2.5 * u.mouse.x, el = (cut == 1.0 ? 1.15 : cut == 3.0 ? 0.42 : 0.07) + u.mouse.y, dist = cut == 1.0 ? 7.4 : 5.6;
    float3 ta = float3(0.0, cut == 1.0 ? -0.6 : 0.10, 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.0, 1.95), l = normalize(float3(-0.70, 0.62, -0.35));
    float ground = -1.35, best = rd.y < 0.0 ? (ground - ro.y) / rd.y : 1e4, floorT = best, occ = 1.0;
    float3 F = best < 1e3 ? ro + rd * best : float3(0.0), nc = float3(0.0);
    float shade = 1.0, nr = 1.0; int who = -1;
    float4 B[40];
    for (int v = 0; v < 4; v++) for (int k = 0; k < 10; k++) {
        float fv = float(v), a = fv * TAU / 4.0, late = 0.084 * float(k), t = u.st - late;
        int id = v * 10 + k;
        if (t < 0.0) { B[id] = float4(0.0, -99.0, 0.0, 0.01); continue; }
        float4 f = c.info(v, t);
        float b = (u.beat - late * u.bpm / 60.0) * 0.42, lift = f.x > 1.0 ? clamp(log2(f.x / (v == 0 ? 90.0 : v == 3 ? 200.0 : 350.0)), -1.0, 1.0) : 0.0;
        float R = 2.0 + 0.6 * sin(b * 1.7 + a), th = b * (1.0 + 0.12 * fv) + a, r = (0.13 + 0.50 * sqrt(f.y)) * (1.0 - 0.042 * float(k));
        float3 q = float3(R * cos(th), max(0.55 + 0.80 * lift + 0.55 * sin(b * 2.3 + a * 2.0), ground + r), R * sin(th));
        B[id] = float4(q, r);
        float3 o = ro - q; float bb = dot(o, rd), dd = bb * bb - dot(o, o) + r * r;
        if (dd > 0.0) { float h = -bb - sqrt(dd); if (h > 0.0 && h < best) { best = h; nc = q; nr = r; who = id; } }
    }
    float3 back = mix(float3(0.50, 0.485, 0.445), float3(0.30, 0.297, 0.285), smoothstep(-0.1, 0.8, rd.y)), col = back;
    if (who >= 0 || floorT < 1e3) {
        float3 x = ro + rd * best, n = who >= 0 ? (x - nc) / nr : float3(0.0, 1.0, 0.0);
        for (int i = 0; i < 40; i++) {                                                         // exact shadows, exact occlusion, from every ball
            if (i == who) continue;
            float3 o = B[i].xyz - x; float r = B[i].w, along = dot(o, l), d2 = dot(o, o);
            if (along > 0.0) shade = min(shade, smoothstep(0.88, 1.10, sqrt(max(d2 - along * along, 0.0)) / r));
            occ *= 1.0 - max(dot(n, o), 0.0) / sqrt(d2) * r * r / d2 * 0.9;
        }
        int v = who / 10;
        float3 base = who < 0 ? float3(0.36, 0.35, 0.325) : v == 0 ? INK * 2.4 : v == 1 ? PAPER : v == 2 ? HZ_BLUE : ASH * 1.5;
        if (who >= 0) occ *= 0.60 + 0.40 * smoothstep(ground, ground + 1.2, x.y);
        col = base * (float3(1.75, 1.70, 1.58) * max(dot(n, l), 0.0) * shade + float3(0.27, 0.275, 0.275) * (0.60 + 0.40 * n.y) * max(occ, 0.0));
        if (who >= 0) col += float3(0.10) * pow(max(dot(n, normalize(l - rd)), 0.0), 24.0) * shade;
        else col = mix(back, col, exp(-dot(x.xz, x.xz) * 0.010));
    }
    return epOut(col);
}

// 76. SIX PLANES - a print pulled apart. Three inks, two screens each: black, red, grey, every sheet a field of single
// bits. They hang at different depths, scaled so that they register from exactly one place in the room.
static float3 plPic(float2 p, constant U& u, Chip c) {                                     // coverage of black, red and grey
    float3 q = float3(0.0, 0.0, 0.10 + 0.22 * smoothstep(1.0, -0.4, p.y));
    float2 s = p - float2(0.42, 0.24); float R = 0.58 + 0.02 * u.kick;
    if (length(s) < R) q = float3(0.0, 0.92, 0.0);                                                // the red disc
    for (int i = 0; i < 9; i++) {                                                            // slabs, as high as the voices are loud
        float k = float(i), x0 = -1.72 + 0.40 * k, w = 0.10 + 0.10 * hash11(k * 3.1 + 0.4), top = -0.42 + 0.55 * hash11(k * 1.7 + 2.0) + 0.55 * sqrt(c.info(i % 4, u.st - 0.05 * k).y);
        float dx = p.x - x0;
        if (dx > 0.0 && dx < w && p.y < top) q = dx < w * 0.36 ? float3(0.28, 0.0, 0.55) : float3(0.97, 0.0, 0.3);
        else if (dx >= w && dx < w + 0.55 * (top - p.y) && dx < w + 0.32 && p.y < top - 0.06 && q.x < 0.5) q.z = min(q.z + 0.30, 1.0);   // and their shade
    }
    float st = floor((p.x + 1.8) * 9.0) / 9.0, stair = -1.02 + 0.30 * st + 0.02;                     // a stair across the whole sheet
    if (p.y < stair) q = p.y > stair - 0.035 ? float3(0.0, 0.0, 0.05) : float3(0.86, 0.0, 0.5);
    float man = gmod(u.beat * 0.055, 3.2) - 1.5, ms = floor((man + 1.8) * 9.0) / 9.0, foot = -1.0 + 0.30 * ms; float2 m = p - float2(man, foot);
    if ((abs(m.x) < 0.020 + 0.012 * (0.16 - m.y) && m.y > 0.0 && m.y < 0.115) || length(m - float2(0.0, 0.138)) < 0.019) q = float3(1.0, 0.0, 0.0);
    return q;
}
fragment float4 fs_planes(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float ph = u.beat / 8.0, away = pow(abs(sin(ph * PI)), 1.5) * smoothstep(0.0, 4.0, u.beat), side = gmod(floor(ph), 2.0) * 2.0 - 1.0, tier = floor(ph);
    float3 home = float3(0.0, 0.0, -4.0), mid = float3(0.0, 0.0, 1.9 * away), d0 = home - mid;
    float ang = side * away * (0.70 + 0.35 * hash11(tier)) + 1.6 * u.mouse.x, el = away * (0.42 - 0.75 * hash11(tier + 4.0)) + u.mouse.y;
    d0.xz = rot2(ang) * d0.xz; d0.yz = rot2(el) * d0.yz;
    float3 ro = mid + d0 * (1.0 + 0.20 * away), rd = camRay(uv, ro, mid, 0.06 * side * away, mix(3.92, 2.3, away)), col = PAPER * (1.02 - 0.16 * dot(uv, uv) * 0.3);
    for (int k = 0; k < 6; k++) {
        float z = 0.95 * float(k) * smoothstep(0.0, 4.0, u.beat), t = (z - ro.z) / rd.z;
        if (t <= 0.0) continue;
        float scale = (z - home.z) / 4.0;
        float2 p = (ro + rd * t).xy / scale, e = float2(1.78, 1.0) - abs(p);
        if (min(e.x, e.y) < 0.0) continue;
        int ch = k / 2;
        float sa = ch == 0 ? 0.785 : ch == 1 ? 0.262 : 1.309;                      // each ink has its own screen angle
        float2 g = rot2(sa) * p * 74.0, cell = floor(g), f = fract(g) - 0.5, at = rot2(-sa) * ((cell + 0.5) / 74.0);
        float3 pic = plPic(at, u, c); float val = ch == 0 ? pic.x : ch == 1 ? pic.y : pic.z;
        float dotr = (k & 1) == 0 ? clamp(val * 1.5, 0.0, 1.0) : clamp(val * 3.0 - 2.0 * floor(val * 1.5), 0.0, 1.0);  // high screen, low screen
        float px = 74.0 * 2.0 * t / (u.res.y * scale * mix(3.92, 2.3, away)), r = dotr * 0.78, on = smoothstep(px, -px, length(f) - r) * step(0.02, dotr);
        float3 ink = ch == 0 ? float3(0.055, 0.055, 0.058) : ch == 1 ? float3(0.88, 0.075, 0.035) : float3(0.56, 0.555, 0.54);
        col *= mix(float3(1.0), ink, on * ((k & 1) == 0 ? 0.94 : 0.70));
        col *= 1.0 - away * (0.035 + 0.5 * smoothstep(0.010, 0.004, min(e.x, e.y)));                 // the film itself, and its edge
    }
    return epOut(col);
}

// 77. MINTERMS - the blitter could combine three pictures in 256 ways. Here are all of them on one sheet, and the black of
// any one of them is made of the whole sheet again. The one the beat is on is printed red.
static float mtCell(float2 q, int m, constant U& u, Chip c, float px) {                       // q in -0.5..0.5; one of 256 logic functions
    float2 a = rot2(u.beat * PI / 16.0) * q, b = q - 0.17 * float2(sin(u.beat * PI / 8.0), cos(u.beat * PI / 8.0));
    float A = 0.27 - max(abs(a.x), abs(a.y)), B = 0.25 + 0.03 * u.kick - length(b);
    float C = 0.24 * sqrt(c.info(2, u.st).y + c.info(1, u.st).y * 0.5) * c.wave(c.info(2, u.st).y > 0.05 ? 2 : 1, u.st, q.x * 1.02 + 0.5) - q.y;
    float3 w = smoothstep(float3(-px), float3(px), float3(A, B, C)); float s = 0.0;
    for (int i = 0; i < 8; i++) if (((m >> i) & 1) == 1) s += ((i & 4) ? w.x : 1.0 - w.x) * ((i & 2) ? w.y : 1.0 - w.y) * ((i & 1) ? w.z : 1.0 - w.z);
    return s;
}
fragment float4 fs_minterms(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float cyc = u.beat / 16.0, k = floor(cyc), f = cyc - k, z = pow(16.0, f);                          // one level deeper every four bars
    float2 aim = float2(4.0 + floor(8.0 * hash11(k + 0.3)), 4.0 + floor(8.0 * hash11(k + 7.7))) + 0.5;
    float2 p = rot2(0.785 * gmod(k, 2.0) * 0.0 + 0.6 * u.mouse.x) * uv * 7.6, centre = mix(float2(8.0), aim, 1.0 - pow(1.0 - f, 3.0)), x = centre + p / z;
    float px = 7.6 * 2.0 / (u.res.y * z), mask = 1.0;
    float3 col = float3(0.0); bool flip = gmod(k, 2.0) > 0.5;
    float hb = floor(u.beat * 2.0); int now = int(aim.y + floor(5.0 * hash11(hb * 0.71)) - 2.0) * 16 + int(aim.x + floor(5.0 * hash11(hb * 1.37 + 3.0)) - 2.0);
    for (int lv = 0; lv < 3 && mask > 0.003; lv++) {
        float2 id = floor(x), q = x - id - 0.5; id = float2(gmod(id.x, 16.0), gmod(id.y, 16.0));
        int m = int(id.y) * 16 + int(id.x);
        float vis = smoothstep(0.42, 0.08, px), line = smoothstep(0.462 - px, 0.470, max(abs(q.x), abs(q.y)));
        float s = mix(0.5, mtCell(q / 0.93, m, u, c, max(px * 1.1, 0.002)), vis) * (1.0 - line);
        float deep = lv == 0 ? smoothstep(2.0, 9.0, z) : lv == 1 ? smoothstep(20.0, 60.0, z) : 0.0;
        float3 paper = flip ? INK : PAPER, ink = m == now && lv == 0 ? RED : flip ? PAPER : INK;
        col += mask * (1.0 - s) * paper + mask * s * (1.0 - deep) * ink;
        mask *= s * deep; flip = !flip;
        x = (q + 0.5) * 16.0; px *= 16.0;
    }
    return epOut(col);
}

// 78. TRACKER - the module itself, as an avenue. Four channels wide, a step for every row; the blocks are its notes and
// the lettering on the ground is its data. The row that sounds is red.
constant uchar TR_NOTE[24] = { 'C','-','C','#','D','-','D','#','E','-','F','-','F','#','G','-','G','#','A','-','A','#','B','-' };
static uint trChar(uchar4 n, int at) {                                                   // "C#3 05 C40"
    int no = int(n.x) - 1;
    if (at < 3) { if (n.x == 0) return uint('-'); return at < 2 ? uint(TR_NOTE[(no % 12) * 2 + at]) : uint('1') + uint(no / 12); }
    int d = at == 4 ? int(n.y) / 16 : at == 5 ? int(n.y) & 15 : at == 7 ? int(n.z) & 15 : at == 8 ? int(n.w) >> 4 : at == 9 ? int(n.w) & 15 : -1;
    return d < 0 ? 32u : d < 10 ? uint('0') + uint(d) : uint('A') + uint(d - 10);
}
fragment float4 fs_tracker(VOut in [[stage_in]], constant U& u [[buffer(0)]], CHIP_ARGS) {
    float2 uv = centred(in.uv, u.res);
    Chip c = chipOf(cw, ci, cn);
    float row = u.st * ci[0].w, cut = gmod(floor(u.beat / 16.0), 2.0), sw = u.beat * TAU / 64.0;
    float3 ro = cut < 0.5 ? float3(0.05 + 2.0 * u.mouse.x, 0.72 + 1.5 * max(u.mouse.y, -0.3), -3.4) : float3(-5.2 + 2.0 * u.mouse.x, 5.6 + 1.5 * u.mouse.y, -3.2);
    float3 rd = camRay(uv, ro, cut < 0.5 ? float3(0.25 * sin(sw), 1.25, 6.0) : float3(0.7, 0.0, 4.2), cut < 0.5 ? 0.0 : -0.08, cut < 0.5 ? 1.10 : 1.5);
    float3 back = mix(float3(0.52, 0.505, 0.465), float3(0.27, 0.268, 0.258), smoothstep(-0.02, 0.60, rd.y)), col = back;
    const float2 cs = float2(1.75, 0.80);
    const float tall = 4.6;
    float t0 = rd.y < 0.0 ? max((tall - ro.y) / rd.y, 0.0) : 0.0, tf = rd.y < 0.0 ? -ro.y / rd.y : 1e4, te = rd.y < 0.0 ? min(tf, 60.0) : min((tall - ro.y) / max(rd.y, 1e-4), 60.0), hitT = 1e5, hot = 0.0, high = 1.0;
    float3 n = float3(0.0, 1.0, 0.0); int chan = 0;
    float2 o = float2((ro.x + 2.0 * cs.x) / cs.x, ro.z / cs.y + row), d = float2(rd.x / cs.x, rd.z / cs.y);
    d += float2(abs(d.x) < 1e-5 ? 1e-5 : 0.0, abs(d.y) < 1e-5 ? 1e-5 : 0.0);
    float2 g = floor(o + d * t0), sg = sign(d), inv = 1.0 / abs(d), sd = ((g - o) * sg + 0.5 + 0.5 * sg) * inv;
    for (int i = 0; i < 84; i++) {
        float tn = min(sd.x, sd.y);
        if (g.x >= 0.0 && g.x < 4.0 && g.y >= 0.0) {
            uchar4 q = c.note(int(g.y), int(g.x));
            if (q.x > 0) {
                float age = (row - g.y) / ci[0].w, played = step(0.0, age), H = g.x > 2.5 ? (q.y == 1 ? 2.6 : q.y == 2 ? 3.5 : 0.7) : 0.35 + 0.075 * float(q.x);
                H = min(H * (1.0 + 0.14 * played * exp(-age * 10.0)), tall) * (1.0 - smoothstep(0.35, 1.5, age));      // played, it goes back into the ground
                bool left = g.x < 1.5;
                float3 lo = float3((g.x - 2.0) * cs.x + (left ? 0.05 : 1.15), 0.0, (g.y - row) * cs.y + 0.10), hi = float3(lo.x + 0.55, H, lo.z + 0.60);
                float3 r = float3(d.x * cs.x, abs(rd.y) < 1e-5 ? 1e-5 : rd.y, d.y * cs.y), a = (lo - ro) / r, b = (hi - ro) / r, mn = min(a, b), mx = max(a, b);
                float e = max(mn.x, max(mn.y, mn.z)), l1 = min(mx.x, min(mx.y, mx.z));
                if (e < l1 && e > 0.0 && H > 0.01) {
                    hitT = e; n = e <= mn.x ? float3(-sign(r.x), 0.0, 0.0) : e <= mn.y ? float3(0.0, -sign(r.y), 0.0) : float3(0.0, 0.0, -sign(r.z));
                    hot = played * step(age, 0.30); high = H; chan = int(g.x); break;
                }
            }
        }
        if (tn > te) break;
        if (sd.x < sd.y) { g.x += sg.x; sd.x += inv.x; } else { g.y += sg.y; sd.y += inv.y; }
    }
    float3 l = normalize(float3(-0.75, 0.55, -0.30)); float far = 1e5;
    if (hitT < 1e4) {
        float3 x = ro + rd * hitT; far = hitT;
        float3 base = hot > 0.5 ? RED : chan == 3 ? INK * 3.0 : PAPER * 0.72;
        base *= 0.90 + 0.14 * vnoise(x * float3(3.0, 7.0, 3.0) + float3(0.0, 0.0, row * cs.y * 3.0));
        col = base * (float3(1.9, 1.84, 1.70) * max(dot(n, l), 0.0) + float3(0.26, 0.265, 0.265) * (0.6 + 0.4 * n.y) * (0.45 + 0.55 * clamp(x.y / 1.2, 0.0, 1.0)));
    } else if (tf < 120.0) {
        float3 x = ro + rd * tf; far = tf;
        float2 q = float2(x.x / cs.x + 2.0, x.z / cs.y + row), id = floor(q), f = q - id;
        bool road = id.x >= 0.0 && id.x < 4.0;
        col = road ? (gmod(id.y, 4.0) < 0.5 ? float3(0.052, 0.051, 0.049) : float3(0.030, 0.0298, 0.029)) : float3(0.25, 0.243, 0.225);
        if (road && id.y >= 0.0 && id.y < ci[0].z) {
            uchar4 nn = c.note(int(id.y), int(id.x));
            float age = (row - id.y) / ci[0].w, x0 = id.x < 1.5 ? 0.385 : 0.03;
            float2 ch = float2((f.x - x0) * 104.0, (1.0 - f.y) * 10.5 - 1.7); float at = floor(ch.x / 6.0), fade = smoothstep(34.0, 10.0, tf);
            if (at >= 0.0 && at < 10.0) col = mix(col, age >= 0.0 && age < 0.30 && nn.x > 0 ? RED * 1.6 : PAPER * (nn.x > 0 ? 1.0 : 0.16), glyphBit(trChar(nn, int(at)), float2(ch.x - at * 6.0, ch.y)) * fade);
            // shade of the blocks to the left and in front
            for (int j = 0; j < 2; j++) for (int m = 0; m < 3; m++) {
                int gx = int(id.x) - j, gy = int(id.y) - m; if (gx < 0) continue;
                uchar4 b = c.note(gy, gx); if (b.x == 0) continue;
                float ag = (row - float(gy)) / ci[0].w, H = (gx == 3 ? (b.y == 1 ? 2.6 : b.y == 2 ? 3.5 : 0.7) : 0.35 + 0.075 * float(b.x)) * (1.0 - smoothstep(0.35, 1.5, ag));
                float lx = (float(gx) - 2.0) * cs.x + (gx < 2 ? 0.05 : 1.15), lz = (float(gy) - row) * cs.y + 0.10;
                float2 a = (float2(lx, lz) - x.xz) / l.xz, e = (float2(lx + 0.55, lz + 0.60) - x.xz) / l.xz; float s0 = max(min(a.x, e.x), min(a.y, e.y)), s1 = min(max(a.x, e.x), max(a.y, e.y));
                if (s1 > max(s0, 0.0) && max(s0, 0.0) * l.y < H) { col *= 0.42; j = 2; break; }
            }
        }
        if (abs(x.z - 0.02) < 0.022 && abs(x.x) < 3.6) col = RED * 1.4;                          // the play line
    }
    if (far < 1e4) col = mix(back, col, exp(-pow(far / 24.0, 1.6)));
    return epOut(col);
}

// 79. SLOW SOUND - what the air would look like if sound took seconds to cross the room. Four voices stand in a black
// mirror; the rings are their true waveforms, as loud as they were when they left, and they add where they meet.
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
    float cut = gmod(floor(u.beat / 16.0), 3.0), b0 = u.beat - 16.0 * floor(u.beat / 16.0);
    float ang = 0.8 * cut + 0.018 * b0 + 2.5 * u.mouse.x, el = (cut == 1.0 ? 1.18 : cut == 2.0 ? 0.34 : 0.10) + max(u.mouse.y, -0.05), dist = cut == 1.0 ? 9.5 : 7.4;
    float3 ta = float3(0.0, cut == 1.0 ? 0.0 : 0.75, 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.0, 1.35);
    // an overcast sky with one slit of white over the horizon
    float3 col = mix(float3(0.62, 0.60, 0.555), float3(0.085, 0.086, 0.086), smoothstep(0.0, 0.55, rd.y));
    float dT = 1e5; float3 pole = float3(0.0); int who = -1;
    for (int v = 0; v < 4; v++) {                                                            // the voices: black masts, as tall as they are loud
        float2 q = s.src(v), o = ro.xz - q, d = rd.xz; float a = dot(d, d), b = dot(o, d), r = 0.085, h = b * b - a * (dot(o, o) - r * r);
        if (h <= 0.0) continue;
        float t = (-b - sqrt(h)) / a, y = ro.y + rd.y * t, H = 0.35 + 2.7 * sqrt(s.c.info(v, u.st).y);
        if (t > 0.0 && y > -0.1 && y < H && t < dT) { dT = t; who = v; float2 pn = (o + d * t) / r; pole = float3(pn.x, y / H, pn.y); }
    }
    if (rd.y < -0.0005) {
        float t = -ro.y / rd.y;
        for (int i = 0; i < 3; i++) { float3 q = ro + rd * t; t += (q.y - s.h(q.xz)) / max(-rd.y, 0.12) * 0.7; }
        if (t < dT) {
            who = -1;
            float3 x = ro + rd * t;
            float e = 0.022 + 0.0040 * t, h0 = s.h(x.xz), hx = s.h(x.xz + float2(e, 0.0)) - h0, hz = s.h(x.xz + float2(0.0, e)) - h0, calm = exp(-t * 0.075) * 1.25;
            float3 n = normalize(float3(-hx / e * calm, 1.0, -hz / e * calm)), r = reflect(rd, n); r.y = abs(r.y);
            float fr = 0.03 + 0.97 * pow(1.0 - max(dot(n, -rd), 0.0), 4.0);
            float3 env = mix(float3(0.62, 0.60, 0.555), float3(0.085, 0.086, 0.086), smoothstep(0.0, 0.30, r.y)) + float3(9.0, 8.8, 8.2) * smoothstep(0.55, 0.80, r.y) * smoothstep(-0.05, 0.05, r.x * 0.8 + r.z * 0.6);          // half the sky is lit
            for (int v = 0; v < 4; v++) {                                                     // the masts, bent in the rings
                float2 q = s.src(v), o = x.xz - q, d = normalize(r.xz + 1e-5); float b = -dot(o, d), off = abs(o.x * d.y - o.y * d.x), H = 0.35 + 2.7 * sqrt(s.c.info(v, u.st).y);
                if (b > 0.0 && off < 0.085 && b * r.y / max(length(r.xz), 1e-3) < H) env = v == 2 ? RED : INK;
            }
            col = INK * 0.6 + env * fr * 1.05;
            col = mix(col, float3(0.50, 0.485, 0.45), 1.0 - exp(-pow(t / 34.0, 2.0)));
        }
    }
    if (who >= 0) { float lam = max(dot(normalize(float3(pole.x, 0.0, pole.z)), normalize(float3(-0.8, 0.0, -0.5))), 0.0); col = (who == 2 ? RED : INK * 1.6) * (0.35 + 1.4 * lam); }
    return epOut(col);
}
