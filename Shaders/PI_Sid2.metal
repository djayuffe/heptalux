// 175-184: ten more pictures of three-voice SID tunes. Uses Sf, sfOf, sfAA and the letters of PG_Sid.

// 175. KUGELTANZ - vector balls: sixty-four of them holding a figure, then breaking for the next.
static float3 sgBall(int i, int shape) {
    float fi = float(i);
    if (shape == 0) return (float3(float(i % 4), float((i / 4) % 4), float(i / 16)) - 1.5) * 1.05;
    if (shape == 1) { float a = float(i % 16) / 16.0 * TAU, b = float(i / 16) / 4.0 * TAU + a; return float3((2.0 + 0.8 * cos(b)) * cos(a), 0.8 * sin(b), (2.0 + 0.8 * cos(b)) * sin(a)); }
    if (shape == 2) { float y = 1.0 - 2.0 * (fi + 0.5) / 64.0, r = sqrt(1.0 - y * y), a = fi * 2.39996; return float3(cos(a) * r, y, sin(a) * r) * 2.5; }
    float t = fi / 64.0, a = t * TAU * 3.0 + float(i & 1) * PI; return float3(cos(a) * 1.3, t * 5.6 - 2.8, sin(a) * 1.3);
}
fragment float4 fs_sg_balls(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float page = floor(u.beat / 8.0), m = smoothstep(0.0, 1.5, u.beat - page * 8.0); int now_ = int(gmod(page, 4.0)), was = int(gmod(page + 3.0, 4.0));
    float ay = u.beat * PI / 12.0, ax = 0.5 * sin(u.beat * PI / 16.0) + 0.2;
    float3 ro = float3(0.0, 0.0, -7.4), rd = normalize(float3(uv, 2.1));
    float3 col = INK * (1.0 + 1.2 * step(0.5, fract((uv.x + uv.y * 0.5) * 8.0 - u.beat * 0.25))); if (uv.y < -0.66) { float dz = 1.0 / (-0.45 - uv.y); float2 fl = float2(uv.x * dz * 1.6, dz * 3.0 + u.beat * 0.5); col = (step(0.5, fract(fl.x)) != step(0.5, fract(fl.y)) ? PAPER * 0.28 : INK * 1.4) * clamp(1.7 - dz * 0.28, 0.2, 1.0); }
    float best = 1e5; float3 hitN = float3(0.0); int who = -1;
    for (int i = 0; i < 64; i++) {
        float3 p = mix(sgBall(i, was), sgBall(i, now_), m); p *= 1.0 + 0.13 * b.k + 0.10 * k.now(i % 3, u.st).y * k.wave(i % 3, u.st, float(i) / 16.0);
        p.xz = float2(cos(ay) * p.x - sin(ay) * p.z, sin(ay) * p.x + cos(ay) * p.z); p.yz = float2(cos(ax) * p.y - sin(ax) * p.z, sin(ax) * p.y + cos(ax) * p.z);
        float3 o = ro - p; float B = dot(o, rd), D = B * B - dot(o, o) + 0.16; if (D <= 0.0) continue;
        float t = -B - sqrt(D); if (t < best) { best = t; hitN = (o + rd * t) / 0.4; who = i; }
    }
    if (who < 0 && uv.y < -0.66) {
        for (int i = 0; i < 64; i += 2) {
            float3 p = mix(sgBall(i, was), sgBall(i, now_), m); p.xz = float2(cos(ay) * p.x - sin(ay) * p.z, sin(ay) * p.x + cos(ay) * p.z);
            float2 s = float2(p.x * 2.1 / 7.4, -0.82 + p.z * 0.035); col *= 1.0 - 0.22 * (1.0 - smoothstep(0.03, 0.09, length((uv - s) * float2(1.0, 2.6))));
        }
    }
    if (who >= 0) {
        float3 l = normalize(float3(-0.5, 0.6, -0.6)); float d = max(dot(hitN, l), 0.0), sp = pow(max(dot(reflect(rd, hitN), l), 0.0), 24.0);
        float3 base = who % 3 == 1 ? RED * 1.25 : PAPER * (who % 3 == 0 ? 0.85 : 0.35);
        col = base * (0.14 + 0.95 * floor(d * 4.0 + 0.6) / 4.0) + PAPER * step(0.45, sp) * 1.7; col *= clamp(1.6 - best * 0.09, 0.35, 1.0);
    }
    return epOut(col);
}

// 176. GUMMIWUERFEL - a rubber cube: every slice turns a moment after the one above it.
fragment float4 fs_sg_rubber(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float3 col = PAPER * 0.55 * (1.0 - 0.35 * dot(uv, uv) * 0.4); if (fract(uv.y * 11.0 + u.beat * 0.5) < 0.08) col *= 0.8;
    float3 ro = float3(0.0, 0.0, -6.0), rd = normalize(float3(uv, 2.4));
    float t = 3.0, hit = 0.0; float3 q = float3(0.0); float S = 1.25 + 0.14 * b.k;
    for (int i = 0; i < 90 && t < 10.0; i++) {
        float3 p = ro + rd * t; float lag = (p.y + 1.6) * 0.16;
        float a = (u.beat - lag) * PI / 6.0 + 1.1 * sin((u.beat - lag * 2.0) * PI / 4.0), c = 0.45 * sin((u.beat - lag) * PI / 8.0);
        p.yz = float2(cos(c) * p.y - sin(c) * p.z, sin(c) * p.y + cos(c) * p.z); p.xz = float2(cos(a) * p.x - sin(a) * p.z, sin(a) * p.x + cos(a) * p.z);
        float3 d3 = abs(p) - float3(S); float d = length(max(d3, float3(0.0))) + min(max(d3.x, max(d3.y, d3.z)), 0.0) - 0.05;
        if (d < 0.003) { hit = 1.0; q = p; break; } t += d * 0.55;
    }
    float2 sh = (uv - float2(0.25, -0.18)) / float2(1.0, 1.15); col *= 1.0 - 0.35 * smoothstep(0.75, 0.55, length(sh));
    if (hit > 0.5) {
        float3 a3 = abs(q); int face = a3.x > a3.y && a3.x > a3.z ? 0 : a3.y > a3.z ? 1 : 2;
        float2 f = face == 0 ? q.zy : face == 1 ? q.xz : q.xy; float edge = step(S - 0.09, max(abs(f.x), abs(f.y)));
        float chk = step(0.5, fract(f.x / S * 2.0)) != step(0.5, fract(f.y / S * 2.0)) ? 1.0 : 0.0;
        float3 base = face == 0 ? RED * 1.2 : face == 1 ? PAPER * 1.0 : INK * 2.6;
        base = mix(base, face == 2 ? RED * 0.75 : INK * 1.6, chk * 0.85);
        float ring = length(f) - S * 0.55 * k.now(face, u.st).y; base = mix(base, PAPER * 1.6, sfAA(abs(ring) - 0.035, 0.01) * step(0.05, k.now(face, u.st).y));
        col = mix(base * (face == 0 ? 0.8 : face == 1 ? 1.05 : 0.95), PAPER * 1.5, edge);
    }
    return epOut(col);
}

// 177. JULIAMENGE - the set, its constant walked round by the lead, its rings by the bass.
fragment float4 fs_sg_julia(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float th = u.beat * PI / 24.0 + 0.9 + 0.05 * gmod(b.note, 12.0) * exp(-b.lead * 3.0);
    float2 c = float2(0.7885 * cos(th), 0.7885 * sin(th)); float a = u.beat * PI / 48.0, zoom = 1.08 - 0.2 * sin(u.beat * PI / 32.0) - 0.06 * b.k;
    float2 z = float2(cos(a) * uv.x - sin(a) * uv.y, sin(a) * uv.x + cos(a) * uv.y) * zoom;
    float n = 0.0, trap = 1e5; const int N = 110;
    for (int i = 0; i < N; i++) { z = float2(z.x * z.x - z.y * z.y, 2.0 * z.x * z.y) + c; float m2 = dot(z, z); trap = min(trap, abs(sqrt(m2) - 0.45)); if (m2 > 64.0) break; n += 1.0; }
    float3 col;
    if (n >= float(N)) col = INK * 0.6 + RED * (1.6 + 1.8 * b.s) * exp(-trap * 26.0);
    else {
        float s = n - log2(max(log2(max(dot(z, z), 2.0)), 1.0)); float band = fract(s * 0.5 - u.beat * 0.5);
        col = s < 2.0 ? INK * 1.2 : band < 0.5 ? PAPER * min(0.12 + s * 0.05, 0.95) : INK * (1.0 + s * 0.06);
        if (band < 0.5 && gmod(floor(s * 0.5 - u.beat * 0.5), 4.0) < 1.0) col = RED * min(0.3 + s * 0.09, 1.5);
        col = mix(col, RED * 0.55 + PAPER * 0.12, smoothstep(14.0, 34.0, s));                  // bands finer than a pixel become one tone
        col += PAPER * 1.2 * exp(-trap * 40.0) * b.k;
    }
    return epOut(col);
}

// 178. BRENNGLAS - a wall of type, and a lens going over it that splits what it magnifies.
static float sgWall(float2 p, float beat) {
    float row = floor(p.y / 0.19), x = p.x / 0.03 + beat * (gmod(row, 2.0) < 1.0 ? 3.0 : -3.0) + row * 17.0;
    float cell = floor(x / 6.0); int ch = sfScroll(int(gmod(cell, 102.0))); float gy = (1.0 - fract(p.y / 0.19)) * 0.19 / 0.027;
    return sfGlyph(ch, int(floor(x - cell * 6.0)), int(floor(gy - 0.5)));
}
fragment float4 fs_sg_lens(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float2 c = float2(1.05 * sin(u.beat * PI / 8.0), 0.42 * sin(u.beat * PI / 5.0 + 1.0)); float R = 0.46 + 0.07 * b.k + 0.04 * k.now(2, u.st).y;
    float2 d = uv - c; float r = length(d) / R; float3 col;
    float2 warped = uv; float3 on;
    if (r < 1.0) {
        float bulge = 1.0 - 0.62 * sqrt(max(1.0 - r * r, 0.0));
        on = float3(sgWall(c + d * bulge * (1.0 - 0.05 * r), u.beat), sgWall(c + d * bulge, u.beat), sgWall(c + d * bulge * (1.0 + 0.05 * r), u.beat));
        col = mix(PAPER * 0.92, INK, on.y) + RED * 1.4 * max(on.x - on.y, 0.0) - INK * 0.5 * max(on.z - on.y, 0.0);
        col *= 1.0 - 0.45 * pow(r, 6.0); float2 g = d / R - float2(-0.45, 0.45); col += PAPER * 1.6 * exp(-dot(g, g) * 22.0);
    } else {
        float s = sgWall(warped, u.beat); col = mix(INK * 1.2, PAPER * 0.34, s); if (gmod(floor(uv.y / 0.19), 4.0) < 1.0) col = mix(INK * 1.2, RED * 0.8, s);
        col *= 1.0 - 0.6 * exp(-pow(length(uv - c - float2(0.09, -0.11)) / R, 6.0));
    }
    col = mix(col, RED * (1.2 + 2.0 * b.s), sfAA(abs(length(d) - R) - 0.018, 2.0 / u.res.y));
    return epOut(col);
}

// 179. GLUTNEST - three fires, one a voice, drawn in flat ink: each burns as high as its voice is loud.
fragment float4 fs_sg_fire(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float3 col = INK * 0.8;
    float t = u.st * 2.6; float2 p = float2(uv.x * 2.2, uv.y * 1.6 - t);
    float warp = vnoise2(p * 1.7) - 0.5, n = vnoise2(p + float2(warp, 0.0)) * 0.55 + vnoise2(p * 2.3 - float2(0.0, t * 0.7)) * 0.3 + vnoise2(p * 5.1) * 0.15;
    float heat = 0.0;
    for (int v = 0; v < 3; v++) {
        float fv = float(v), vol = 0.0; for (int j = 0; j < 4; j++) vol += k.now(v, u.st - 0.05 * float(j)).y * 0.25;
        float x = uv.x - (fv - 1.0) * 1.05 - warp * 0.35 * (uv.y + 1.0);
        float h = (uv.y + 1.0) / (0.45 + 1.35 * vol + 0.25 * b.k), w = 0.52 * (1.0 - 0.6 * clamp(h, 0.0, 1.0));
        heat = max(heat, (1.0 - h) * exp(-x * x / (w * w)) * 1.5 + (n - 0.5) * 1.5 * clamp(h, 0.2, 1.0));
    }
    if (heat > 0.12) col = RED * 0.5; if (heat > 0.32) col = RED * 1.5; if (heat > 0.62) col = PAPER * 0.75; if (heat > 0.92) col = PAPER * (1.6 + b.s);
    float2 g = float2(uv.x * 14.0 + 3.0 * sin(uv.y * 3.0 + u.st), uv.y * 9.0 - u.st * 7.0), id = floor(g); float h = hash21(id);
    if (h > 0.955 && heat < 0.12) col += RED * 2.4 * step(length(fract(g) - 0.5), 0.14) * (1.0 - smoothstep(-0.2, 1.0, uv.y)) * (0.4 + k.now(int(gmod(id.x, 3.0)), u.st).y);
    col = mix(col, INK * 0.3, step(uv.y, -0.86 + 0.05 * vnoise2(float2(uv.x * 7.0, 0.0))));
    return epOut(col);
}

// 180. QUECKSILBER - drops of quicksilver running together over a tiled floor, under a striped sky.
static float sgDrops(float3 p, thread const float4* c) {
    float d = 1e5; for (int i = 0; i < 6; i++) { float x = length(p - c[i].xyz) - c[i].w, h = clamp(0.5 + 0.5 * (x - d) / 0.55, 0.0, 1.0); d = mix(x, d, h) - 0.55 * h * (1.0 - h); }
    return d;
}
static float3 sgRoom(float3 ro, float3 rd, float beat, float kick) {
    if (rd.y < -0.02) { float t = (-2.0 - ro.y) / rd.y; float2 x = ro.xz + rd.xz * t; float chk = step(0.5, fract(x.x * 0.4)) != step(0.5, fract(x.y * 0.4 + beat * 0.25)) ? 1.0 : 0.0; return mix(mix(INK, PAPER * 0.5, chk), INK * 1.4, clamp(t / 28.0, 0.0, 1.0)); }
    float band = step(0.5, fract(rd.y * 5.0 - beat * 0.25)); float3 sky = mix(INK * 1.4, PAPER * (0.45 + 0.3 * kick), band * smoothstep(0.0, 0.25, rd.y));
    float a = atan2(rd.x, rd.z); if (abs(a - 1.9) < 0.22 && rd.y < 0.6) sky = RED * 1.7; if (abs(a + 1.3) < 0.1 && rd.y < 0.8) sky = PAPER * 1.8; return sky;
}
fragment float4 fs_sg_mercury(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float an = u.beat * PI / 24.0; float3 ro = float3(sin(an) * 5.8, 1.1, -cos(an) * 5.8), rd = camRay(uv, ro, float3(0.0), 0.0, 1.7);
    float4 c[6]; for (int i = 0; i < 6; i++) { float fi = float(i), vol = k.now(i % 3, u.st).y; c[i] = float4(2.1 * sin(u.beat * PI / 8.0 * (1.0 + 0.13 * fi) + fi * 1.9), 1.1 * sin(u.beat * PI / 6.0 + fi * 2.7), 2.1 * cos(u.beat * PI / 9.0 * (1.0 + 0.09 * fi) + fi), 0.60 + 0.45 * vol + (i < 2 ? 0.2 * b.k : 0.0)); }
    float3 col = sgRoom(ro, rd, u.beat, b.k) * 0.75; float t = 2.5; bool hit = false;
    for (int i = 0; i < 64 && t < 12.0; i++) { float d = sgDrops(ro + rd * t, c); if (d < 0.004) { hit = true; break; } t += d; }
    if (hit) {
        float3 x = ro + rd * t; const float e = 0.01;
        float3 n = normalize(float3(sgDrops(x + float3(e, 0.0, 0.0), c), sgDrops(x + float3(0.0, e, 0.0), c), sgDrops(x + float3(0.0, 0.0, e), c)) - sgDrops(x, c));
        float3 rr = reflect(rd, n); col = sgRoom(x, rr, u.beat, b.k) * 1.1 + PAPER * pow(max(dot(rr, normalize(float3(-0.4, 0.8, -0.3))), 0.0), 40.0) * 2.0;
        col = mix(col, INK * 0.4, pow(1.0 - max(dot(n, -rd), 0.0), 3.0) * 0.6);
    }
    return epOut(col);
}

// 181. STERNENTOR - through the gate: star streaks, longer with every kick, and rings that come at the beat.
fragment float4 fs_sg_warp(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float2 p = uv - float2(0.18 * sin(u.beat * PI / 12.0), 0.12 * sin(u.beat * PI / 9.0)); float r = max(length(p), 0.02), a = atan2(p.y, p.x) / TAU + 0.5;
    float3 col = INK * 0.4; float travel = u.st * 1.1 + 0.35 * (1.0 - b.k);
    for (int l = 0; l < 4; l++) {
        float fl = float(l), N = 90.0 + 50.0 * fl, lane = floor(a * N), h = hash21(float2(lane, fl)), f = abs(fract(a * N) - 0.5);
        float z = fract(0.22 / r + travel * (0.5 + 0.2 * fl) + h); float len = 0.06 + 0.28 * b.k + 0.1 * k.now(1, u.st).y;
        float s = step(z, len) * step(f, 0.16) * step(0.45, hash21(float2(lane, fl + 9.0)));
        col += (h > 0.82 ? RED * 2.0 : PAPER * (0.5 + h)) * s * smoothstep(0.03, 0.45, r);
    }
    for (int i = 0; i < 4; i++) {
        float age = fract(u.beat * 0.25 + float(i) * 0.25), R = 0.04 / max(1.0 - age, 0.02) - 0.02; int v = i % 3;
        float wr = R * (1.0 + 0.12 * k.wave(v, u.st, a * 6.0) * k.now(v, u.st).y);
        col = mix(col, i % 2 == 0 ? RED * 1.6 : PAPER * 1.2, sfAA(abs(r - wr) - 0.006 - 0.03 * age * age, 2.0 / u.res.y) * age);
    }
    col += PAPER * exp(-r * r * 60.0) * (0.25 + 1.4 * b.s);
    return epOut(col);
}

// 182. SPIEGELSEE - the name standing over dark water; every drum lets a drop fall.
static float sgSkyline(float2 p, float beat, float kick) {
    float cell = 0.06, gx = p.x / cell + 23.5, gy = (0.46 - p.y) / cell; if (gx < 0.0 || gx >= 47.0 || gy < 0.0 || gy >= 6.0) return 0.0;
    const int L[8] = {8, 5, 16, 20, 1, 12, 21, 24}; int n = int(gx / 6.0); float2 f = fract(float2(gx, gy)) - 0.5;
    return sfGlyph(L[n], int(gmod(gx, 6.0)), int(gy)) * step(max(abs(f.x), abs(f.y)), 0.43);
}
fragment float4 fs_sg_lake(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    bool water = uv.y < -0.02; float2 p = uv; float ripple = 0.0;
    if (water) {
        float depth = -0.02 - uv.y; float2 w = float2(uv.x, 0.0) / (depth + 0.18); w.y = 1.0 / (depth + 0.18);
        for (int i = max(b.drum - 16, 0); i < b.drum; i++) {
            float4 e = k.note(i); int rl = tkRole(e); if (rl != 1 && rl != 2 && rl != 7) continue; float age = u.st - e.x; if (age > 3.0) continue;
            float2 c = float2(hash21(float2(float(i), 3.0)) * 8.0 - 4.0, 1.4 + 3.6 * hash21(float2(float(i), 5.0))); float d = length(w - c) - age * 1.7;
            ripple += sin(d * 16.0) * exp(-d * d * 7.0) * exp(-age * 1.4) * (rl == 1 ? 1.3 : 0.8);
        }
        ripple += 0.35 * sin(w.y * 9.0 - u.st * 2.0 + sin(w.x * 3.0)) * depth;
        p = float2(uv.x + ripple * 0.035, -0.04 - uv.y + ripple * 0.05);
    }
    float3 col = mix(PAPER * 0.5, INK * 1.2, smoothstep(-0.05, 0.85, p.y));
    float2 m = p - float2(0.9, 0.70); if (length(m) < 0.19 + 0.02 * b.s) col = RED * 1.7;
    for (int v = 0; v < 3; v++) { float fv = float(v); float ridge = 0.02 + 0.13 * (2.0 - fv) * vnoise2(float2(p.x * (1.6 + fv) + u.st * 0.03 * (fv + 1.0), fv * 9.0)) + 0.09 * k.now(v, u.st).y * abs(k.wave(v, u.st, p.x * 0.9)); if (p.y < ridge) col = INK * (2.6 - fv) * 0.9 + PAPER * 0.05 * (2.0 - fv); }
    float lift = 0.02 * b.k, sh = sgSkyline(p - float2(0.014, lift - 0.016), u.beat, b.k); if (sh > 0.5) col *= 0.35;
    if (sgSkyline(p - float2(0.0, lift), u.beat, b.k) > 0.5) col = p.y - lift > 0.29 ? PAPER * 1.35 : p.y - lift > 0.20 ? PAPER * 0.8 : RED * 1.3;
    if (water) { col *= 0.62; col += PAPER * 0.45 * smoothstep(0.55, 1.2, ripple) + PAPER * 0.25 * sfAA(abs(uv.y + 0.02) - 0.004, 2.0 / u.res.y); }
    return epOut(col);
}

// 183. RADKURVEN - three drawing wheels. Each voice's pitch sets its gear, and the curve closes before your eyes.
fragment float4 fs_sg_spiro(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st); float px = 2.0 / u.res.y;
    float3 col = INK * 1.1; float2 g = abs(fract(uv * 8.0) - 0.5); col += PAPER * 0.035 * step(0.48, max(g.x, g.y));
    float scale = 1.0 + 0.06 * b.k;
    for (int v = 0; v < 3; v++) {
        float fv = float(v), vol = k.now(v, u.st).y, gear = 3.0 + floor(gmod(k.next(v, u.st).z, 5.0)) + fv;
        float R = (v == 0 ? 0.90 : v == 1 ? 0.64 : 0.40) * scale, depth = R * (0.18 + 0.16 * vol), spin = u.beat * PI / 16.0 * (v == 1 ? -1.0 : 1.0);
        float r = length(uv); if (r > R + depth + 0.04 || r < R - 3.0 * depth - 0.02) continue;
        float cover = 0.0; float2 prev = float2(0.0);
        for (int i = 0; i <= 120; i++) {
            float t = float(i) / 120.0 * TAU, rr = R - depth + depth * 2.0 * (0.5 + 0.5 * cos(t * gear)), an = t + spin + 0.45 * sin(t * gear) / gear * 2.0;
            float2 q = rr * float2(cos(an), sin(an));
            if (i > 0) { float2 d = q - prev, w = uv - prev; float h = clamp(dot(w, d) / max(dot(d, d), 1e-6), 0.0, 1.0); cover = max(cover, 1.0 - smoothstep(0.004, 0.004 + px * 1.4, length(w - d * h))); }
            prev = q;
        }
        float ang = fract((atan2(uv.y, uv.x) - spin) / TAU), pen = fract(u.beat * 0.25 + fv / 3.0), trail = fract(pen - ang);
        float3 ink = v == 1 ? RED * 1.5 : PAPER * (v == 0 ? 0.9 : 0.6);
        col = mix(col, ink * (0.45 + 1.6 * exp(-trail * 5.0) * (0.4 + vol)), cover);
        float tp = pen * TAU, rp = R - depth + depth * 2.0 * (0.5 + 0.5 * cos(tp * gear)), ap = tp + spin + 0.45 * sin(tp * gear) / gear * 2.0;
        float2 nib = rp * float2(cos(ap), sin(ap)), hub = (R - depth) * float2(cos(ap), sin(ap));
        col = mix(col, ink * 0.55, sfAA(abs(length(uv - hub) - depth) - 0.002, px));
        float h = clamp(dot(uv - hub, nib - hub) / max(dot(nib - hub, nib - hub), 1e-6), 0.0, 1.0); col = mix(col, ink * 0.55, sfAA(length(uv - hub - (nib - hub) * h) - 0.002, px));
        col = mix(col, PAPER * 1.8, sfAA(length(uv - nib) - 0.018 - 0.014 * vol, px));
    }
    col = mix(col, RED * (1.2 + 2.0 * b.s), sfAA(length(uv) - 0.04 - 0.07 * b.s, px));
    return epOut(col);
}

// 184. SCHWAMM - flying into the sponge of holes, lit by the kick from inside.
static float sgSponge(float3 p) {
    p = fract(p / 4.0) * 4.0 - 2.0; float3 a = abs(p) - float3(2.0); float d = max(a.x, max(a.y, a.z)), s = 0.5;
    for (int i = 0; i < 4; i++) {
        float3 m = fract(p * s / 2.0) * 2.0 - 1.0; s *= 3.0; float3 r = abs(1.0 - 3.0 * abs(m));
        float c = (min(max(r.x, r.y), min(max(r.y, r.z), max(r.z, r.x))) - 1.0) / (s * 2.0); d = max(d, c);
    }
    return d;
}
fragment float4 fs_sg_sponge(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float z = u.beat * 0.5;
    float3 ro = float3(2.0 + 0.12 * sin(z * 0.7), 2.0 + 0.12 * cos(z * 0.9), z), rd = camRay(uv, ro, ro + float3(0.25 * sin(u.beat * PI / 16.0), 0.25 * cos(u.beat * PI / 12.0), 1.0), u.beat * PI / 24.0, 1.0);
    float t = 0.02, steps = 0.0; bool hit = false;
    for (int i = 0; i < 80 && t < 24.0; i++) { float d = sgSponge(ro + rd * t); if (d < 0.0012 * t + 0.0005) { hit = true; break; } t += d; steps += 1.0; }
    float3 col = INK * 0.5;
    if (hit) {
        float3 x = ro + rd * t; const float e = 0.003;
        float3 n = normalize(float3(sgSponge(x + float3(e, 0.0, 0.0)), sgSponge(x + float3(0.0, e, 0.0)), sgSponge(x + float3(0.0, 0.0, e))) - sgSponge(x));
        float ao = clamp(1.0 - steps / 70.0, 0.1, 1.0), lit = 0.35 + 0.45 * abs(n.x) + 0.25 * max(n.y, 0.0);
        col = PAPER * lit * ao; float wave = exp(-pow(t - b.kick * 14.0, 2.0) * 0.7) * exp(-b.kick * 2.0);
        if (abs(n.y) > 0.7) col = mix(col, RED * 1.3 * ao, step(0.5, fract(x.z * 0.75)));
        col += RED * 1.1 * wave + PAPER * 0.7 * b.s * step(0.9, fract(x.z - u.beat));
        col = mix(INK * 0.5, col, exp(-t * 0.11));
    }
    return epOut(col);
}
