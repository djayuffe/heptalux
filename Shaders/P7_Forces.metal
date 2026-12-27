// 112. SPILLWAY - a wall across a valley and nine gates in it. Water leaves a gate at one speed and falls on its own
// parabola; how far it has come is only the time since the gate was opened.
struct DamScene {
    float beat; constant float4* hist;
    // where the water of gate k is: seconds since its front left, and since its tail did (both in beats)
    float2 gate(float k) const {
        if (beat > 48.0 + 0.5 * (k + 4.0)) return float2(beat - 48.0 - 0.5 * (k + 4.0), -1.0);
        float w = 8.0, o = gmod(k * 3.0 + 12.0, 8.0), f = gmod(beat - o, w); return beat < o ? float2(-1.0) : float2(f, f - 5.0);
    }
    float map(float3 p) const {
        float r = length(p.xz), a = atan2(p.x, p.z), s = 62.0 - r, y = p.y, lean = 0.10 * max(38.0 - y, 0.0);          // s: out from the wall, towards us
        float wall = max(s - lean, y - 40.0) * 0.97; wall = max(-(s - lean) * 0.0 + wall, -60.0);
        float d = min(wall, max(abs(s + 1.0) - 2.2, abs(y - 41.0) - 0.5));                                              // the crest road
        float pa = a - 0.0405 * floor(a / 0.0405 + 0.5); d = min(d, max(max(abs(pa) * r - 0.16, abs(s - 0.95) - 0.16), abs(y - 42.0) - 0.8)); d = min(d, max(abs(s - 0.95) - 0.12, abs(y - 42.7) - 0.12));
        float g = clamp(floor(a / 0.1625 + 0.5), -4.0, 4.0), q = (a - 0.1625 * g) * r;                                 // gate houses
        d = min(d, hzBox(float3(q, y - 31.6, s - lean - 1.2), float3(3.0, 0.5, 2.6), 0.1)); d = min(d, hzBox(float3(abs(q) - 2.7, y - 27.6, s - lean - 1.0), float3(0.42, 4.2, 2.4), 0.05));
        float rib = a - 0.1625 * (floor(a / 0.1625) + 0.5); d = min(d, max(abs(rib) * r - 0.85, max(s - lean - 1.3 - 0.05 * (40.0 - y), y - 40.0)));
        d = max(d, -hzBox(float3(q, y - 27.0, s - lean), float3(2.0, 2.4, 3.0), 0.1));
        return min(d, y + 0.5);
    }
    float water(float3 p) const {                                                                                      // the nine jets
        float r = length(p.xz), a = atan2(p.x, p.z), g = clamp(floor(a / 0.1625 + 0.5), -4.0, 4.0), q = (a - 0.1625 * g) * r, s = 62.0 - r - 1.0; float2 w = gate(g);
        if (w.x < 0.0) return max(6.0, abs(q) - 6.0);
        float v = 7.0, z = clamp(s, 0.0, 40.0), x = z / v, py = 26.4 - 3.0 * x * x, sl = 6.0 * x / v, wd = 1.75 + 0.55 * x, th = 0.75 + 0.28 * x;
        float bd = max(max(abs(q) - wd, abs(p.y - py) / sqrt(1.0 + sl * sl) - th * 1.4), max(s - v * w.x * 1.02, v * w.y - s)); if (bd > 0.9) return bd;
        float n = vnoise(float3(q * 1.6, (x - beat * 1.0) * 7.0, g * 7.0)); th *= 0.55 + 0.85 * n;
        float d = length(max(float2(abs(q) - wd + 0.7 * n, abs(p.y - py) / sqrt(1.0 + sl * sl) - th), float2(0.0)));
        d = max(d, max(s - v * w.x * 1.02, v * w.y - s)); d = max(d, -s - 2.0);
        return d;
    }
};
struct DamWater { DamScene s; float map(float3 p) const { return s.water(p); } };
fragment float4 fs_spillway(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    DamScene s; s.beat = u.beat; s.hist = hist; DamWater w; w.s = s;
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-24.0 + 0.8 * b, 9.0, -4.0) : cut < 1.5 ? float3(33.0, 24.0 - 0.6 * b, 22.0) : float3(-3.0 + 0.4 * b, 3.0, 20.0), ta = cut < 0.5 ? float3(0.0, 20.0, 62.0) : cut < 1.5 ? float3(-6.0, 15.0, 56.0) : float3(1.0, 27.0, 62.0);
    ro += float3(8.0 * u.mouse.x, 5.0 * max(u.mouse.y, -0.3), 0.0); ta.y += 0.12 * u.kick;
    float3 rd = camRay(uv, ro, ta, 0.0, 1.12), l = normalize(float3(-0.62, 0.66, -0.34)), sky = clSky(rd.y, 1.1), col = sky;
    float t = hzMarch(s, ro, rd, 0.2, 150.0, 66, 0.95), tw = hzMarch(w, ro, rd, 1.0, t > 0.0 ? t + 1.0 : 120.0, 40, 0.80);
    float mist = 0.0; for (int k = -4; k <= 4; k++) { float2 g = s.gate(float(k)); float on = g.x < 0.0 ? 0.0 : smoothstep(2.8, 4.0, g.x) * (1.0 - smoothstep(2.8, 5.5, g.y)), a = 0.1625 * float(k); float3 c = float3(sin(a), 0.0, cos(a)) * 40.5; c.y = 1.5; float3 o = c - ro; float bb = dot(o, rd), d2 = dot(o, o) - bb * bb; if (on > 0.0 && d2 < 170.0 && bb > 0.0 && (t < 0.0 || bb < t + 9.0)) mist += on * 0.75 * exp(-d2 / 42.0) * (0.45 + 1.1 * vnoise((ro + rd * bb) * 0.25 + float3(0.0, -0.8 * u.beat, float(k)))); }
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.02 + 0.0004 * t); float r = length(x.xz), a = atan2(x.x, x.z), sh = hzShadow(s, x + n * 0.06, l, 0.15, 26.0, 11, 12.0), ao = hzOcc(s, x, n, 0.9);
        if (x.y < -0.42) {                                                                               // the basin
            float2 q = x.xz; float3 m = normalize(float3(0.16 * (vnoise2(q * 0.8 + u.beat * 0.6) - 0.5), 1.0, 0.16 * (vnoise2(q.yx * 0.8 - u.beat * 0.6) - 0.5))), rr = reflect(rd, m); rr.y = abs(rr.y) + 0.01; float fr = 0.03 + 0.97 * pow(1.0 - max(dot(m, -rd), 0.0), 5.0);
            float c2 = dot(rr.xz, rr.xz), bq = dot(x.xz, rr.xz), tq = (-bq + sqrt(max(bq * bq - c2 * (r * r - 3600.0), 0.0))) / max(c2, 1e-5), hy = x.y + rr.y * tq; float3 im = hy < 40.0 && r < 60.0 ? float3(0.36, 0.352, 0.33) * (0.75 + 0.25 * step(0.5, fract(hy / 2.4))) : clSky(rr.y, 1.0);
            col = float3(0.018, 0.018, 0.0175) + im * fr; float foam = 0.0; for (int k = -4; k <= 4; k++) { float2 g = s.gate(float(k)); if (g.x < 2.9) continue; float ak = 0.1625 * float(k), d = length(x.xz - float2(sin(ak), cos(ak)) * 40.5), wv = (g.x - 2.9) * 5.0; foam += exp(-d * 0.16) * (1.0 - smoothstep(3.0, 6.0, g.y)) * 1.3 + 0.35 * exp(-pow((d - wv) * 0.7, 2.0)) * exp(-wv * 0.06); }
            col = mix(col, float3(0.66, 0.645, 0.60), clamp(foam * (0.35 + 1.3 * epFbm(q * 0.7 + float2(0.0, u.beat * 0.8))), 0.0, 1.0));
        } else {
            float2 g = float2(a * 62.0 / 5.0, x.y / 2.4); float3 base = float3(0.40, 0.39, 0.365) * (0.88 + 0.18 * hash21(floor(g))) * (1.0 - 0.30 * smoothstep(0.475, 0.490, max(abs(fract(g.x) - 0.5), abs(fract(g.y) - 0.5))));
            float gk = clamp(floor(a / 0.1625 + 0.5), -4.0, 4.0), q = (a - 0.1625 * gk) * 62.0; if (abs(q) < 2.3 && x.y > 24.0 && x.y < 29.6 && 62.0 - r < 1.6) base = RED * 1.1;                              // the gates
            if (x.y < 24.2) base *= 1.0 - 0.55 * smoothstep(0.35, 0.75, vnoise2(float2(a * 90.0, x.y * 0.10))) * smoothstep(3.6, 1.2, abs(q)) ; base *= 0.65 + 0.35 * smoothstep(-0.5, 9.0, x.y);
            if (x.y > 40.0) base *= 0.85; col = clLit(base, n, l, sh, ao, 0.95);
        }
        col = mix(sky, col, exp(-pow(t * 0.0088, 2.2)));
    }
    if (tw > 0.0 && (t < 0.0 || tw < t)) {
        float3 x = ro + rd * tw, n = hzNormal(w, x, 0.12); float s1 = 61.0 - length(x.xz), a = atan2(x.x, x.z), st = vnoise(float3(a * 170.0, (s1 / 7.0 - u.beat) * 5.0, x.y * 0.12)); float3 c = clLit(float3(0.80, 0.785, 0.745) * (0.55 + 0.62 * st), n, l, 1.0, 0.95, 0.72) + 0.06; col = mix(mix(sky, c, exp(-pow(tw * 0.0088, 2.2))), col, 0.16 * (1.0 - st));
    }
    col = mix(col, float3(0.70, 0.685, 0.64), 1.0 - exp(-mist * 1.1));
    for (int i = 0; i < 7; i++) {                                                                        // visitors on the crest
        float a = -0.55 + 0.17 * float(i) + 0.03 * hash11(float(i)), h = 1.9; float3 c = float3(sin(a) * 61.4, 41.5, cos(a) * 61.4), o = c - ro; float z = dot(o, rd); float3 q = ro + rd * z - c; float dx = dot(q.xz, normalize(float2(rd.z, -rd.x))), px = 0.0014 * z; if (z > 0.0) col = mix(col, INK * 1.6, smoothstep(px, -px, clMan(float3(dx, q.y, 0.0), h)));
    }
    return epOut(col);
}

// 113. COOLING TOWERS - ten of them, hyperboloids, straight lines pretending to be curves. On the first beat of a bar
// one goes: it kneels, turns a little, and is replaced by its own dust.
struct TowerScene {
    float beat;
    float2 at(float k) const { float r = floor(k * 0.5); return float2(k - 2.0 * r < 0.5 ? -17.0 - 2.0 * r : 21.0 + 3.0 * r, 14.0 + 41.0 * r); }
    float gone(float k) const { float o = k < 0.5 ? 4.0 : gmod(k * 7.0, 10.0); return beat - 12.0 - 4.0 * o; }       // beats since the charge
    float drop(float k) const { float g = max(gone(k), 0.0); return min(4.6 * g * g, 60.0); }
    float one(float3 p, float k) const {
        float2 c = at(k); float dr = drop(k), g = clamp(gone(k), 0.0, 4.0); if (dr > 58.0) return 40.0;
        p.xz -= c; p.y += dr; p.x -= 0.028 * g * p.y * (hash11(k + 2.0) > 0.5 ? 1.0 : -1.0); p.xz = rot2(0.09 * g * g * p.y / 46.0) * p.xz;
        float y = p.y - 34.0, R = 8.6 * sqrt(1.0 + y * y * 0.00125), r = length(p.xz), buck = g > 0.0 ? 0.5 * g * (vnoise(float3(p.xz * 0.35, p.y * 0.25)) - 0.4) : 0.0;
        float sh = max(abs(r - R + buck) - 0.32, max(p.y - 47.0, 4.4 - p.y)) * 0.88;
        float a = atan2(p.x, p.z) * 22.0 / TAU, f = abs(fract(a) - 0.5), leg = max(abs(abs(fract(a) - 0.5) - 0.5 * clamp(p.y / 4.6, 0.0, 1.0)) * TAU / 22.0 * r - 0.26, max(abs(r - R) - 0.30, p.y - 4.6)); (void)f;
        return max(min(sh, leg * 0.8), -(p.y - dr) );
    }
    float map(float3 p) const {
        float d = p.y; float r = clamp(floor((p.z - 14.0) / 41.0 + 0.5), 0.0, 4.0);
        float side = p.x < 2.0 + 0.5 * r ? 0.0 : 1.0; float k = 2.0 * r + side; float2 c = at(k); float bd = length(p.xz - c) - 17.0;
        float o = length(p.xz - at(2.0 * r + 1.0 - side)) - 17.0, m = min(o, 8.0);                                    // room to the ones not tested
        if (bd > 3.0) d = min(d, bd); else d = min(d, one(p, k));
        return min(d, max(m, 1.0));
    }
};
fragment float4 fs_towers(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    TowerScene s; s.beat = u.beat;
    float cut = gmod(floor((u.beat + 4.0) / 16.0), 3.0); float3 ro = cut < 0.5 ? float3(2.0 + 0.05 * u.beat, 8.0, -42.0) : cut < 1.5 ? float3(-60.0, 30.0 + 0.1 * u.beat, -30.0) : float3(4.0, 3.4, -24.0), ta = cut < 0.5 ? float3(3.0, 19.0, 40.0) : cut < 1.5 ? float3(6.0, 12.0, 64.0) : float3(3.0, 25.0, 40.0);
    float rum = 0.0; for (int k = 0; k < 10; k++) { float g = s.gone(float(k)); if (g > 0.0) rum += exp(-g * 1.1); }
    ro.xy += 0.10 * rum * float2(sin(u.beat * 41.0), sin(u.beat * 53.0)) + float2(10.0, 6.0) * float2(u.mouse.x, max(u.mouse.y, -0.3));
    float3 rd = camRay(uv, ro, ta, 0.0, 1.1), l = normalize(float3(-0.74, 0.42, -0.30)), sky = clSky(rd.y, 1.1), col = sky; sky *= 0.86 + 0.28 * epFbm(float2(rd.x, rd.y * 3.5) * 2.6 + 0.01 * u.beat); col = sky;
    float t = hzMarch(s, ro, rd, 0.5, 260.0, 88, 0.93); if (t < 0.0 && rd.y < -0.002) t = min(-ro.y / rd.y, 700.0);
    if (t > 0.0) {
        float3 x = ro + rd * t; bool fl = x.y < 0.03 + 0.0015 * t; float3 n = fl ? float3(0.0, 1.0, 0.0) : hzNormal(s, x, 0.05); float sh = ffShadow(s, x + n * 0.15, l, 0.4, 130.0, 26, 10.0), ao = fl ? 1.0 : hzOcc(s, x, n, 1.6); float3 base;
        if (fl) { base = float3(0.25, 0.243, 0.225) * (0.7 + 0.6 * epFbm(x.xz * 0.14)); base *= 1.0 - 0.35 * smoothstep(0.42, 0.47, abs(fract(x.x / 7.0) - 0.5)) * exp(-t * 0.012); }
        else { float r = clamp(floor((x.z - 14.0) / 41.0 + 0.5), 0.0, 4.0), k = 2.0 * r + (x.x < 2.0 + 0.5 * r ? 0.0 : 1.0), dr = s.drop(k), y = x.y + dr; float2 q = x.xz - s.at(k); float a = atan2(q.x, q.y);
            base = float3(0.47, 0.458, 0.425) * (0.94 + 0.07 * sin(a * 90.0)) * (1.0 - 0.30 * smoothstep(0.42, 0.90, vnoise2(float2(a * 9.0, y * 0.05)))) * (1.0 - 0.16 * smoothstep(0.46, 0.48, abs(fract(y / 3.1) - 0.5)));
            if (y > 42.6 && y < 46.0) base = RED * 1.15; float g = s.gone(k); if (g < 0.0 && g > -4.0 && y < 7.0 && y > 5.2) base = mix(base, RED * 3.0, step(0.5, fract(u.beat * 2.0)));       // the charges blink for a bar
        }
        col = clLit(base, n, l, sh, ao, 0.95); col = mix(sky, col, exp(-pow(t * 0.0046, 2.3)));
    }
    float T = 1.0; float3 add = float3(0.0); float tt = t > 0.0 ? t : 400.0;                             // dust: a ring that rolls outwards and up
    for (int k = 0; k < 10; k++) {
        float g = s.gone(float(k)); if (g < 0.0 || g > 16.0) continue; float2 c = s.at(float(k)); float R = 13.0 + 15.0 * (1.0 - exp(-g * 0.38)), H = 9.0 + 24.0 * (1.0 - exp(-g * 0.55)), dn = exp(-g * 0.16) * smoothstep(0.0, 0.6, g);
        float3 e = float3(R, H, R), o = (ro - float3(c.x, 0.0, c.y)) / e, d = rd / e; float A = dot(d, d), B = dot(o, d), C = dot(o, o) - 1.0, h = B * B - A * C; if (h <= 0.0) continue; h = sqrt(h); float t0 = max((-B - h) / A, 0.0), t1 = min((-B + h) / A, tt); if (t1 <= t0) continue;
        float dt = (t1 - t0) / 9.0, j = hash21(in.uv * u.res + float(k) + fract(u.time) * 7.0); float2 near0 = ro.xz + rd.xz * t0; (void)near0;
        for (int i = 0; i < 9; i++) {
            float3 x = ro + rd * (t0 + (float(i) + j) * dt), q = (x - float3(c.x, 0.0, c.y)) / e; float rr = 1.0 - dot(q, q), nz = 0.62 * vnoise(x * 0.16 + float3(0.0, -0.9 * g, float(k) * 7.0)) + 0.30 * vnoise(x * 0.41 + float3(0.0, -1.3 * g, 0.0)) + 0.12 * vnoise(x * 1.05);
            float den = smoothstep(0.0, 0.30, rr * 1.1 + nz - 0.62) * dn * 0.17, li = clamp(0.35 + 0.65 * dot(normalize(q + float3(1e-4)), l) + 0.9 * (nz - 0.45), 0.08, 1.3); float al = 1.0 - exp(-den * dt); add += T * al * mix(float3(0.17, 0.165, 0.155), float3(0.82, 0.795, 0.735), li); T *= 1.0 - al; if (T < 0.02) break;
        }
    }
    col = col * T + add * exp(-0.0);
    if (cut < 0.5 || cut > 1.5) {                                                                        // the people who came to see
        float x = uv.x * 9.0, id = floor(x), h = hash11(id * 1.3 + cut), up = 0.05 * ago(hist, 0.05 * abs(id)).x; float2 q = float2(x - id - 0.5 + 0.3 * (h - 0.5), (uv.y + 1.03 - up) * 9.0) / 2.6; float d = clMan(float3(q, 0.0), 0.80 + 0.2 * h), px = 2.0 * 9.0 / 2.6 / u.res.y;
        col = mix(col, INK * 1.4, smoothstep(px, -px, d));
    }
    return epOut(col);
}

// 114. SPINE - something very long died here and has not stopped. The ribs hang from a curve that keeps swimming, and
// the kick goes down it from the skull, vertebra by vertebra.
struct SpineScene {
    float beat; constant float4* hist;
    float2 axis(float z) const { return float2(6.0 * sin(z * 0.055 - beat * PI / 16.0) + 2.0 * sin(z * 0.12 + 1.0), 9.6 + 2.6 * sin(z * 0.073 - beat * PI / 8.0)); }
    float map(float3 p) const {
        float2 c = axis(p.z); float3 q = float3(p.xy - c, p.z); float r = length(q.xy); float ground = p.y + 0.9 * sin(p.x * 0.11 + 1.0) * sin(p.z * 0.07);
        if (r > 11.0) return min(ground, r - 9.2) * 0.9;
        float w = 2.6, id = floor(q.z / w), f = q.z - (id + 0.5) * w, k = ago(hist, 0.55 + 0.022 * (id + 40.0 - floor((beat * 1.6) / w))).x, S = 1.0 + 0.10 * k;
        float2 e = q.xy - float2(0.0, 5.2);                                                              // vertebra
        float body = length(float3(e * float2(1.0, 1.15), f * 0.80)) - 1.02; body = max(body, abs(f) - 1.12); body = ffMin(body, ffCone(float3(abs(e.x), e.y, f), float3(0.5, 0.2, 0.0), float3(2.3, 0.8, -0.5), 0.42, 0.16), 0.4);
        body = ffMin(body, ffCone(float3(abs(e.x) * 1.8, e.y, f), float3(0.0, 0.7, 0.0), float3(0.0, 2.9 + 0.5 * k, -1.0), 0.45, 0.20), 0.45);
        float2 v = q.xy / S; float ax = abs(v.x), a = atan2(ax, v.y + 0.3), el = length(float2(ax / 0.88, v.y)) , z = f + 0.35 - 0.9 * a * 0.62 + 0.25 * a * a * 0.4, th = 0.34 * (1.0 - 0.52 * smoothstep(0.6, 2.75, a));
        float z2 = z - w * floor(z / w + 0.5); float rib = length(float2(el - 5.2, z2 * 0.92)) - th; if (a > 2.66) { float2 tip = float2(sin(2.66), cos(2.66)) * 5.2; rib = length(float3(ax / 0.88 - tip.x, v.y - tip.y, z2)) - th * 0.8; }
        return min(ground, min(body, rib * 0.86)) * 0.88;
    }
};
fragment float4 fs_spine(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    SpineScene s; s.beat = u.beat; s.hist = hist; float cut = gmod(floor(u.beat / 16.0), 3.0), z = u.beat * 1.6; float3 ro, ta; float2 c0 = s.axis(z), c1 = s.axis(z + 14.0);
    if (cut < 0.5) { ro = float3(c0 + float2(1.0 * sin(u.beat * PI / 16.0), -0.8), z); ta = float3(c1 + float2(0.0, 0.2), z + 14.0); }
    else if (cut < 1.5) { ro = float3(c0.x - 27.0, 4.2, z - 12.0); ta = float3(c1.x * 0.6, 9.0, z + 14.0); }
    else { ro = float3(c0.x + 7.5, 1.6, z - 4.0); ta = float3(c1.x - 2.0, 12.5, z + 9.0); }
    float3 l = normalize(float3(0.42, 0.72, 0.30)), rd = camRay(uv, ro, ta + float3(5.0 * u.mouse, 0.0), cut < 0.5 ? 0.12 * sin(u.beat * PI / 16.0) : 0.0, cut < 0.5 ? 0.85 : 1.1), sky = mix(float3(0.17, 0.166, 0.155), float3(0.018, 0.018, 0.0185), smoothstep(-0.05, 0.55, rd.y)), col = sky;
    float3 mm = normalize(float3(0.36, 0.40, 1.0)); float2 md = float2(dot(rd, normalize(float3(1.0, 0.0, -0.36))), dot(rd, normalize(cross(mm, float3(1.0, 0.0, -0.36))))); if (dot(rd, mm) > 0.0) { float px = 1.6 / u.res.y, d = length(md); col = mix(col, float3(0.80, 0.77, 0.70) * (0.72 + 0.42 * epFbm(md * 11.0)), smoothstep(px, -px, d - 0.13)); }
    float t = hzMarch(s, ro, rd, 0.1, 120.0, 92, 0.92); if (t < 0.0 && rd.y < -0.01) t = -ro.y / rd.y;
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.012 + 0.0007 * t); float2 c = s.axis(x.z); float r = length(x.xy - c); bool sand = x.y < 1.1 && r > 5.9; float sh = hzShadow(s, x + n * 0.05, l, 0.12, 30.0, 24, 13.0), ao = hzOcc(s, x, n, 0.55); float3 base;
        if (sand) { float w = sin(x.z * 2.6 + 1.6 * vnoise2(x.xz * 0.5) * 3.0 + 0.5 * x.x); n = normalize(n + float3(0.0, 0.0, 0.11 * w * exp(-t * 0.03))); base = float3(0.36, 0.348, 0.318) * (0.86 + 0.20 * vnoise2(x.xz * 3.0)); }
        else { base = float3(0.70, 0.672, 0.60) * (0.74 + 0.34 * vnoise(x * float3(2.2, 2.2, 5.0))) * (1.0 - 0.40 * smoothstep(0.60, 0.72, vnoise(x * 1.1 + 9.0))); }
        col = clLit(base, n, l, sh, ao, 0.82) * float3(1.0, 0.995, 0.98); col = mix(sky, col, exp(-pow(t * 0.0165, 1.9)));
    }
    return epOut(col);
}
