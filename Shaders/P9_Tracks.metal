// Ten pictures of ten tracker files (118-127). They read what every voice was playing at any time, and the list of notes,
// so a thing can set off before its note and arrive exactly on it. They work for any file with any number of voices.
struct Trk {
    constant char* w; constant float4* i; constant float4* e;                      // i[0] = frames per second, frames, voices, events; i[1] = rows, seconds
    int voices() const { return int(i[0].z); }
    int events() const { return int(i[0].w); }
    int at(float t) const { return 2 + clamp(int(t * i[0].x), 0, int(i[0].y) - 1) * (1 + 2 * int(i[0].z)); }
    float4 head(float t) const { return i[at(t)]; }                                // row, first note still to come, level, tempo
    float4 now(int v, float t) const { return i[at(t) + 1 + 2 * v]; }              // Hz, volume, instrument, seconds since its note
    float4 next(int v, float t) const { return i[at(t) + 2 + 2 * v]; }             // seconds to its next note, that note, note now, notes so far
    float4 note(int k) const { return k < 0 || k >= int(i[0].w) ? float4(-99.0, 0.0, 0.0, 0.0) : e[k]; }   // seconds, voice, note, instrument + role / 256
    float wave(int v, float t, float ph) const { float x = fract(ph) * 64.0; int a = int(x) & 63, k = (clamp(int(t * i[0].x), 0, int(i[0].y) - 1) * int(i[0].z) + v) * 64; return mix(float(w[k + a]), float(w[k + ((a + 1) & 63)]), x - floor(x)) / 127.0; }
};
static Trk trkOf(constant char* w, constant float4* i, constant float4* e) { Trk t; t.w = w; t.i = i; t.e = e; return t; }
static int tkRole(float4 n) { return int(fract(n.w) * 256.0 + 0.5); }                  // 1 kick, 2 snare, 3 hat, 4 open hat, 5 bass, 6 chord, 7 lead
static float tkLane(float4 n, float lanes) { int r = tkRole(n); float v = r > 0 && r < 5 ? float(r - 1) : 4.0 + fract((n.z - 37.0) / 48.0) * 48.0 * (lanes - 4.0) / 48.0; return clamp(floor(v), 0.0, lanes - 1.0); }
#define TRACK_ARGS constant char* cw [[buffer(5)]], constant float4* ci [[buffer(6)]], constant float4* ce [[buffer(7)]]

// 118. MUSIC BOX - a drum as big as a gasometer with the song on it as pins. Each pin is one note of the file, at the angle
// where the turning brings it under the comb when that note sounds.
struct CombScene {
    float bend[44];
    float map(float3 p) const {                                                    // the comb: one tooth to a note
        float x = p.x + 22.0, k = clamp(floor(x), 0.0, 43.0), z = p.z + 4.55, b = bend[int(k)]; float len = 7.0 - 0.055 * k, q = clamp(-z / len, 0.0, 1.0); float y = p.y - b * (1.0 - q) * (1.0 - q);
        return hzBox(float3(x - k - 0.5, y, z + len * 0.5), float3(0.40, mix(0.10, 0.30, q), len * 0.5), 0.02);
    }
};
fragment float4 fs_musicbox(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); float now = u.st, W = 0.52, R = 4.4; int h = int(k.head(now).y);
    CombScene s; for (int i = 0; i < 44; i++) s.bend[i] = 0.0;
    for (int i = h - 26; i < h + 8; i++) { float4 n = k.note(i); if (n.x < -9.0) continue; float a = now - n.x; int l = int(tkLane(n, 44.0)); if (a < 0.0) s.bend[l] = max(s.bend[l], 0.55 * smoothstep(-0.16, 0.0, a)); else s.bend[l] += 0.42 * exp(-a * 4.5) * cos(a * 95.0); }
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-17.0 + 0.5 * b, 5.4, -20.0) : cut < 1.5 ? float3(12.0 - 0.6 * b, 2.6, -11.5) : float3(-29.0, 9.0 - 0.1 * b, -15.0), ta = cut < 0.5 ? float3(-3.0 + 0.3 * b, 0.6, -1.0) : cut < 1.5 ? float3(-2.0 - 0.4 * b, 0.4, -2.0) : float3(2.0, -0.5, -1.5);
    ro += float3(8.0 * u.mouse.x, 4.0 * max(u.mouse.y, -0.4), 0.0); float3 rd = camRay(uv, ro, ta, 0.0, 1.35), l = normalize(float3(-0.42, 0.72, -0.55)), sky = clSky(rd.y, 0.75), col = sky;
    float3 bn, bb0 = (float3(-22.6, -1.2, -12.2) - ro) / (rd + float3(1e-6)), bb1 = (float3(22.6, 1.4, -4.4) - ro) / (rd + float3(1e-6)), bl = min(bb0, bb1), bh = max(bb0, bb1); float u0 = max(max(bl.x, max(bl.y, bl.z)), 0.2), u1 = min(bh.x, min(bh.y, bh.z)), t = u0 < u1 ? hzMarch(s, ro, rd, u0, u1, 46, 0.96) : -1.0; if (t < 0.0) t = 1e5;      // teeth in their own slab, the rest is boxes
    int part = 0; float3 fn = float3(0.0, 1.0, 0.0); { float q = wkBox(ro, rd, float3(-22.6, -1.1, -17.9), float3(22.6, 0.6, -11.1), bn); if (q < t) { t = q; part = 1; fn = bn; } q = wkBox(ro, rd, float3(-23.5, -7.8, -18.5), float3(23.5, -1.0, -12.5), bn); if (q < t) { t = q; part = 1; fn = bn; } q = rd.y < 0.0 ? (-7.6 - ro.y) / rd.y : 1e5; if (q > 0.0 && q < min(t, 120.0)) { t = q; part = 2; fn = float3(0.0, 1.0, 0.0); } }
    float2 oc = float2(ro.y + 0.6, ro.z); float A = dot(rd.yz, rd.yz), B = dot(oc, rd.yz), C = dot(oc, oc) - R * R, D = B * B - A * C, tc = 1e5; float3 n = float3(0.0, 1.0, 0.0); int what = t < 1e4 ? 1 : 0;
    if (D > 0.0) { float q = (-B - sqrt(D)) / A; float x = ro.x + rd.x * q; if (q > 0.0 && abs(x) < 23.0) { tc = q; n = float3(0.0, (oc + rd.yz * q) / R); } }
    for (int e = 0; e < 2; e++) { float X = e == 0 ? -23.0 : 23.0, q = (X - ro.x) / rd.x; float2 y = oc + rd.yz * q; if (q > 0.0 && q < tc && dot(y, y) < 6.8 * 6.8 && (dot(y, y) > 0.0)) { tc = q; n = float3(X < 0.0 ? -1.0 : 1.0, 0.0, 0.0); } }
    if (tc < t) { t = tc; what = 2; }
    float3 pc = float3(0.0); float role = 0.0, hot = 0.0;                                                 // the pins that can be seen from here
    float Dp = B * B - A * (dot(oc, oc) - 25.0); if (Dp > 0.0) for (int i = h - 14; i < h + 34; i++) { float4 e = k.note(i); if (e.x < -9.0) continue; float a = (e.x - now) * W; if (a > 2.9 || a < -1.2) continue; float x = tkLane(e, 44.0) - 21.5, an = PI - 0.14 - a; float3 dir = float3(0.0, sin(an - PI * 0.0), cos(an)), c0 = float3(x, -0.6, 0.0) + dir * (R - 0.2), c1 = float3(x, -0.6, 0.0) + dir * (R + 0.42); float q = mrCap(ro, rd, c0, c1, 0.17); if (q < t) { t = q; what = 3; float3 X = ro + rd * q; pc = normalize(X - c0 - dir * clamp(dot(X - c0, dir), 0.0, 0.62)); role = float(tkRole(e)); hot = exp(-max(now - e.x, 0.0) * 5.0) * step(e.x, now); } }
    if (what > 0 && t < 1e4) {
        float3 x = ro + rd * t, base; float gloss = 0.0, sh = 1.0, ao = 1.0;
        if (what == 1) { n = part == 0 ? hzNormal(s, x, 0.01) : fn; float lane = floor(x.x + 22.0); bool tooth = part == 0; base = x.y < -7.5 ? float3(0.24, 0.234, 0.215) : tooth ? float3(0.46, 0.45, 0.42) : INK * 3.0; if (tooth && lane >= 0.0 && lane < 44.0) base = mix(base, RED * 0.85, clamp(abs(s.bend[int(lane)]) * 1.7, 0.0, 1.0)); gloss = tooth ? 0.8 : 0.1; sh = tooth || x.y > -1.2 ? hzShadow(s, x + n * 0.04, l, 0.08, 9.0, 9, 12.0) : 1.0; ao = tooth ? hzOcc(s, x, n, 0.5) : 0.9;
            float3 o = x + n * 0.02; float2 c = float2(o.y + 0.6, o.z); float a = dot(l.yz, l.yz), bb = dot(c, l.yz), dd = bb * bb - a * (dot(c, c) - R * R); if (dd > 0.0 && -bb + sqrt(dd) > 0.0 && abs(o.x) < 23.0 && dot(c, c) > R * R) sh = 0.0; }
        else if (what == 2) { float an = atan2(x.y + 0.6, x.z) + now * W; bool end1 = abs(n.x) > 0.5; float r = length(float2(x.y + 0.6, x.z)); base = float3(0.60, 0.585, 0.54); if (end1) { float g = abs(fract(an * 5.0 / PI) - 0.5); if (r > R) base = INK * 3.0; else base *= g > 0.30 || r > R - 0.7 || r < 1.0 ? 0.9 : 0.12; if (r > 6.3 && fract(an * 36.0 / PI) > 0.5) base = sky * 0.7; } else { base *= 1.0 - 0.22 * smoothstep(0.47, 0.49, abs(fract(x.x) - 0.5)); base *= 1.0 - 0.35 * smoothstep(0.488, 0.494, abs(fract(an * 8.0 / PI) - 0.5)); } gloss = 0.5; ao = 0.55 + 0.45 * smoothstep(-0.9, 0.3, n.y); if (abs(n.x) < 0.5 && x.y < 0.4 && x.z < -3.4) ao *= 0.6; }
        else { n = pc; base = role > 6.5 ? RED * 1.2 : role < 4.5 && role > 0.5 ? INK * 3.5 : float3(0.34, 0.33, 0.31); base = mix(base, float3(1.3, 1.2, 1.05), hot); gloss = 0.6; }
        col = clLit(base, n, l, sh, ao, 0.92) + gloss * float3(0.55, 0.54, 0.50) * pow(max(dot(n, normalize(l - rd)), 0.0), 34.0) * sh; col = mix(sky, col, exp(-pow(t * 0.0135, 2.4)));
    }
    float walk = now * 0.4; for (int i = 0; i < 5; i++) { float x = -18.0 + 9.0 * float(i) + 2.0 * sin(walk * 0.3 + float(i) * 2.0); float3 c = float3(x, 0.60, -14.6), o = c - ro; float z = dot(o, rd); float3 q = ro + rd * z - c; float dx = dot(q, normalize(cross(rd, float3(0.0, 1.0, 0.0)))), px = 0.0013 * z; if (z > 0.0 && z < t + 0.6) col = mix(col, INK, smoothstep(px, -px, clMan(float3(dx, q.y, 0.0), 1.5))); }
    return epOut(col);
}

// 119. STONE CHOIR - eight heads and nothing below the neck. Each has one voice of the file; its mouth is open as far as that
// voice is loud, and it lifts its chin with the pitch.
struct ChoirScene {
    float open[8], lift[8], wide[8]; float n;
    float head(float3 p, int v) const {
        p.yz = rot2(lift[v]) * (p.yz - float2(3.0, 0.0)) + float2(3.0, 0.0); float o = open[v]; p.y += p.y < 3.2 ? 0.0 : 0.0; float x = abs(p.x);
        float jaw = p.y < 4.0 ? 0.55 * o * smoothstep(4.4, 2.0, p.y) : 0.0; float3 q = float3(p.x, p.y + jaw, p.z);
        float d = hzBox(q - float3(0.0, 6.0, 0.4), float3(2.55 - 0.05 * abs(q.y - 7.0), 5.1, 2.5), 1.5);
        d = ffMin(d, hzBox(float3(p.x, p.y - 8.15, p.z + 2.0), float3(2.05, 0.26, 0.62), 0.24), 0.7);                                 // brow
        d = ffMin(d, ffCone(p, float3(0.0, 8.0, -2.4), float3(0.0, 5.25, -3.35), 0.42, 0.72), 0.35); d = ffMin(d, ffCone(float3(x, p.y, p.z), float3(0.0, 5.2, -3.1), float3(0.62, 5.1, -2.7), 0.45, 0.36), 0.25);     // nose
        d = max(d, -(length((float3(x, p.y, p.z) - float3(1.22, 7.05, -2.55)) * float3(0.95, 1.5, 1.0)) - 0.78)); d = min(d, length((float3(x, p.y, p.z) - float3(1.18, 7.0, -1.62)) * float3(0.9, 1.25, 1.0)) - 0.60);     // eyes
        float my = 3.55 - 0.45 * o; d = ffMin(d, (length(float3(p.x * 0.62, (p.y - my) / (0.55 + 0.9 * o), (p.z + 2.05) * 1.9)) - 0.98) * 0.45, 0.3);     // lips, and what they leave open
        d = max(d, -(length(float3(p.x / (1.15 + 0.15 * wide[v]), (p.y - my) / (0.10 + 1.05 * o), (p.z + 2.5) / 1.5)) - 1.0) * min(0.10 + 1.05 * o, 1.0) * 0.75);
        d = ffMin(d, hzBox(float3(x - 2.75, p.y - 6.3, p.z - 0.3), float3(0.28, 1.5, 0.75), 0.25), 0.2); return ffMin(d, max(length(p.xz - float2(0.0, 0.7)) - 1.95, p.y - 3.0), 0.8) * 0.85;
    }
    float map(float3 p) const {
        float a = atan2(p.x, p.z), w = 0.235, k = clamp(floor(a / w + 0.5 * n), 0.0, n - 1.0), r = length(p.xz); float d = p.y + 0.25 * sin(p.x * 0.21) * sin(p.z * 0.17); if (r < 27.0 || r > 45.0 || p.y > 14.0) return min(d, max(max(abs(r - 36.0) - 7.0, p.y - 13.0), 0.8));
        float b = a - w * (k + 0.5 - 0.5 * n); d = min(d, max(head(float3(sin(b) * r, p.y + 1.0, cos(b) * r - 36.0), int(k)), -1.0)); float2 c = float2(1.7), id = floor(p.xz / c), q = p.xz - (id + 0.5) * c; if (r < 31.0 && hash21(id) > 0.80 && p.y < 2.5) d = min(d, clMan(float3(q.x, p.y, q.y), 1.0)); else if (r < 31.0) d = min(d, max(0.4, p.y - 1.2)); return d;
    }
};
fragment float4 fs_choir(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); ChoirScene s; int V = min(k.voices(), 8); s.n = float(V);
    for (int i = 0; i < 8; i++) { int v = i < V ? i : 0; float4 a = k.now(v, u.st), b = k.now(v, max(u.st - 0.04, 0.0)); float vol = 0.5 * (a.y + b.y); s.open[i] = clamp(sqrt(vol) * 1.05 * exp(-a.w * 0.6), 0.0, 1.0); s.lift[i] = -0.02 - 0.16 * clamp(log2(max(a.x, 60.0) / 130.0) * 0.33, 0.0, 1.0) * s.open[i]; s.wide[i] = k.wave(v, u.st, 0.25); }
    float cut = gmod(floor(u.beat / 8.0), 4.0), b = gmod(u.beat, 8.0), sw = 0.05 * (b - 4.0); float3 ro = cut < 0.5 ? float3(-3.0 + 0.6 * b, 3.2, 3.0) : cut < 1.5 ? float3(8.0, 2.2, 20.0) : cut < 2.5 ? float3(-26.0 + 0.8 * b, 17.0, 6.0) : float3(-9.0, 6.0, 21.0), ta = cut < 0.5 ? float3(0.0, 6.2, 36.0) : cut < 1.5 ? float3(-3.0, 7.0, 36.0) : cut < 2.5 ? float3(3.0, 4.0, 35.0) : float3(-16.0 + sw, 5.0, 32.0);
    ro.xy += float2(5.0 * u.mouse.x, 4.0 * max(u.mouse.y, -0.3)); float3 rd = camRay(uv, ro, ta, 0.0, cut < 0.5 ? 1.15 : 1.25), l = normalize(float3(-0.80, 0.46, -0.34)), sky = clSky(rd.y, 0.95) * (0.80 + 0.4 * epFbm(float2(rd.x * 2.0, rd.y * 6.0) + 0.02 * u.beat)), col = sky;
    float t = hzMarch(s, ro, rd, 0.3, 130.0, 92, 0.92); if (t < 0.0 && rd.y < -0.004) t = min(-ro.y / rd.y, 400.0);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.02); float r = length(x.xz), a = atan2(x.x, x.z); bool fl = x.y < 0.28 && n.y > 0.7; float sh = hzShadow(s, x + n * 0.06, l, 0.15, 22.0, 18, 11.0), ao = hzOcc(s, x, n, 0.9); float kk = clamp(floor(a / 0.235 + 0.5 * s.n), 0.0, s.n - 1.0), bb = a - 0.235 * (kk + 0.5 - 0.5 * s.n); float3 q = float3(sin(bb) * r, x.y + 1.0, cos(bb) * r - 36.0); bool man = r < 30.9 && !fl; float3 base;
        if (fl) base = float3(0.24, 0.234, 0.215) * (0.75 + 0.5 * epFbm(x.xz * 0.5)); else if (man) base = INK * 1.6;
        else { base = float3(0.42, 0.41, 0.38) * (0.72 + 0.5 * epFbm(q.xy * 0.55 + kk * 7.0)) * (1.0 - 0.35 * smoothstep(0.55, 0.75, vnoise2(float2(q.x * 2.2 + kk * 3.0, q.y * 0.22)))); float o = s.open[int(kk)]; if (length(float2(q.x / 1.22, (q.y - 3.55 + 0.45 * o) / (0.12 + 1.08 * o))) < 1.0 && q.z > -2.62 && q.z < 0.0) base = RED * (0.5 + 0.6 * s.open[int(kk)]); if (abs(abs(q.x) - 1.18) < 0.62 && abs(q.y - 7.0) < 0.45 && q.z > -2.5 && q.z < -1.3) base = INK * 2.0; }
        col = clLit(base, n, l, sh, ao, 0.95); col = mix(sky, col, exp(-pow(t * 0.0150, 2.0)));
    }
    return epOut(col);
}

// 120. BALLISTICS - one ball to a voice. It leaves the plate of the note it has just played and lands on the plate of the next
// one when that is due; gravity decides how high it has to go. Ten exposures on one negative.
fragment float4 fs_ballistics(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); int V = min(k.voices(), 8); float now = u.st, NX = 30.0, zs = V > 4 ? 3.4 : 6.0;
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-16.0 + 0.8 * b, 5.0, -17.0) : cut < 1.5 ? float3(17.0 - 0.5 * b, 17.0, -15.0) : float3(-25.0, 3.4, 3.0 + 0.2 * b), ta = cut < 0.5 ? float3(-2.0 + 0.2 * b, 6.0, 9.0) : cut < 1.5 ? float3(0.0, 4.0, 9.0) : float3(0.0, 7.0, 9.0);
    ro += float3(8.0 * u.mouse.x, 5.0 * max(u.mouse.y, -0.3), 0.0); float3 rd = camRay(uv, ro, ta, 0.0, 1.45), l = normalize(float3(-0.50, 0.74, -0.44)), sky = float3(0.016, 0.0158, 0.0152) + clSky(rd.y, 0.16), col = sky;
    float t = 1e5; float3 n = float3(0.0, 1.0, 0.0), base = float3(0.0); float key = 1.0; bool ball = false;
    float ty = rd.y < 0.0 ? -ro.y / rd.y : 1e5; float3 X = ro + rd * min(ty, 1e4);
    if (ty < 1e4) { t = ty; base = float3(0.060, 0.0588, 0.055); }
    for (int v = 0; v < V; v++) {                                                                        // rows of plates: a slab, then the one cell that matters
        float z0 = zs * (float(v) + 0.5 - 0.5 * float(V)) + 9.0; float3 bn; float tb = wkBox(ro, rd, float3(-24.0, -0.2, z0 - 1.25), float3(24.0, 0.62, z0 + 1.25), bn); if (tb > t) continue;
        float4 a = k.now(v, now), f = k.next(v, now); float px = 48.0 / NX; float lane = -1.0; if (f.z > 0.5) lane = clamp(floor(gmod(f.z - 43.0, 48.0) * NX / 48.0), 0.0, NX - 1.0); float dip = 0.55 * exp(-a.w * 9.0);
        for (int q = 0; q < 5; q++) { float xh = ro.x + rd.x * (tb + 0.002), c = clamp(floor((xh + 24.0) / px + sign(rd.x) * float(q)), 0.0, NX - 1.0), top = 0.55 - (c == lane ? dip : 0.0); float3 m; float th = wkBox(ro, rd, float3(-24.0 + px * c + 0.06, -0.2, z0 - 1.2), float3(-24.0 + px * (c + 1.0) - 0.06, top, z0 + 1.2), m); if (th < t) { t = th; n = m; float hotp = c == lane ? exp(-a.w * 3.0) : 0.0; base = mix(gmod(c, 2.0) < 0.5 ? PAPER * 0.70 : PAPER * 0.52, RED * 1.6, hotp); break; } }
    }
    for (int v = 0; v < V; v++) for (int g = 0; g < 10; g++) {
        float tm = now - 0.034 * float(g); if (tm < 0.0) break; float4 a = k.now(v, tm), f = k.next(v, tm); if (f.z < 0.5 || f.y < 0.5) continue; float T = min(a.w + f.x, 0.8), q = a.w + f.x > 4.0 ? 0.0 : clamp(a.w / max(T, 0.02), 0.0, 1.0); float2 la = floor(float2(gmod(f.z - 43.0, 48.0), gmod(f.y - 43.0, 48.0)) * NX / 48.0); float x = mix(la.x, la.y, q) * 48.0 / NX - 24.0 + 24.0 / NX, z0 = zs * (float(v) + 0.5 - 0.5 * float(V)) + 9.0;
        float3 c = float3(x, 1.5 + 0.5 * 380.0 * T * T * q * (1.0 - q), z0); float r = 0.95, fade = float(g) / 10.0; float3 o = ro - c; float bb = dot(o, rd), h = bb * bb - dot(o, o) + r * r; if (h < 0.0) continue; float tq = -bb - sqrt(h);
        if (tq > 0.0 && tq < t) { float3 m = (o + rd * tq) / r; float3 body = tkRole(k.note(int(k.head(tm).y) - 1)) > 90 ? INK : v == V - 1 ? RED * 1.5 : PAPER * 1.05; if (g == 0) { t = tq; n = m; base = body; ball = true; } else { float edge = smoothstep(0.0, 0.25, sqrt(h) / r), w = (1.0 - fade) * 0.55 * edge; col += body * (0.25 + 1.7 * max(dot(m, l), 0.0)) * w * 0.9; } }
    }
    float3 ghost = col - sky; col = sky;
    if (t < 1e4) {
        float3 x = ro + rd * t; float sh = 1.0; if (!ball) for (int v = 0; v < V; v++) { float4 a = k.now(v, now), f = k.next(v, now); if (f.z < 0.5 || f.y < 0.5) continue; float T = a.w + f.x, q = T > 4.0 ? 0.0 : clamp(a.w / max(T, 0.02), 0.0, 1.0); T = min(T, 0.8); float2 la = floor(float2(gmod(f.z - 43.0, 48.0), gmod(f.y - 43.0, 48.0)) * NX / 48.0); float3 c = float3(mix(la.x, la.y, q) * 48.0 / NX - 24.0 + 24.0 / NX, 1.5 + 190.0 * T * T * q * (1.0 - q), zs * (float(v) + 0.5 - 0.5 * float(V)) + 9.0), o = c - x; float d = dot(o, l), g = sqrt(max(dot(o, o) - d * d, 0.0)); if (d > 0.0) sh *= smoothstep(0.55, 0.85 + 0.03 * d, g); }
        float spot = smoothstep(46.0, 14.0, length(x.xz - float2(0.0, 9.0))); col = clLit(base, n, l, sh, 1.0, 1.05 * spot) + (ball ? float3(0.45) * pow(max(dot(n, normalize(l - rd)), 0.0), 40.0) : float3(0.0)); if (t == ty) { float2 g = abs(fract(X.xz / 6.0) - 0.5); col *= 1.0 + 0.8 * smoothstep(0.494, 0.499, max(g.x, g.y)); }
        col = mix(sky, col, exp(-pow(t * 0.013, 2.4)));
    }
    return epOut(col + ghost);
}

// 121. GRAND ACTION - under the lid, down among the hammers. The hammer starts early enough to be at the string on time; what
// you see of the string is where it has been during the exposure.
struct HammerScene {
    float rise[40];
    float map(float3 p) const {
        float x = p.x + 40.0, k = clamp(floor(x / 2.0), 0.0, 39.0), r = rise[int(k)], a = -0.62 * (1.0 - r); float3 q = float3(x - 2.0 * k - 1.0, p.y + 1.6, p.z + 6.0); q.yz = rot2(-a) * q.yz; q.yz = float2(q.y, q.z);
        float d = hzBox(q - float3(0.0, 0.0, 4.2), float3(0.16, 0.20, 4.2), 0.06); float3 h = q - float3(0.0, 1.45, 8.2); d = min(d, hzBox(h + float3(0.0, 0.5, 0.0), float3(0.34, 1.0, 0.62), 0.12)); float felt = length(float2(h.y * 0.62 - 0.10, h.z)) - 0.98; d = min(d, max(max(felt, abs(h.x) - 0.46), -h.y - 0.35));
        d = min(d, hzBox(float3(p.x, p.y + 1.8, p.z + 6.4), float3(42.0, 0.9, 0.7), 0.1)); d = min(d, hzBox(float3(q.x, p.y + 2.8, p.z + 1.0), float3(0.50, 0.20, 9.0), 0.05)); return min(d * 0.92, p.y + 5.2);
    }
};
fragment float4 fs_piano(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); float now = u.st; int h = int(k.head(now).y); HammerScene s; float amp[40]; for (int i = 0; i < 40; i++) { s.rise[i] = 0.0; amp[i] = 0.0; }
    for (int i = h - 30; i < h + 10; i++) { float4 n = k.note(i); if (n.x < -9.0) continue; int r = tkRole(n), l = int(r > 0 && r < 5 ? float(r - 1) * 1.0 : 4.0 + gmod(n.z - 37.0, 36.0)); float a = now - n.x, f = a < 0.0 ? smoothstep(-0.13, 0.0, a) : 1.0 - smoothstep(0.02, 0.22, a); l = clamp(l, 0, 39); s.rise[l] = max(s.rise[l], f); if (a >= 0.0) amp[l] = max(amp[l], exp(-a * 1.7)); }
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-23.0 + 1.3 * b, 0.6, -9.5) : cut < 1.5 ? float3(-34.0 + 0.6 * b, 9.5, -4.0) : float3(27.0 - 0.8 * b, 4.6, 25.0), ta = cut < 0.5 ? float3(-12.0 + 1.3 * b, 1.6, 6.0) : cut < 1.5 ? float3(-10.0 + 0.4 * b, 2.0, 8.0) : float3(6.0 - 0.6 * b, 1.6, 2.0);
    ro += float3(6.0 * u.mouse.x, 2.0 * u.mouse.y, 0.0); float3 rd = camRay(uv, ro, ta, 0.0, 1.05), l = normalize(float3(-0.48, 0.70, -0.30)), fog = float3(0.020, 0.0197, 0.019), col = fog + float3(0.10, 0.098, 0.09) * smoothstep(0.1, 0.9, rd.y);
    float top1 = (7.6 - ro.y) / rd.y, st0 = ro.y > 7.6 ? (rd.y < 0.0 ? top1 : 1e4) : 0.1, st1 = ro.y < 7.6 && rd.y > 0.0 ? min(top1, 110.0) : 110.0, t = st0 < st1 ? hzMarch(s, ro, rd, st0, st1, 60, 0.94) : -1.0, lim1 = t > 0.0 ? t : 1e5;
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.01); float kk = clamp(floor((x.x + 40.0) / 2.0), 0.0, 39.0), r = s.rise[int(kk)], sh = hzShadow(s, x + n * 0.03, l, 0.08, 16.0, 10, 12.0), ao = hzOcc(s, x, n, 0.5), sl = abs(fract((x.x + 40.0) / 2.0 / 1.0 * 1.0 + 0.5) - 0.5); (void)sl; float a = -0.62 * (1.0 - r); float2 q = rot2(-a) * float2(x.y + 1.6, x.z + 6.0); bool head = q.y > 6.9 && q.x > 0.55 && x.y > -4.0;
        float3 base = x.y < -5.0 ? float3(0.10, 0.098, 0.092) : head ? (q.x > 1.15 ? RED * 1.25 : PAPER * 0.72) : q.x > -0.3 && q.x < 0.3 && q.y > 0.6 ? PAPER * 0.62 * (0.85 + 0.2 * vnoise(x * float3(9.0, 9.0, 1.2))) : INK * 3.0; float st = abs(fract((x.x + 40.0) / 2.0) - 0.5); if (sh > 0.0 && x.y < 1.4) sh *= 1.0 - 0.45 * smoothstep(0.05, 0.02, st);
        col = clLit(base, n, l, sh, ao, 0.85); col = mix(fog, col, exp(-pow(t * 0.019, 2.0)));
    }
    float ys = 1.55, ts = (ys - ro.y) / rd.y; if (ts > 0.0 && ts < lim1 && ts < 200.0) {                  // the strings
        float3 x = ro + rd * ts; float g = (x.x + 40.0) / 2.0, kk = floor(g); if (kk >= 0.0 && kk < 40.0 && x.z > -5.0 && x.z < 70.0) {
            float along = clamp((x.z + 5.0) / 75.0, 0.0, 1.0), A = amp[int(kk)] * (0.40 * abs(sin(PI * along * 1.0)) + 0.16 * abs(sin(PI * along * 3.0))), w = 0.045 + 0.022 * smoothstep(20.0, 0.0, kk), px = max(ts * 1.1 / u.res.y / max(abs(rd.y), 0.05) * abs(rd.y) , 0.004), d = 0.0, off = (fract(g) - 0.5) * 2.0;
            float in1 = smoothstep(px, -px, abs(off) - A - w), dens = A > 0.02 ? clamp(w * 1.6 / (A + w) / sqrt(max(1.0 - pow(min(abs(off) / (A + w), 0.985), 2.0), 0.03)), 0.0, 1.0) : 1.0; (void)d; float hi = 0.45 + 0.9 * pow(abs(sin(x.z * 0.02 + 1.3)), 6.0); float3 sc = mix(kk < 14.0 ? float3(0.50, 0.485, 0.45) : float3(0.66, 0.65, 0.62), float3(1.5, 1.42, 1.25), 0.6 * amp[int(kk)]) * hi; if (kk < 14.0) sc *= 0.75 + 0.25 * step(0.5, fract(x.z * 3.0 + off * 4.0)); col = mix(col, mix(fog, sc, exp(-pow(ts * 0.019, 2.0))), in1 * dens);
        }
    }
    return epOut(col);
}

// 122. CONTAINER PORT - every note that has been played is a container, and it stands where it was put down. One crane, one
// row, one voice; the next box is already on its way.
struct PortScene {
    Trk k; float now, H; int V; float cnt[8], frac[8];
    float height(float2 id) const { if (id.y < 0.0 || id.y >= float(V) || id.x < 0.0) return 0.0; float n = cnt[int(id.y)], full = n - id.x * H; return clamp(full, 0.0, H) * 2.6; }
    float trace(float3 ro, float3 rd, int steps, thread float3& n, thread float2& cell) const {        // cells 6.4 by 4: a container and the gap round it
        float2 g = float2(6.4, 4.0), o = float2(ro.x, ro.z) / g, d = float2(rd.x, rd.z) / g, id = floor(o), sg = float2(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0), inv = 1.0 / max(abs(d), float2(1e-5)), nx = float2(d.x < 0.0 ? o.x - id.x : id.x + 1.0 - o.x, d.y < 0.0 ? o.y - id.y : id.y + 1.0 - o.y) * inv;
        for (int i = 0; i < steps; i++) { float h = height(id); if (h > 0.0) { float3 lo = float3(id.x * g.x + 0.15, 0.0, id.y * g.y + 0.75), m; float t = wkBox(ro, rd, lo, float3(lo.x + 6.1, h, lo.z + 2.5), m); if (t < 1e4) { n = m; cell = id; return t; } } if (rd.y > 0.0 && ro.y + rd.y * min(nx.x, nx.y) > H * 2.6 + 0.1) return -1.0; if (nx.x < nx.y) { nx.x += inv.x; id.x += sg.x; } else { nx.y += inv.y; id.y += sg.y; } }
        return -1.0;
    }
};
fragment float4 fs_port(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); PortScene s; s.k = trkOf(cw, ci, ce); s.now = u.st; s.V = min(s.k.voices(), 8); float V = float(s.V), most = 0.0; for (int v = 0; v < 8; v++) { float4 f = s.k.next(v < s.V ? v : 0, u.st); s.cnt[v] = f.w; s.frac[v] = f.x; most += v < s.V ? f.w / float(s.V) : 0.0; }
    s.H = 6.0; float edge = most / s.H * 6.4, cut = gmod(floor(u.beat / 16.0), 4.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(edge + 34.0, 7.0, -13.0 + 0.4 * b) : cut < 1.5 ? float3(edge * 0.75 - 14.0 + 1.2 * b, 34.0, -20.0) : cut < 2.5 ? float3(edge * 0.30 + 0.8 * b, 2.0, 16.0) : float3(edge * 0.5 + 26.0, 13.0, 58.0 - 0.6 * b), ta = cut < 0.5 ? float3(edge * 0.7, 11.0, 17.0) : cut < 1.5 ? float3(edge * 0.6, 4.0, 14.0) : cut < 2.5 ? float3(edge * 0.30 + 40.0, 13.0, 16.0) : float3(edge * 0.6, 9.0, 12.0);
    ro += float3(12.0 * u.mouse.x, 8.0 * max(u.mouse.y, -0.2), 0.0); float3 rd = camRay(uv, ro, ta, 0.0, 1.0), l = normalize(float3(0.52, 0.62, -0.58)), sky = clSky(rd.y, 1.12), col = sky, n = float3(0.0, 1.0, 0.0), m; float2 id = float2(0.0), i2;
    float t = s.trace(ro, rd, 74, n, id); int what = t > 0.0 ? 1 : 0; if (t < 0.0) { t = rd.y < -0.0005 ? -ro.y / rd.y : 1e5; n = float3(0.0, 1.0, 0.0); } float lvl = 0.0, voice = 0.0;
    for (int v = 0; v < s.V; v++) {                                                                      // cranes, and the box on the hook
        float c = s.cnt[v], cx = floor(c / s.H), lv = c - cx * s.H, x = cx * 6.4, z = float(v) * 4.0, prev = floor(max(c - 1.0, 0.0) / s.H) * 6.4, w = s.frac[v], p = clamp(1.0 - w / 0.8, 0.0, 1.0); float trol = 22.4 - 0.0, y = lv * 2.6 + 0.0 + (trol - 4.0 - lv * 2.6) * (1.0 - p * p), gx = mix(x, prev, smoothstep(0.35, 0.0, 0.8 - w) * 0.0);
        if (w < 0.8) { float q = wkBox(ro, rd, float3(gx + 0.15, y, z + 0.75), float3(gx + 6.25, y + 2.5, z + 3.25), m); if (q < t) { t = q; n = m; what = 2; voice = float(v); lvl = y; id = float2(c, float(v)); } }
        for (int j = 0; j < 4; j++) { float3 lo = j == 0 ? float3(gx + 2.7, trol, z - 0.2) : j == 1 ? float3(gx + 2.8, 0.0, z - 0.15) : j == 2 ? float3(gx + 2.8, 0.0, z + 3.85) : float3(gx + 2.5, trol - 0.9, z + 1.2), hi = j == 0 ? float3(gx + 3.8, trol + 1.1, z + 4.2) : j == 1 ? float3(gx + 3.3, trol, z + 0.15) : j == 2 ? float3(gx + 3.3, trol, z + 4.15) : float3(gx + 4.0, trol, z + 2.8); float q = wkBox(ro, rd, lo, hi, m); if (q < t) { t = q; n = m; what = 3; voice = float(v); } }
        if (w < 0.8) { float q = (z + 2.0 - ro.z) / rd.z; float3 x1 = ro + rd * q; if (q > 0.0 && q < t && x1.y > y + 2.5 && x1.y < trol) { float px = 0.0012 * q, g = min(abs(x1.x - gx - 0.6 - (x1.y - y - 2.5) / (trol - y - 2.5) * 2.2), abs(x1.x - gx - 5.8 + (x1.y - y - 2.5) / (trol - y - 2.5) * 2.2)); if (g < 0.05 + px) { t = q; what = 4; } } }
    }
    if (what > 0 || t < 1e4) {
        float3 x = ro + rd * t, base; float sh = 1.0, ao = 1.0; if (what != 4) { float3 e = x + n * 0.03, q; if (s.trace(e, l, 16, q, i2) > 0.0) sh = 0.0; }
        if (what == 0) { base = float3(0.20, 0.195, 0.18) * (0.8 + 0.4 * epFbm(x.xz * 0.35)); float zz = fract(x.z / 4.0); if (x.z > -1.0 && x.z < 4.0 * V + 1.0) base = mix(base, PAPER * 0.6, smoothstep(0.02, 0.012, abs(zz - 0.5 * 0.0 - 0.02))); if (x.z < -3.0 || x.z > 4.0 * V + 3.0) base = float3(0.055, 0.054, 0.052); }
        else if (what == 3) base = INK * 3.2; else if (what == 4) base = INK;
        else { float vv = what == 2 ? voice : id.y, y = what == 2 ? x.y - lvl : x.y, lev = floor(y / 2.6), h1 = hash21(float2(vv * 7.0 + 1.0, what == 2 ? id.x : id.x * s.H + lev)), fy = fract(y / 2.6 + (what == 2 ? 0.02 : 0.0)) * 2.6, ax = abs(n.x) > 0.5 ? x.z : x.x; bool tune = s.k.voices() > 5 ? vv > 4.5 && vv < 5.5 : vv > 2.5; base = tune ? RED * (0.75 + 0.5 * h1) : h1 < 0.30 ? INK * 3.5 : h1 < 0.62 ? float3(0.20, 0.196, 0.185) : h1 < 0.85 ? float3(0.42, 0.41, 0.38) : PAPER * 0.85;
            if (abs(n.y) < 0.5) { float rib = abs(fract(ax * 1.7) - 0.5) * 2.0; float vis = exp(-t * 0.012); base *= mix(0.86, 0.66 + 0.42 * smoothstep(0.25, 0.75, rib), vis); base *= smoothstep(0.02, 0.12, fy) * smoothstep(2.60, 2.46, fy) * 0.75 + 0.25; ao = 0.72 + 0.28 * smoothstep(0.0, 6.0, x.y); if (what == 1 && abs(n.x) > 0.5 && abs(fract(x.z / 4.0) - 0.5) < 0.012) base *= 0.35; } }
        col = clLit(base, n, l, sh, ao, 1.0); col = mix(sky, col, exp(-pow(t * 0.0075, 2.2)));
    }
    for (int i = 0; i < 6; i++) { float3 c = float3(edge + 3.0 + 4.0 * float(i) + sin(u.beat * 0.2 + float(i)), 0.0, 3.9 + 4.0 * float(i % 4)), o = c - ro; float z = dot(o, rd); float3 q = ro + rd * z - c; float dx = dot(q, normalize(cross(rd, float3(0.0, 1.0, 0.0)))), px = 0.0013 * z; if (z > 0.0 && z < t + 0.5) col = mix(col, INK, smoothstep(px, -px, clMan(float3(dx, q.y, 0.0), 1.8))); }
    return epOut(col);
}
