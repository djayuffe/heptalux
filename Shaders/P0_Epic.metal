// Shared by the ten monumental scenes (62-71). They reuse the march, normal and shadow of N0_House.metal.
static float4 epOut(float3 c) { return float4(max(c, float3(0.0)), 1.0); }
static float epFbm(float2 p) { float a = 0.5, s = 0.0; for (int i = 0; i < 4; i++) { s += a * vnoise2(p); p = float2(1.6 * p.x + 1.2 * p.y, -1.2 * p.x + 1.6 * p.y) + 7.3; a *= 0.5; } return s; }
static float epLancet(float2 p, float w, float spring) {                       // pointed arch of two arcs, open downwards
    float a = abs(p.x);
    return p.y > spring ? length(float2(a + w, p.y - spring)) - 2.0 * w : a - w;
}

// 62. NAVE - a cathedral with no far wall. Every bay is a pipe of the organ: its window lights when the chord reaches
// it, and the shafts in the air and the colours on the floor are the same window, projected along the sun.
constant float3 NV_SUN = float3(0.78, 0.55, 0.30);
struct NaveScene {
    float map(float3 p) const {
        float q = p.z - 6.0 * floor(p.z / 6.0) - 3.0, a = abs(p.x), e = abs(q) - 3.0;
        float low = epLancet(float2(q, p.y), 2.05, 4.2), win = max(epLancet(float2(q, p.y), 1.25, 11.0), 8.6 - p.y);
        float wall = max(abs(a - 5.5) - 0.5, -low);
        wall = max(wall, -max(win, a - 5.45));
        float2 c = float2(a - 5.0, e);
        c = abs(c); if (c.y > c.x) c = c.yx;
        float col = min(length(c) - 0.42, length(c - float2(0.42, 0.0)) - 0.17);        // clustered shafts
        col = min(col, max(length(c) - 0.95, abs(p.y - 0.35) - 0.35));                   // base
        col = min(col, max(length(c) - 0.80 - 0.25 * smoothstep(3.6, 4.2, p.y), abs(p.y - 3.95) - 0.22));
        float vault = p.y > 12.0 ? 10.0 - length(float2(a + 5.0, p.y - 12.0)) : 5.0 - a + 5.0;
        float rib = max(vault - 0.42, abs(abs(e) - 0.0) - 0.24);
        vault = min(p.y > 12.0 ? vault : 9.0, p.y > 12.0 ? rib : 9.0);
        return min(min(wall, col), min(vault, min(p.y, 10.5 - a)));
    }
    // light of the glass at height y, along z: colour and mask
    float3 glass(float2 zy, constant float4* hist, float z0) const {
        float bay = floor(zy.x / 6.0), q = zy.x - 6.0 * bay - 3.0;
        float m = smoothstep(0.03, -0.03, max(epLancet(float2(q, zy.y), 1.12, 11.0), 8.75 - zy.y));
        if (m <= 0.0) return float3(0.0);
        float2 g = float2(q * 2.7, zy.y * 1.9);
        g.x += 0.5 * gmod(floor(g.y), 2.0);
        float2 c = floor(g), f = abs(fract(g) - 0.5);
        float lead = smoothstep(0.49, 0.43, max(f.x, f.y)), h = hash21(c + bay * 3.7);
        float3 k = h < 0.34 ? float3(0.80, 0.030, 0.012) : h < 0.52 ? float3(0.035, 0.070, 0.26) : h < 0.80 ? float3(0.80, 0.70, 0.52) : float3(0.30, 0.29, 0.27);
        float rose = length(float2(q, zy.y - 11.35));
        k = mix(k, float3(0.95, 0.88, 0.74), smoothstep(0.42, 0.36, rose));
        float4 a = ago(hist, abs(zy.x - z0) * 0.030);
        return k * m * lead * (0.42 + 1.7 * a.x + 0.8 * a.z);
    }
};
fragment float4 fs_nave(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    NaveScene s;
    float z = 1.5 * u.beat, cut = gmod(floor(u.beat / 16.0), 2.0), sw = u.beat * TAU / 32.0;
    float3 ro = float3(1.5 * sin(sw), cut < 0.5 ? 1.7 + 0.03 * u.beat : 7.5 + 2.0 * sin(sw), z);
    float3 rd = camRay(uv, ro, ro + float3(-1.6 * sin(sw + 0.4) + 3.0 * u.mouse.x, (cut < 0.5 ? 2.4 : 0.3) + 3.0 * u.mouse.y, 7.0), 0.05 * sin(sw * 2.0), 1.05);
    float t = hzMarch(s, ro, rd, 0.05, 120.0, 72, 0.95), far = t > 0.0 ? t : 120.0;
    float3 col = float3(0.0), haze = float3(0.050, 0.049, 0.046);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.004 + 0.001 * t);
        float ao = hzOcc(s, x, n, 0.5);
        float3 stone = float3(0.40, 0.35, 0.29) * (0.80 + 0.30 * vnoise(x * float3(1.5, 3.0, 1.5)));
        bool fl = x.y < 0.02 + 0.001 * t;
        if (fl) { float2 g = floor(x.xz / 1.0); float2 q = abs(fract(x.xz) - 0.5); stone = float3(0.24, 0.232, 0.215) * (0.85 + 0.25 * hash21(g)) * (1.0 - 0.5 * smoothstep(0.475, 0.49, max(q.x, q.y))); }
        else { float2 b = float2(abs(n.x) > 0.5 ? x.z : x.x, x.y * 1.6); b.x += 0.5 * gmod(floor(b.y), 2.0); float2 f = abs(fract(b) - 0.5); stone *= 1.0 - 0.28 * smoothstep(0.46, 0.49, max(f.x * 1.0, f.y)); }
        col = stone * (float3(0.10, 0.10, 0.10) * (0.6 + 0.4 * n.y) + float3(0.30, 0.17, 0.08) * exp(-x.y * 0.30)) * ao;
        float tw = (5.45 - x.x) / NV_SUN.x;                                          // where does this point see the window?
        if (x.x < 5.3 && x.y < 11.5) col += stone * 6.5 * s.glass(float2(x.z + NV_SUN.z * tw, x.y + NV_SUN.y * tw), hist, z) * max(dot(n, normalize(NV_SUN)), 0.0);
        if (abs(x.x) > 5.38 && x.y > 8.6) col = s.glass(x.zy, hist, z) * 2.6;
        if (fl) {                                                                    // polished: the glass opposite shows in it
            float3 r = float3(rd.x, -rd.y, rd.z);
            float tr = (sign(r.x) * 5.45 - x.x) / (abs(r.x) > 1e-3 ? r.x : 1e-3);
            float3 y = x + r * tr;
            if (tr > 0.0 && tr < 60.0) col += s.glass(y.zy, hist, z) * (0.10 + 0.9 * pow(1.0 - r.y, 5.0));
        }
    }
    float3 air = float3(0.0);                                                        // the shafts themselves
    float tm = min(far, 46.0), dt = tm / 22.0, j = hash21(in.uv * u.res + fract(u.time) * 91.0);
    for (int i = 0; i < 22; i++) {
        float3 x = ro + rd * dt * (float(i) + j);
        if (abs(x.x) > 5.3 || x.y > 11.6) continue;
        float tw = (5.45 - x.x) / NV_SUN.x;
        air += s.glass(float2(x.z + NV_SUN.z * tw, x.y + NV_SUN.y * tw), hist, z) * exp(-0.035 * dt * float(i));
    }
    float g = max(dot(rd, normalize(NV_SUN)), 0.0);
    col = mix(haze * (1.0 + 1.5 * u.kick), col, exp(-far * 0.020)) + air * dt * 0.060 * (0.7 + 1.3 * g * g);
    return epOut(col);
}

// 63. MONOLITHS - stones as tall as mountains stand up out of the sea, one rank to a bar. The sea is a real mirror
// with real ripples: each kick leaves the largest stone as a ring and reaches the camera late.
struct StoneScene {
    float rise;
    float h(float2 id) const {
        if (id.y < -0.5 && abs(id.x) < 1.5) return 0.0;                                  // keep the view from the water open
        float k = hash21(id + 0.4), dist = length(id);
        return clamp((rise - dist * 1.6 - 1.5 * k) * 0.5, 0.0, 1.0);
    }
    float map(float3 p) const {
        float2 id = floor(p.xz / 17.0 + 0.5), q = p.xz - 17.0 * id;
        float k = hash21(id + 3.1), main = dot(id, id) < 0.5 ? 1.0 : 0.0, e = h(id);
        e = e * e * (3.0 - 2.0 * e);
        float H = mix(9.0 + 17.0 * k * k, 38.0, main), a = main > 0.5 ? 0.0 : (k - 0.5) * 1.4;
        q += (1.0 - main) * 3.5 * (float2(hash21(id + 9.0), hash21(id + 5.0)) - 0.5);
        float c = cos(a), s = sin(a);
        q = float2(c * q.x + s * q.y, -s * q.x + c * q.y);
        float top = H * e - 1.0 - (1.0 - e) * 3.0;
        q.x += main > 0.5 ? 0.0 : 0.05 * (k - 0.4) * p.y;
        float d = hzBox(float3(q.x, p.y - top + H, q.y), float3(mix(1.9, 4.2, main), H, mix(0.75, 1.25, main)), 0.05);
        if (main > 0.5) d = max(d, 2.1 - length(float2(q.x, p.y - top + 7.5)));             // the great one has an eye
        float edge = 8.5 - max(abs(p.x - 17.0 * id.x), abs(p.z - 17.0 * id.y)) + 1.2;
        return min(d * 0.95, max(edge, 1.2));
    }
};
static float3 stSky(float3 r, constant U& u) {
    float y = max(r.y, 0.0);
    float3 c = mix(float3(0.50, 0.485, 0.455), float3(0.075, 0.078, 0.080), smoothstep(0.0, 0.42, y));
    c += float3(0.18, 0.172, 0.16) * exp(-y * 14.0);
    float3 m = normalize(float3(0.0, 0.26, 1.0));
    float d = length(r - m);
    float disc = smoothstep(0.232, 0.228, d);
    c = mix(c, float3(1.75, 1.68, 1.52) * (0.80 + 0.25 * epFbm(r.xy * 14.0) + 0.35 * u.kick), disc);
    c += float3(0.30, 0.29, 0.27) * exp(-max(d - 0.23, 0.0) * 7.0) * (0.30 + 0.25 * u.kick);
    float cl = epFbm(r.xy * float2(3.0, 22.0) / (0.4 + y) + float2(0.03 * u.time, 0.0));
    return c * (1.0 - 0.55 * smoothstep(0.48, 0.75, cl) * smoothstep(0.5, 0.05, y));
}
static float3 stShade(float3 x, float3 n, float3 rd, constant U& u, constant float4* hist) {
    float3 l = normalize(float3(0.0, 0.26, 1.0));
    float rim = pow(1.0 - max(dot(n, -rd), 0.0), 3.0), lay = 0.8 + 0.4 * vnoise(x * float3(0.6, 2.2, 0.6));
    float3 c = float3(0.022, 0.0215, 0.021) * lay + float3(0.62, 0.60, 0.55) * (0.55 * max(dot(n, l), 0.0) + 0.16 * rim);
    float2 g = float2(abs(n.x) > abs(n.z) ? x.z : x.x, x.y);
    float2 cell = floor(g * float2(1.7, 1.1)), f = fract(g * float2(1.7, 1.1));
    float mark = hash21(cell + floor(x.xz / 17.0 + 0.5) * 7.0), line = mark < 0.5 ? abs(f.x - 0.5) : abs(f.y - 0.5);
    float wave = ago(hist, 0.035 * x.y + 0.012 * length(x.xz)).x;                            // the inscription is read upwards
    return c + float3(1.0, 0.040, 0.012) * smoothstep(0.07, 0.03, line) * step(0.30, fract(mark * 7.0)) * step(abs(n.y), 0.5) * pow(wave, 2.0) * 2.6;
}
fragment float4 fs_monoliths(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    StoneScene s;
    s.rise = 1.5 + 0.30 * u.beat;
    float ang = 0.30 * sin(u.beat * TAU / 64.0) + 1.5 * u.mouse.x, dist = 62.0 - 0.28 * u.beat;
    float3 ta = float3(0.0, 14.5, 0.0), ro = float3(-dist * sin(ang), 2.4 + 0.04 * u.beat + 12.0 * max(u.mouse.y, 0.0), -dist * cos(ang)), rd = camRay(uv, ro, ta, 0.0, 1.55);
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e5, t = hzMarch(s, ro, rd, 0.1, min(tf, 150.0), 42, 1.0);
    float3 col = stSky(rd, u), fog = float3(0.36, 0.35, 0.33);
    float far = 1e5;
    if (t > 0.0 && t < tf) {
        float3 x = ro + rd * t;
        col = stShade(x, hzNormal(s, x, 0.01 + 0.0005 * t), rd, u, hist); far = t;
    } else if (tf < 600.0) {
        float3 x = ro + rd * tf;
        float r = length(x.xz), w = 1.0 / (1.0 + 0.0006 * tf * tf), e = 0.15;
        float2 p = x.xz * 0.55 + float2(0.0, -0.5 * u.time);
        float n0 = epFbm(p), nx = epFbm(p + float2(e, 0.0)) - n0, nz = epFbm(p + float2(0.0, e)) - n0;
        float ring = ago(hist, r * 0.030).x - ago(hist, r * 0.030 + 0.05).x;
        float3 n = normalize(float3(-nx * 0.30 * w + 0.10 * ring * x.x / max(r, 0.1), 1.0, -nz * 0.45 * w + 0.10 * ring * x.z / max(r, 0.1)));
        float3 q = reflect(rd, n);
        q.y = abs(q.y);
        float3 m = stSky(q, u);
        float t2 = hzMarch(s, x, q, 0.4, 90.0, 15, 1.0);
        if (t2 > 0.0) m = mix(fog, stShade(x + q * t2, float3(0.0, 0.0, -1.0), q, u, hist), exp(-(t2 + tf) * 0.0075));
        float fr = 0.04 + 0.96 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0);
        col = float3(0.010, 0.010, 0.010) + m * fr * 0.95; far = tf;
    }
    if (far < 1e4) col = mix(fog * (0.85 + 0.4 * u.kick), col, exp(-far * 0.0050));
    return epOut(col * 0.72);
}

// 64. LEVIATHAN - something a kilometre long swims above the clouds. Its heart is the kick: each beat leaves the head
// and is seen travelling back between the plates.
struct WhaleScene {
    float t, flap[2];
    float2 path(float z) const { return float2(2.6 * sin(0.105 * z - t) + 1.0 * sin(0.23 * z - 1.7 * t), 1.7 * sin(0.083 * z - 0.8 * t + 1.0)); }
    float girth(float z) const { float k = clamp(z / 74.0, 0.0, 1.0); return 3.4 * pow(max(sin(PI * pow(k, 0.62)), 0.0), 0.80) * (1.0 - 0.30 * k) + 0.05; }   // z: from the head backwards
    float3 body(float3 p) const {                                                       // distance, place along a plate, angle
        p.xy -= path(p.z);
        float seg = 1.55, k = floor(p.z / seg), f = p.z / seg - k, R = girth(p.z), a = atan2(p.x, p.y);
        float r = length(p.xy * float2(1.0, p.y < 0.0 ? 1.18 : 0.92));
        float plate = R * (0.90 + 0.13 * f) + 0.05 * cos(a * 9.0) * R * 0.3;                  // plates overlap like shingles
        float d = max(r - plate, max(p.z - 74.0, -p.z));
        float fin = max(max(abs(p.x) - 0.05 - 0.05 * R, p.y - R * (1.18 + 0.60 * f)), max(-p.y, -p.z));   // crest
        if (p.z < 70.0 && p.z > 2.0) d = min(d, fin);
        return float3(d, f, a);
    }
    float wings(float3 p) const {
        float d = 1e3;
        for (int i = 0; i < 2; i++) {
            float z0 = i == 0 ? 15.0 : 39.0, L = i == 0 ? 11.0 : 6.5;
            float3 q = p; q.xy -= path(z0 + 1.0); q.z -= z0;
            float x = abs(q.x), k = clamp(x / L, 0.0, 1.0);
            q.y -= flap[i] * k * k * L * 0.55;
            q.z -= 5.5 * k * k;                                                       // swept back
            float w = mix(3.4, 0.35, k);
            float rib = 0.035 * cos(x * 7.0);
            d = min(d, max(max(abs(q.y + 0.3) - 0.22 * (1.0 - k) - 0.05 - rib, abs(q.z) - w), x - L));
        }
        return d;
    }
    float map(float3 p) const {
        float lo = max(-3.0 - p.z, p.z - 77.0);
        if (lo > 1.0) return lo;
        return min(body(p).x * 0.62, wings(p) * 0.55);
    }
};
static float3 whSky(float3 r, float3 l) {
    float3 c = mix(float3(0.50, 0.49, 0.465), float3(0.115, 0.122, 0.128), smoothstep(-0.05, 0.55, r.y));
    float s = max(dot(r, l), 0.0);
    return c + float3(1.0, 0.97, 0.90) * (0.30 * pow(s, 8.0) + 2.0 * pow(s, 900.0));
}
fragment float4 fs_leviathan(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    WhaleScene s;
    s.t = u.beat * PI / 8.0;
    s.flap[0] = sin(u.beat * PI / 4.0); s.flap[1] = sin(u.beat * PI / 4.0 - 1.3);
    float cut = gmod(floor(u.beat / 8.0), 4.0), b = u.beat - 8.0 * floor(u.beat / 8.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(21.0 - 0.5 * b, 2.5, -4.0 + 2.0 * b); ta = float3(0.0, 1.0, 21.0); }
    else if (cut < 1.5) { ro = float3(-9.0 - 0.3 * b, 6.5, 52.0 - 2.4 * b); ta = float3(0.0, 0.0, 20.0 - 1.5 * b); }
    else if (cut < 2.5) { ro = float3(-13.0, -6.5, 2.0 + 2.6 * b); ta = float3(1.0, 2.0, 20.0 + 1.2 * b); }
    else { ro = float3(26.0 - b, 24.0, 8.0 + 1.6 * b); ta = float3(0.0, -2.0, 30.0); }
    ro.xy += 9.0 * u.mouse;
    float3 rd = camRay(uv, ro, ta, cut < 0.5 ? -0.12 : 0.10, 1.35), l = normalize(float3(-0.55, 0.42, 0.62));
    float3 col = whSky(rd, l);
    float bed = -13.0;                                                                 // cloud floor, four sheets deep
    if (rd.y < -0.005) {
        float3 c = float3(0.0);
        float tr = 1.0;
        for (int i = 0; i < 4; i++) {
            float h = bed - 1.5 * float(i), tc = (h - ro.y) / rd.y;
            float2 p = (ro + rd * tc).xz * 0.055 + float2(0.0, 0.13 * u.beat) + 3.1 * float(i);
            float n = epFbm(p), a = smoothstep(0.38 - 0.05 * float(i), 0.66, n), up = clamp((n - vnoise2((p + l.xz * 0.22) * 1.0) * 0.55) * 2.2, 0.0, 1.0);
            c += tr * a * mix(float3(0.105, 0.108, 0.110), float3(0.72, 0.70, 0.655), up) * (1.0 - 0.12 * float(i)); tr *= 1.0 - a;
        }
        float td = (bed - ro.y) / rd.y;
        c += tr * float3(0.085, 0.088, 0.090);
        col = mix(col, c, exp(-td * 0.0055));
    }
    float t = hzMarch(s, ro, rd, 0.2, 110.0, 78, 1.0);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.012), m = s.body(x);
        bool skin = m.x < 0.06;
        float ao = hzOcc(s, x, n, 0.35);
        float3 base = mix(float3(0.028, 0.028, 0.029), float3(0.24, 0.235, 0.22), smoothstep(-0.2, -0.95, cos(m.z)));   // dark back, pale belly
        base *= 0.75 + 0.5 * vnoise(x * float3(2.0, 2.0, 5.0));
        float nl = max(dot(n, l), 0.0), fr = 0.04 + 0.6 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0);
        col = base * (float3(1.6, 1.55, 1.42) * nl + float3(0.30, 0.31, 0.31) * (0.6 + 0.4 * n.y) * ao + float3(0.42, 0.30, 0.26) * max(-n.y, 0.0) * ao);
        col += whSky(reflect(rd, n), l) * fr * ao + float3(1.0, 0.8, 0.6) * pow(max(dot(n, normalize(l - rd)), 0.0), 50.0) * 0.5;
        float beat = ago(hist, max(x.z, 0.0) * 0.024).x;
        if (skin) col += float3(1.0, 0.035, 0.010) * smoothstep(0.13, 0.02, m.y) * (0.25 + 5.0 * beat * beat);
        else col += float3(1.0, 0.035, 0.010) * 0.5 * beat * beat * smoothstep(0.4, 1.0, abs(cos(x.x * 3.5)));
        float2 eye = float2(x.z - 5.2, (abs(m.z) - 1.75) * 2.0);
        if (skin && dot(eye, eye) < 0.05) col = float3(0.95, 0.90, 0.78) * (0.8 + 4.0 * u.snare);
        col = mix(whSky(rd, l), col, exp(-t * 0.0032));
    }
    return epOut(col * 0.64);
}

// 65. BABEL - a forest of towers whose arcade is one endless ramp. Each floor is a semitone of the tune's climb: light
// runs up the spiral with the arpeggio while the camera falls upwards beside it.
struct BabelScene {
    float map(float3 p) const {
        float2 id = floor(p.xz / 46.0 + 0.5), q = p.xz - 46.0 * id;
        float r = length(q), edge = 23.0 - max(abs(q.x), abs(q.y)) + 9.0;
        if (r > 15.0) return min(r - 11.6, edge);
        float a = atan2(q.y, q.x), y = p.y + 5.0 * a / TAU + 11.0 * hash21(id), lv = floor(y / 5.0), v = y - 5.0 * lv;
        float n = 26.0, s = TAU / n, b = a - s * (floor(a / s) + 0.5), x = b * r;
        float wall = r - 9.6, arch = max(epLancet(float2(x, v), 0.86, 2.5), 0.45 - v);
        wall = max(wall, -max(arch, 7.9 - r));                                               // arcade, 1.7 deep
        float big = max(epLancet(float2(x, v), 1.02, 2.5), 0.45 - v);
        wall = max(wall, -max(big, 9.35 - r));                                              // moulding round the arch
        float road = max(r - 11.0, abs(v - 0.16) - 0.16), rail = max(abs(r - 10.85) - 0.10, abs(v - 0.62) - 0.40);
        rail = max(rail, -(length(float2(fract(a * 57.2958 * 0.55) - 0.5, (v - 0.62) * 1.5)) - 0.30));
        float pier = max(length(float2(abs(b) * r - s * 0.5 * r, r - 9.75)) - 0.20, abs(v - 2.3) - 2.3);
        return min(min(min(wall, road), min(rail, pier)), edge);
    }
};
fragment float4 fs_babel(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    BabelScene s;
    float cut = gmod(floor(u.beat / 16.0), 2.0), ang = 0.055 * u.beat + 2.0 * u.mouse.x, H = 1.25 * u.beat;
    float3 ro = float3(20.5 * cos(ang), H, 20.5 * sin(ang)), ta = float3(3.0 * sin(ang), H + (cut < 0.5 ? 11.0 : -10.0) + 12.0 * u.mouse.y, -3.0 * cos(ang));
    float3 rd = camRay(uv, ro, ta, 0.10 * sin(u.beat * TAU / 32.0), 1.05), l = normalize(float3(0.55, 0.38, -0.75));
    float3 sky = mix(float3(0.70, 0.67, 0.61), float3(0.30, 0.32, 0.33), smoothstep(-0.45, 0.60, rd.y)) + float3(0.5, 0.49, 0.45) * pow(max(dot(rd, l), 0.0), 10.0) * 0.6;
    float t = hzMarch(s, ro, rd, 0.1, 110.0, 72, 0.86);
    float3 col = sky;
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.006 + 0.0006 * t);
        float2 id = floor(x.xz / 46.0 + 0.5), q = x.xz - 46.0 * id;
        float r = length(q), a = atan2(q.y, q.x), y = x.y + 5.0 * a / TAU + 11.0 * hash21(id), lv = floor(y / 5.0), v = y - 5.0 * lv;
        float ao = hzOcc(s, x, n, 0.5), sh = t < 60.0 ? hzShadow(s, x + n * 0.05, l, 0.1, 6.0, 10, 12.0) : 1.0;
        float3 stone = mix(float3(0.50, 0.475, 0.43), float3(0.31, 0.295, 0.27), vnoise(float3(q * 0.5, x.y * 1.4))) * (0.85 + 0.25 * hash21(float2(floor(y * 2.4), floor(a * 26.0))));
        col = stone * (float3(1.9, 1.82, 1.66) * max(dot(n, l), 0.0) * sh + float3(0.26, 0.27, 0.275) * (0.6 + 0.4 * n.y) * ao);
        float bay = floor(a / TAU * 26.0) + 26.0 * lv;        // a lamp in every arch
        float4 e = ago(hist, abs(x.y - ro.y) * 0.035);
        float in1 = smoothstep(9.35, 8.2, r) * step(0.4, v);
        float run = exp(-abs(gmod(bay - u.beat * 13.0, 104.0) - 4.0) * 0.42);
        col += mix(float3(0.95, 0.86, 0.66), float3(1.0, 0.04, 0.012), clamp(run * 1.5, 0.0, 1.0)) * 0.7 * in1 * ((0.10 + 1.1 * e.x) * step(0.45, hash11(bay)) + 3.2 * run) * (0.35 + 0.65 * smoothstep(3.6, 0.8, v));
        col = mix(sky, col, exp(-pow(t * 0.0165, 1.7)));
    }
    float2 fl = uv * 9.0 + float2(1.4 * u.beat * 0.3, 0.4 * sin(u.beat * 0.2));                    // birds, far too small
    float2 bc = floor(fl), bf = fract(fl) - 0.5 - 0.3 * (float2(hash21(bc), hash21(bc + 4.0)) - 0.5);
    float wing = abs(bf.y - 0.35 * abs(bf.x) * sin(u.time * 9.0 + 40.0 * hash21(bc + 2.0)));
    if (hash21(bc + 8.0) > 0.86 && (t < 0.0 || t > 45.0)) col = mix(col, float3(0.05, 0.04, 0.05), smoothstep(0.022, 0.008, wing) * smoothstep(0.10, 0.07, abs(bf.x)));
    return epOut(col * 0.52);
}

// 66. INK MOUNTAIN - a hand scroll that is painted as it unrolls. Ridges are laid down far to near, one every three
// beats, with the brush's own dry edge; the snare drops ink on the paper, and it spreads as ink does.
static float ikRidge(float x, float k) {
    float a = 0.0, w = 0.5, f = 1.0;
    for (int i = 0; i < 5; i++) { float n = 1.0 - abs(2.0 * vnoise2(float2(x * f + 13.7 * k, 5.3 * k)) - 1.0); a += w * n * (i == 0 ? n : 0.6); f *= 2.1; w *= 0.48; }
    return a;
}
fragment float4 fs_ink_mountain(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res) - 0.15 * u.mouse;
    float grain = epFbm(uv * float2(60.0, 9.0)), fibre = vnoise2(uv * float2(7.0, 260.0));
    float3 col = float3(0.80, 0.735, 0.60) * (0.90 + 0.10 * grain + 0.05 * fibre);
    float2 sp = uv - float2(0.82, 0.42 + 0.01 * sin(u.time));                                 // the seal-red sun, one wet dab
    float an = atan2(sp.y, sp.x), rad = 0.27 + 0.012 * vnoise2(float2(an * 3.0 + 9.0, 1.0)) + 0.012 * u.kick, sr = length(sp);
    float dab = smoothstep(rad, rad - 0.02, sr) * (0.78 + 0.22 * smoothstep(rad - 0.10, rad - 0.01, sr)) * smoothstep(0.0, 3.0, u.beat);
    col = mix(col, float3(0.70, 0.045, 0.02), dab * (0.80 + 0.2 * vnoise2(float2(sr * 90.0, an * 2.0))));
    float ink = 0.0;
    for (int i = 0; i < 8; i++) {
        float k = float(i), dep = k / 7.0, start = 1.0 + 3.0 * k, age = u.beat - start;
        if (age <= 0.0) break;
        float x = uv.x * (1.25 - 0.55 * dep) + u.beat * (0.006 + 0.035 * dep * dep) + 4.0 * k;
        float base = 0.10 - 0.155 * k, amp = 0.72 - 0.045 * k, h = base + amp * (ikRidge(x * 0.9, k + 1.0) - 0.42) * (1.0 - 0.35 * dep);
        float swipe = clamp(age * 0.42, 0.0, 1.2) * 4.6 - 2.1, dir = gmod(k, 2.0) < 0.5 ? uv.x : -uv.x;     // the stroke, left then right
        float wet = smoothstep(swipe, swipe - 0.5 - 0.25 * grain, dir + 0.18 * (fibre - 0.5));
        float below = h - uv.y;
        if (below < -0.02) continue;
        float edge = smoothstep(-0.004, 0.006, below + 0.010 * (grain - 0.5));
        float dens = mix(0.20, 0.96, dep * dep * 0.9 + 0.1 * dep), fall = exp(-max(below, 0.0) * mix(4.2, 2.2, dep));     // washes out into mist
        float line = exp(-abs(below - 0.006) * mix(110.0, 60.0, dep)) * 0.5;
        float dry = smoothstep(0.30, 0.62, vnoise2(float2(x * 46.0 + below * 34.0, below * 9.0 + 3.0 * k)) + 0.55 * fall);  // texture strokes run down the face
        float rock = smoothstep(0.52, 0.75, vnoise2(float2(x * 15.0 - below * 22.0, below * 8.0 + 9.0 * k))) * 0.45;
        float pines = i > 4 ? smoothstep(0.55, 0.60, vnoise2(float2(x * 38.0, 2.0 + k))) * smoothstep(0.045, 0.0, abs(below + 0.004) - 0.012 * vnoise2(float2(x * 160.0, 1.0))) : 0.0;
        float a = edge * wet * clamp(dens * (fall * (0.55 + 0.45 * dry) + line + rock * fall) + 0.6 * pines * dens, 0.0, 1.0);
        col = mix(col, float3(0.80, 0.735, 0.60) * 0.98, edge * wet * 0.75 * (1.0 - fall));                       // mist hides what is behind
        ink = a;
        col = mix(col, mix(float3(0.20, 0.21, 0.24), float3(0.012, 0.012, 0.018), dep), ink);
    }
    for (int i = 0; i < 5; i++) {                                                              // drops: on beats two and four
        float n = floor((u.beat - 1.0) / 2.0) - float(i), age = u.beat - 1.0 - 2.0 * n;
        if (n < 4.0) continue;
        float2 c = float2(3.0 * hash11(n * 1.3 + 0.7) - 1.5, 1.5 * hash11(n * 2.9 + 0.1) - 0.75), q = uv - c;
        float an2 = atan2(q.y, q.x), R = (0.035 + 0.10 * hash11(n)) * (1.0 - 0.75 * exp(-age * 2.4));
        float r = length(q) + 0.35 * R * (vnoise2(float2(an2 * 2.6 + n, n)) - 0.5);
        float body = smoothstep(R, R * 0.90, r) * (0.55 + 0.45 * smoothstep(R * 0.55, R, r)), halo = smoothstep(R * 2.0, R * 0.8, r + 0.02 * grain) * 0.18;
        col = mix(col, float3(0.02, 0.02, 0.028), clamp(body + halo, 0.0, 1.0) * exp(-age * 0.22) * 0.9);
    }
    float2 f = uv - float2(-0.55 + 0.012 * u.beat, 0.55);                                       // cranes
    for (int i = 0; i < 5; i++) {
        float2 q = (f - float2(-0.11 * abs(float(i) - 2.0), 0.055 * (float(i) - 2.0))) * 16.0;
        float w = abs(q.y - (0.30 * sin(u.beat * PI + float(i) * 0.7)) * abs(q.x) * (1.4 - abs(q.x)));
        col = mix(col, float3(0.03), smoothstep(0.075 * (1.1 - abs(q.x)), 0.0, w) * step(abs(q.x), 1.0) * smoothstep(8.0, 12.0, u.beat));
    }
    float2 e = float2(u.res.x / u.res.y, 1.0) - abs(uv);
    col *= 0.72 + 0.28 * smoothstep(0.0, 0.45, min(e.x, e.y));
    return epOut(col * col * 0.70 + col * 0.12);
}
