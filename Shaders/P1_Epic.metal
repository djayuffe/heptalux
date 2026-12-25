// 67. WORLDBREAK - a planet comes apart along the Voronoi cells of twenty points on its sphere. The kick pushes the
// pieces out, gravity takes them back, and the core lights every broken face from inside.
struct WorldScene {
    float3 c[20];
    float gap, core;
    float2 owner(float3 p, thread float& half1) const {                                      // cell, distance to its nearest cut
        float a = -9.0, b = -9.0; int i0 = 0;
        for (int i = 0; i < 20; i++) { float d = dot(p, c[i]); if (d > a) { b = a; a = d; i0 = i; } else if (d > b) b = d; }
        half1 = a - b;
        return float2(float(i0), a);
    }
    float shift(int i) const { return gap * (0.55 + 0.9 * hash11(float(i) * 3.7 + 0.3)); }
    float3 local(float3 p, thread int& i, thread float& cut) const {
        float h; float2 o = owner(p, h);
        i = int(o.x);
        float3 q = p - c[i] * shift(i);
        float m = 9.0;
        for (int k = 0; k < 20; k++) if (k != i) m = min(m, dot(q, c[i] - c[k]));
        cut = m * 0.85;                                                               // chords between neighbours are about 1/0.85 long
        return q;
    }
    float map(float3 p) const {
        float r = length(p);
        if (r > 1.75 + 1.6 * gap) return r - 1.65 - 1.5 * gap;
        int i; float cut;
        float3 q = local(p, i, cut);
        float l = length(q);
        float d = max(max(l - 1.5, 0.86 - l), 0.006 - cut);
        return min(d * 0.80, r - core);
    }
};
fragment float4 fs_world(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    WorldScene s;
    float spin = 0.035 * u.beat, cs = cos(spin), sn = sin(spin);
    for (int i = 0; i < 20; i++) {
        float y = 1.0 - (float(i) + 0.5) * 0.1, r = sqrt(1.0 - y * y), a = 2.39996 * float(i) + 0.5 * hash11(float(i));
        float3 v = float3(r * cos(a), y, r * sin(a));
        s.c[i] = float3(cs * v.x + sn * v.z, v.y, -sn * v.x + cs * v.z);
    }
    float open = smoothstep(0.0, 40.0, u.beat);
    s.gap = 0.02 + open * (0.32 + 0.24 * u.kick + 0.12 * sin(u.beat * TAU / 16.0));
    s.core = 0.66 + 0.05 * u.kick;
    float ang = 0.012 * u.beat - 0.35 + 2.5 * u.mouse.x, el = 0.28 * sin(u.beat * TAU / 64.0) + u.mouse.y, dist = 6.1 - 1.0 * smoothstep(0.0, 48.0, u.beat);
    float3 ro = dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, float3(0.0), 0.22, 1.9), l = normalize(float3(-0.8, 0.45, -0.5));
    float3 col = float3(0.004, 0.005, 0.010);
    float2 sd = float2(atan2(rd.z, rd.x), rd.y) * 70.0;
    float st = hash21(floor(sd)); float2 sf = fract(sd) - 0.5;
    col += step(0.965, st) * smoothstep(0.16, 0.0, length(sf)) * (0.3 + st * 0.7) * float3(0.8, 0.9, 1.1);
    col += float3(0.10, 0.03, 0.13) * pow(epFbm(rd.xy * 2.5 + 4.0), 3.0) * 1.5;
    float t = 0.0, glow = 0.0, bb = dot(ro, rd), R = 1.8 + 1.7 * s.gap, dd = bb * bb - dot(ro, ro) + R * R;
    bool hit = false;
    if (dd > 0.0) {
        t = -bb - sqrt(dd);
        float te = -bb + sqrt(dd);
        for (int i = 0; i < 60 && t < te; i++) {
            float3 x = ro + rd * t;
            float d = s.map(x);
            if (d < 0.0012 * t) { hit = true; break; }
            glow += min(d, 0.12) / (0.25 + dot(x, x) * dot(x, x));
            t += d;
        }
    }
    float3 hot = float3(1.0, 0.30, 0.05);
    if (hit) {
        float3 x = ro + rd * t;
        float r = length(x);
        if (r < s.core + 0.01) {
            float n = fbm3(x * 5.0 + float3(0.0, 0.3 * u.time, 0.0));
            col = mix(float3(1.0, 0.16, 0.01), float3(1.0, 0.75, 0.32), smoothstep(0.35, 0.65, n)) * (2.2 + 3.0 * u.kick);
        } else {
            int i; float cut;
            float3 q = s.local(x, i, cut), n = hzNormal(s, x, 0.003);
            float ql = length(q), out1 = smoothstep(1.485, 1.497, ql);
            float3 g = float3(cs * q.x - sn * q.z, q.y, sn * q.x + cs * q.z);               // maps stay glued to their piece
            float land = fbm3(g * 1.9 + 3.0), ice = smoothstep(1.12, 1.25, abs(g.y) + 0.3 * land);
            float sea = smoothstep(0.50, 0.49, land);
            float3 top = mix(mix(float3(0.13, 0.20, 0.06), float3(0.38, 0.29, 0.17), smoothstep(0.52, 0.66, land)), float3(0.010, 0.045, 0.13), sea);
            top = mix(top, float3(0.80, 0.85, 0.90), ice);
            float cl = smoothstep(0.50, 0.70, fbm3(g * 2.6 + float3(0.05 * u.time, 9.0, 0.0)));
            top = mix(top, float3(0.85), 0.85 * cl);
            float strata = 0.5 + 0.5 * sin(ql * 58.0 + 3.0 * vnoise(q * 6.0));
            float3 rock = mix(float3(0.16, 0.085, 0.055), float3(0.34, 0.22, 0.15), strata) * (0.6 + 0.8 * vnoise(q * 17.0));
            float3 base = mix(rock, top, out1), toCore = -x / r;
            float heat = max(dot(n, toCore), 0.0) * 0.9 + 0.25 * (1.0 - out1), day = max(dot(n, l), 0.0);
            col = base * (float3(1.9, 1.8, 1.65) * day + 0.020) + base * hot * heat * (5.0 + 7.0 * u.kick) / (r * r);
            col += (1.0 - out1) * hot * smoothstep(1.02, 0.86, ql) * (1.6 + 2.0 * u.kick);              // still molten underneath
            float2 cc = floor(float2(atan2(g.z, g.x), g.y) * 95.0);
            col += out1 * (1.0 - sea) * (1.0 - ice) * step(0.80, hash21(cc)) * smoothstep(0.12, -0.05, dot(n, l)) * float3(1.0, 0.62, 0.25) * 0.5 * smoothstep(0.53, 0.56, land) * (0.4 + ago(hist, 0.4 * hash21(cc + 2.0)).w);
            col += out1 * float3(0.18, 0.42, 1.0) * pow(1.0 - max(dot(n, -rd), 0.0), 3.0) * (0.08 + 0.9 * max(dot(n, l) + 0.2, 0.0));
        }
    } else if (dd > 0.0) {
        float air = sqrt(max(dot(ro, ro) - bb * bb, 0.0));
        col += float3(0.15, 0.35, 0.9) * exp(-max(air - 1.5, 0.0) * 22.0) * 0.35 * (1.0 - open);
    }
    col += hot * glow * (0.30 + 0.75 * u.kick) * open;
    float2 rg = uv; float ring = length(rg), front = ago(hist, ring * 0.32).x;                              // the shock in the dust
    col += float3(1.0, 0.42, 0.14) * 0.10 * front * front * exp(-ring * 0.9) * open * (hit ? 0.3 : 1.0);
    return epOut(col);
}

// 68. SILK - a desert under one red cloth. The folds are warped sines whose slopes add; the thread has two shines, one
// along the weave and one across it. Things under it move on the bass, and it never shows what they are.
struct SilkScene {
    float t, lift;
    float h(float2 p) const {
        float2 q = p + float2(1.3 * sin(p.y * 0.27 + t * 0.5), 1.5 * sin(p.x * 0.21 - t * 0.35));
        float a = sin(q.x * 0.62 + 0.7 * sin(q.y * 0.45 + t)), b = sin(q.x * 1.35 - q.y * 0.55 - t * 1.2 + a);
        float f = 0.80 * a + 0.34 * (1.0 - 2.0 * abs(sin(q.x * 0.8 + q.y * 0.33 + 0.6 * a))) + 0.16 * b + 0.045 * sin(q.x * 5.2 + 3.0 * b + q.y * 1.1);
        float2 c = p - 13.0 * floor(p / 13.0 + 0.5);                                         // the hidden things
        float2 id = floor(p / 13.0 + 0.5);
        float R = 2.6 + 1.2 * hash21(id + 1.1), d2 = dot(c, c) / (R * R);
        float up = lift * (0.45 + 0.55 * sin(t * 2.0 + 40.0 * hash21(id)));
        return f * 0.62 + (6.0 + 1.6 * up) * exp(-sqrt(d2 + 0.015) * 2.3) * (1.0 + 0.09 * sin(9.0 * atan2(c.y, c.x + 1e-4) + 4.0 * f) * smoothstep(0.05, 0.6, d2)) * step(0.35, hash21(id + 4.0));
    }
    float map(float3 p) const { return (p.y - h(p.xz)) * 0.42; }
};
fragment float4 fs_silk(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    SilkScene s;
    s.t = u.beat * TAU / 16.0; s.lift = 0.55 + 0.45 * u.bass;
    float cut = floor(u.beat / 16.0), k = hash11(cut + 0.6), side = gmod(cut, 2.0) * 2.0 - 1.0;
    float3 ro = float3(0.42 * u.beat + 30.0 * k, 5.4 + 2.6 * k, 0.75 * u.beat), ta = ro + float3(5.0 * side * (k - 0.2) + 7.0 * u.mouse.x, -2.3 + 4.0 * u.mouse.y, 9.0);
    float3 rd = camRay(uv, ro, ta, 0.09 * side, 1.45), l = normalize(float3(-0.42 * side, 0.30, 0.80));
    float3 sky = mix(float3(0.80, 0.50, 0.32), float3(0.030, 0.10, 0.14), smoothstep(-0.05, 0.42, rd.y));
    float sd = length(rd - l);
    sky += float3(1.0, 0.72, 0.42) * (exp(-sd * 5.0) * 0.5 + 1.8 * smoothstep(0.105, 0.100, sd));
    float3 col = sky;
    float t = max(rd.y < 0.0 ? (7.6 - ro.y) / rd.y : 0.0, 0.1), d = 0.0;
    bool hit = false;
    for (int i = 0; i < 60; i++) {
        float3 x = ro + rd * t;
        if (x.y > 7.8 && rd.y > 0.0) break;
        d = s.map(x);
        if (d < 0.0012 * t) { hit = true; break; }
        t += d * (1.0 + 0.012 * t);
        if (t > 85.0) break;
    }
    if (hit || (t < 85.0 && rd.y < 0.0 && d < 0.05 * t)) {
        float3 x = ro + rd * t;
        float e = 0.02 + 0.0015 * t, h0 = s.h(x.xz), hx = (s.h(x.xz + float2(e, 0.0)) - h0) / e, hz = (s.h(x.xz + float2(0.0, e)) - h0) / e;
        float3 n = normalize(float3(-hx, 1.0, -hz)), T = normalize(float3(1.0, hx, 0.0)), B = normalize(float3(0.0, hz, 1.0)), hv = normalize(l - rd);
        float sh = 1.0;
        for (int i = 1; i <= 8; i++) { float q = 0.28 * float(i) * (1.0 + 0.15 * float(i)); float3 y = x + l * q; sh = min(sh, 0.5 + (y.y - s.h(y.xz) + 0.05) * 5.0 / q); }
        sh = clamp(sh, 0.0, 1.0);
        float nl = dot(n, l), wrap = max((nl + 0.35) / 1.35, 0.0), nv = max(dot(n, -rd), 0.0);
        float th = dot(T, hv), bh = dot(B, hv);
        float s1 = pow(max(1.0 - th * th, 0.0), 38.0), s2 = pow(max(1.0 - bh * bh, 0.0), 14.0), fade = exp(-t * 0.06);
        float weave = 0.90 + 0.10 * fade * sin(x.x * 95.0) * sin(x.z * 95.0);
        float3 red = float3(0.58, 0.012, 0.018);
        col = red * weave * (float3(1.9, 1.35, 1.05) * wrap * (0.25 + 0.75 * sh) + float3(0.10, 0.17, 0.22) * (0.5 + 0.5 * n.y));
        col += float3(1.0, 0.24, 0.13) * (0.42 * s1 + 0.34 * s2) * sh * smoothstep(-0.1, 0.3, nl) + float3(0.95, 0.10, 0.10) * pow(1.0 - nv, 4.0) * 0.55;
        col += float3(0.9, 0.05, 0.02) * max(-nl, 0.0) * pow(max(dot(rd, l), 0.0), 3.0) * 0.8;               // light through the cloth
        float2 w = x.xz + float2(0.35 * sin(x.z * 0.5), 0.0);                                             // gold thread, a border every few metres, answering the lead
        float hem = abs(gmod(w.x, 6.5) - 3.25), zig = abs(fract(w.y * 1.4) - 0.5), px = 0.010 + 0.0012 * t;
        float gold = max(max(smoothstep(px + 0.02, px * 0.5, abs(hem - 0.42)), smoothstep(px + 0.008, px * 0.4, abs(hem - 0.50))), smoothstep(px + 0.02, px * 0.5, abs(hem - 0.36 * zig * 2.0) * 0.6) * step(hem, 0.37)) * fade;
        float3 au = float3(1.0, 0.62, 0.18) * (0.10 + 1.3 * pow(max(dot(n, hv), 0.0), 12.0) + 0.5 * wrap * sh + 1.5 * ago(hist, 0.05 * length(x.xz - ro.xz)).z);
        col = mix(col, au, clamp(gold, 0.0, 1.0) * 0.85);
        col = mix(sky, col, exp(-pow(t / 52.0, 2.2)));
    }
    return epOut(col * 0.56);
}

// 69. ASTROLABE - a machine that computes a sky. Seven graduated rings on seven axes, each geared to a different beat
// count; once every twenty-four beats they all come round into one plane, and the star in the middle answers.
struct AstroScene {
    float3x3 m[7];
    float rad(int i) const { return 1.05 + 0.62 * float(i); }
    float ring(float3 p, int i) const {
        float3 q = m[i] * p;
        float R = rad(i), r = length(q.xz) - R, w = 0.075 + 0.012 * float(i), h = 0.15 + 0.022 * float(i);
        float2 b = abs(float2(r, q.y)) - float2(w, h);
        float d = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - 0.012;
        return max(d, 0.055 - length(float2(abs(r) - w - 0.02, q.y)));                       // a groove down both faces
    }
    float map(float3 p) const {
        float r = length(p), d = r - 0.42;
        for (int i = 0; i < 7; i++) {
            float near1 = abs(r - rad(i)) - 0.34;                                        // a ring lives in its own shell
            d = min(d, near1 > 0.12 ? near1 : ring(p, i));
        }
        float3 q = m[4] * p - float3(rad(4), 0.0, 0.0), k = m[6] * p + float3(rad(6), 0.0, 0.0), j = m[2] * p - float3(0.0, 0.0, rad(2));
        return min(d, min(length(q) - 0.30, min(length(k) - 0.40, length(j) - 0.20)));        // worlds
    }
};
static float3x3 asRot(float3 a, float t) { float c = cos(t), s = sin(t), k = 1.0 - c; return float3x3(float3(k * a.x * a.x + c, k * a.x * a.y + s * a.z, k * a.x * a.z - s * a.y), float3(k * a.x * a.y - s * a.z, k * a.y * a.y + c, k * a.y * a.z + s * a.x), float3(k * a.x * a.z + s * a.y, k * a.y * a.z - s * a.x, k * a.z * a.z + c)); }
static float3 asSky(float3 r) {
    float2 q = float2(atan2(r.z, r.x), r.y) * 46.0, f = fract(q) - 0.5;
    float h = hash21(floor(q)), n = epFbm(r.xy * 3.0 + r.z);
    float3 c = float3(0.004, 0.008, 0.022) + float3(0.018, 0.034, 0.085) * n * n + float3(0.10, 0.025, 0.07) * pow(n, 5.0) * 2.0;
    return c + step(0.93, h) * smoothstep(0.14, 0.0, length(f)) * 0.9 * h;
}
fragment float4 fs_astrolabe(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    AstroScene s;
    float b = u.beat, st = floor(b) + hzEase(fract(b) * 1.3);                                    // the whole train ticks
    for (int i = 0; i < 7; i++) {
        float k = float(i), g = gmod(k, 2.0) < 0.5 ? 1.0 : -1.0;
        float3 ax = normalize(float3(cos(k * 2.4), 0.25 * sin(k * 1.7), sin(k * 2.4)));
        float turns = i == 0 ? 2.0 : 1.0;
        s.m[i] = asRot(float3(0.0, 1.0, 0.0), g * st * TAU / 24.0) * asRot(ax, g * turns * st * TAU / 24.0);
    }
    float syz = exp(-gmod(b, 24.0) * 0.55) * step(0.5, b);
    float ang = 0.022 * b + 2.5 * u.mouse.x, el = 0.42 + 0.20 * sin(b * TAU / 48.0) + u.mouse.y, dist = 11.0 - 3.6 * smoothstep(0.0, 1.0, 0.5 - 0.5 * cos(b * TAU / 48.0));
    float3 ro = dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, float3(0.0), 0.18, 1.75);
    float3 col = asSky(rd), star = float3(1.0, 0.74, 0.42);
    float bb = dot(ro, rd), dd = bb * bb - dot(ro, ro) + 5.35 * 5.35;
    float t = -1.0;
    if (dd > 0.0) t = hzMarch(s, ro, rd, max(-bb - sqrt(dd), 0.05), -bb + sqrt(dd), 52, 0.98);
    if (t > 0.0) {
        float3 x = ro + rd * t;
        float r = length(x);
        if (r < 0.44) col = star * (3.0 + 5.0 * u.kick) * (0.8 + 0.4 * vnoise(x * 9.0 + u.time));
        else {
            float3 n = hzNormal(s, x, 0.004), l = -x / r, v = reflect(rd, n);
            int id = 0; float best = 9.0;
            for (int i = 0; i < 7; i++) { float d = abs(r - s.rad(i)) < 0.45 ? s.ring(x, i) : 9.0; if (d < best) { best = d; id = i; } }
            bool world = best > 0.02;
            float3 q = s.m[id] * x;
            float a = atan2(q.z, q.x) / TAU + 0.5, k = float(id);
            float sh = hzShadow(s, x + n * 0.02, l, 0.05, r - 0.55, 9, 14.0), ao = hzOcc(s, x, n, 0.12);
            float3 gold = gmod(k, 3.0) < 0.5 ? float3(1.0, 0.66, 0.25) : gmod(k, 3.0) < 1.5 ? float3(0.95, 0.82, 0.62) : float3(0.88, 0.42, 0.22);
            float tick = 72.0 + 24.0 * k, f = abs(fract(a * tick) - 0.5), five = abs(fract(a * tick / 6.0) - 0.5);        // graduation
            float mark = max(smoothstep(0.40, 0.46, f) * smoothstep(0.10, 0.12, abs(q.y)), smoothstep(0.46, 0.485, five) * smoothstep(0.03, 0.05, abs(q.y)));
            float fall = 7.5 / (1.0 + 0.55 * r * r), nl = max(dot(n, l), 0.0);
            float3 env = asSky(v) * 1.6 + star * pow(max(dot(v, l), 0.0), 24.0) * sh * fall * 1.2 + float3(0.10, 0.14, 0.22) * smoothstep(-0.2, 0.9, v.y) + float3(0.55, 0.62, 0.80) * smoothstep(0.80, 0.90, v.y);
            col = gold * (env * ao + star * nl * sh * fall * 0.30 * (0.7 + 0.8 * u.kick)) * (1.0 - 0.75 * mark);
            float g1 = floor(a * tick), pulse = ago(hist, 0.055 * k).x;
            col += mark * star * step(0.5, hash21(float2(floor(g1 / 6.0), k + floor(b)))) * pulse * pulse * 2.6;                     // the reading
            if (world) { float3 w = hash11(floor(r * 3.0)) > 0.5 ? float3(0.10, 0.30, 0.55) : float3(0.60, 0.26, 0.12); w *= 0.6 + 0.6 * fbm3(x * 5.0); col = w * (star * nl * fall * 0.9 * sh + 0.03) + float3(0.3, 0.5, 1.0) * pow(1.0 - max(dot(n, -rd), 0.0), 3.0) * 0.15; }
        }
    }
    float mid = length(ro + rd * max(-bb, 0.0)), front = t > 0.0 && t < -bb - 0.3 ? 0.25 : 1.0;
    col += star * front * (0.035 + 0.10 * u.kick + 0.35 * syz) / (0.06 + mid * mid) * (mid < 6.0 ? 1.0 - mid / 6.0 : 0.0);
    col += star * syz * 0.55 * exp(-abs(uv.y * cos(0.18) - uv.x * sin(0.18)) * 26.0) * exp(-abs(uv.x) * 0.9);
    return epOut(col);
}

// 70. MANIFESTO - a painting that argues with the drums. Thirteen boards hang in front of the canvas; every bar they
// take up a new composition, all solved exactly: boxes, bevels and the soft shadow each throws on everything behind it.
struct Board { float2 c, r, s; float z, d; int k; };                                               // centre, cos/sin, half size, height, thickness, colour
static float3 mfInk(int k) { return k == 0 ? float3(0.70, 0.022, 0.012) : k == 1 ? float3(0.014, 0.014, 0.018) : k == 2 ? float3(0.86, 0.52, 0.03) : k == 3 ? float3(0.016, 0.085, 0.33) : k == 4 ? float3(0.40, 0.40, 0.38) : float3(0.76, 0.72, 0.62); }
static Board mfBoard(int i, float bar) {
    float k = float(i), a = bar * 7.31 + k * 1.93;
    Board b;
    float h0 = hash11(a + 0.1), h1 = hash11(a + 3.7), h2 = hash11(a + 8.3), h3 = hash11(a + 5.9), dir = (hash11(bar * 3.3 + 0.9) - 0.5) * 1.6;
    float ang = dir + (h3 > 0.62 ? PI * 0.5 : 0.0) + 0.10 * (h2 - 0.5);
    b.c = float2(2.5 * (h0 - 0.5) * (0.8 + 0.5 * h2), 1.65 * (h1 - 0.5));
    b.r = float2(cos(ang), sin(ang));
    if (i == 0) { b.s = float2(0.62, 0.62) * (0.7 + 0.5 * h2); b.c *= 0.55; }
    else if (i == 1) { b.s = float2(0.95 + 0.4 * h2, 0.24); b.c *= 0.6; }
    else if (i < 5) b.s = float2(0.28 + 0.5 * h2, 0.05 + 0.13 * h0);
    else if (i < 9) b.s = float2(0.5 + 0.9 * h2, 0.012 + 0.010 * h0);
    else b.s = float2(0.05 + 0.08 * h2, 0.05 + 0.05 * h0);
    b.z = 0.10 + 0.062 * k + 0.04 * h1; b.d = i < 2 ? 0.045 : 0.028;
    b.k = 0;
    return b;
}
fragment float4 fs_manifesto(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float bar = floor(u.beat / 4.0), b = u.beat - 4.0 * bar;
    Board B[13];
    for (int i = 0; i < 13; i++) {
        float e = hzEase((b - 0.045 * float(i)) * 0.75);
        Board q = mfBoard(i, bar), p = q;
        if (b < 2.1) p = mfBoard(i, bar - 1.0); else e = 1.0;
        B[i].c = mix(p.c, q.c, e) + 0.05 * u.snare * (i > 8 ? normalize(q.c + 0.01) : float2(0.0));
        B[i].r = normalize(mix(p.r, q.r, e) + float2(1e-4, 0.0)); B[i].s = mix(p.s, q.s, e) * (i == 0 ? 1.0 + 0.07 * u.kick : 1.0);
        B[i].z = q.z + 0.55 * max(sin(PI * clamp((b - 0.045 * float(i)) * 1.6, 0.0, 1.0)), 0.0); B[i].d = q.d;
        int c = int(hash11(float(i) * 5.17 + 0.2) * 5.99);
        B[i].k = i == 0 ? 1 : i == 1 ? 0 : i == 2 ? 2 : i == 3 ? 3 : i < 9 ? (c == 5 ? 1 : c) : (gmod(float(i), 2.0) < 0.5 ? 0 : 1);
    }
    float sw = u.beat * TAU / 32.0, tilt = 0.55 * sin(sw) + 1.4 * u.mouse.x, el = 0.30 * sin(sw * 1.5 + 1.0) + u.mouse.y;
    float zoom = 1.0 + 0.32 * sin(sw * 0.5 + 0.4);
    float3 ta = float3(0.35 * sin(sw * 0.7), 0.12 * cos(sw), 0.3), ro = ta + 3.0 / zoom * float3(sin(tilt) * cos(el), sin(el), cos(tilt) * cos(el));
    float3 f = normalize(ta - ro), rr = normalize(cross(f, float3(0.12 * sin(sw), 1.0, 0.0))), up = cross(rr, f), rd = normalize(uv.x * rr + uv.y * up + 1.95 * f);
    // disc: the one thing that is not a rectangle
    float dbar = floor(u.beat / 8.0), dr = 0.36 + 0.05 * u.kick;
    float2 dc = mix(float2(1.7 * (hash11(dbar + 0.3) - 0.5), 1.0 * (hash11(dbar + 6.3) - 0.5)), float2(1.7 * (hash11(dbar + 1.3) - 0.5), 1.0 * (hash11(dbar + 7.3) - 0.5)), hzEase((u.beat - 8.0 * dbar) * 0.6));
    float best = -ro.z / min(rd.z, -1e-3), dz = 0.86;
    float3 n = float3(0.0, 0.0, 1.0), base = float3(0.76, 0.715, 0.61);
    int who = -1;
    for (int i = 0; i < 13; i++) {
        float2 r = B[i].r;
        float3 o = float3(r.x * (ro.x - B[i].c.x) + r.y * (ro.y - B[i].c.y), -r.y * (ro.x - B[i].c.x) + r.x * (ro.y - B[i].c.y), ro.z - B[i].z), d = float3(r.x * rd.x + r.y * rd.y, -r.y * rd.x + r.x * rd.y, rd.z);
        d += step(abs(d), float3(1e-5)) * 2e-5;
        float3 m = 1.0 / d, k = abs(m) * float3(B[i].s, B[i].d), t0 = -m * o - k, t1 = -m * o + k;
        float a = max(t0.x, max(t0.y, t0.z)), c = min(t1.x, min(t1.y, t1.z));
        if (a < c && a > 0.0 && a < best) {
            best = a; who = i; base = mfInk(B[i].k);
            float3 q = a <= t0.z ? float3(0.0, 0.0, -sign(d.z)) : a <= t0.x ? float3(-sign(d.x), 0.0, 0.0) : float3(0.0, -sign(d.y), 0.0);
            n = float3(r.x * q.x - r.y * q.y, r.y * q.x + r.x * q.y, q.z);
        }
    }
    float td = (dz - ro.z) / min(rd.z, -1e-3);
    if (td > 0.0 && td < best) { float2 q = (ro + rd * td).xy - dc; if (dot(q, q) < dr * dr) { best = td; who = 16; n = float3(0, 0, 1); base = mfInk(gmod(dbar, 2.0) < 0.5 ? 0 : 2); } }
    float3 x = ro + rd * best, l = normalize(float3(-0.52, 0.62, 0.95));
    float lit = 1.0, ao = 1.0;
    for (int i = 0; i < 13; i++) {                                                             // penumbra grows with the gap
        float gap = B[i].z - x.z;
        if (i == who || gap < 0.01) continue;
        float2 y = x.xy + l.xy / l.z * gap - B[i].c, q = abs(float2(B[i].r.x * y.x + B[i].r.y * y.y, -B[i].r.y * y.x + B[i].r.x * y.y)) - B[i].s;
        float w = 0.012 + 0.13 * gap;
        lit *= 1.0 - smoothstep(w, -w, q.x) * smoothstep(w, -w, q.y) * 0.92;
        y = x.xy - B[i].c; q = abs(float2(B[i].r.x * y.x + B[i].r.y * y.y, -B[i].r.y * y.x + B[i].r.x * y.y)) - B[i].s; w = 0.03 + 0.5 * gap;
        ao *= 1.0 - smoothstep(w, -w, q.x) * smoothstep(w, -w, q.y) * 0.45 / (1.0 + 6.0 * gap);
    }
    if (who != 16 && dz > x.z) { float gap = dz - x.z, w = 0.012 + 0.13 * gap; lit *= 1.0 - 0.92 * smoothstep(w, -w, length(x.xy + l.xy / l.z * gap - dc) - dr); }
    float brush = vnoise2(x.xy * float2(26.0, 210.0) + 9.0 * float(who)), crack = 0.0;
    if (who >= 0 && who < 13) { float2 y = x.xy - B[who].c; y = float2(B[who].r.x * y.x + B[who].r.y * y.y, -B[who].r.y * y.x + B[who].r.x * y.y); brush = vnoise2(y * float2(22.0, 190.0) + 9.0 * float(who)); }
    else { float2 w = x.xy * 150.0; crack = 0.10 * sin(w.x) * sin(w.y); }                                            // canvas weave
    base *= 0.84 + 0.26 * brush + crack;
    float nl = max(dot(n, l), 0.0), sp = pow(max(dot(n, normalize(l - rd)), 0.0), 40.0);
    float3 col = base * (float3(1.45, 1.36, 1.2) * nl * lit + float3(0.30, 0.34, 0.42) * ao) + float3(0.20) * sp * lit * (0.4 + brush);
    float wave = ago(hist, 0.16 * length(x.xy)).y;
    if (who < 0) col *= 1.0 + 0.10 * wave;
    float2 fr = abs(x.xy) - float2(3.3, 2.1);                                                     // past the canvas is the gallery wall
    if (who < 0 && max(fr.x, fr.y) > 0.0) col = float3(0.075, 0.072, 0.075) * (0.7 + 0.5 * nl) * smoothstep(-0.2, 0.7, max(fr.x, fr.y)) ;
    return epOut(col * 0.50);
}

// 71. TEN THOUSAND LANTERNS - paper lamps let go over a mountain lake. Twenty-six sheets of them drift up through the
// dark, the farthest barely stars; the flames breathe with the kick, near ones first, and the water keeps a copy.
static float3 lnField(float2 p, constant U& u, constant float4* hist, bool sharp) {      // p: ray direction as x/z, y/z
    float3 sum = float3(0.0);
    int n = sharp ? 26 : 13;
    float go = smoothstep(0.0, 30.0, u.beat);
    for (int i = 0; i < n; i++) {
        float k = sharp ? float(i) : float(i) * 2.0, z = 3.2 + 1.25 * k + 0.055 * k * k;
        float2 q = p * z + float2(0.030 * u.beat * (1.0 + 0.3 * sin(k)) + 5.7 * k, -(0.115 + 0.02 * sin(k * 2.1)) * u.beat);
        float2 cell = float2(1.75, 2.1), id = floor(q / cell), f = q - (id + 0.5) * cell;
        float h = hash21(id + 11.3 * k), g = hash21(id + 5.1 * k + 40.0);
        if (h > 0.07 + 0.20 * go) continue;
        f -= float2(0.52 * (g - 0.5) + 0.05 * sin(0.8 * u.time + 30.0 * h), 0.8 * (hash21(id + 3.0 * k + 9.0) - 0.5));
        float top = p.y * z + 0.9;                                                        // height over the water
        if (top - f.y < 0.2) continue;
        float s = 0.20, a = 0.12 * sin(u.time * 0.7 + 40.0 * g);
        f = float2(f.x + a * f.y, f.y - a * f.x) / s;
        float fire = 0.62 + 0.75 * ago(hist, 0.02 * k + 0.12 * h).x + 0.12 * sin(u.time * 11.0 + 50.0 * h), fog = exp(-z * 0.030);
        float w = 0.78 + 0.18 * f.y - 0.22 * f.y * f.y, px = 0.02 + 2.2 * z / (u.res.y * s);
        float body = smoothstep(px, -px, abs(f.x) - w) * smoothstep(px, -px, abs(f.y) - 1.0);
        float2 fl = f - float2(0.0, -0.78);
        float heat = exp(-dot(fl, fl) * 1.1), rib = 0.86 + 0.14 * cos(f.x / max(w, 0.2) * 9.4), rim = smoothstep(0.90, 0.98, abs(f.y));
        float3 paper = mix(float3(0.85, 0.16, 0.025), float3(1.0, 0.62, 0.22), heat) * (0.30 + 1.9 * heat) * rib * (1.0 - 0.6 * rim);
        sum += (paper * body * 1.5 + float3(1.0, 0.36, 0.09) * 0.035 / (0.35 + dot(f, f)) * smoothstep(5.0, 1.5, length(f))) * fire * fog;
    }
    return sum;
}
fragment float4 fs_lanterns(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float look = 0.10 + 0.34 * smoothstep(8.0, 60.0, u.beat) + 0.5 * u.mouse.y, zoom = 1.45;
    float2 p = uv / zoom + float2(0.05 * sin(u.beat * TAU / 64.0) + 0.4 * u.mouse.x, look);
    bool water = p.y < 0.0;
    float2 q = p;
    float dep = 1.0;
    if (water) {                                                                            // a bent mirror
        float z = 0.55 / max(-p.y, 0.004);
        float2 w = float2(p.x * z * 3.0, z * 2.2);
        float n = epFbm(w * float2(0.8, 1.0) + float2(0.0, 0.35 * u.time)), m = vnoise2(w * float2(2.2, 5.0) - float2(0.0, 0.8 * u.time));
        float ring = ago(hist, 0.02 * z + 0.02).x;
        q = float2(p.x + 0.035 * (n - 0.5), -p.y * (1.0 + 0.9 * (m - 0.5) + 0.12 * ring) + 0.04 * (n - 0.5));
        q.y = max(q.y, 0.001); dep = 0.52;
    }
    float3 col = mix(float3(0.055, 0.050, 0.115), float3(0.004, 0.007, 0.022), smoothstep(0.0, 0.75, q.y));
    float2 sg = q * 85.0; float st = hash21(floor(sg));
    col += step(0.975, st) * smoothstep(0.25, 0.0, length(fract(sg) - 0.5)) * 0.35 * st * smoothstep(0.1, 0.4, q.y);
    float glow = 0.35 + 0.65 * smoothstep(0.0, 30.0, u.beat);
    for (int i = 0; i < 3; i++) {                                                          // three ranges, lit from the lake
        float k = float(i), h = 0.21 - 0.055 * k + (0.17 - 0.03 * k) * (ikRidge(q.x * (0.8 + 0.4 * k) + 2.0 * k, 3.0 + k) - 0.5);
        float m = smoothstep(-0.0015, 0.0015, h - q.y), snow = smoothstep(0.45, 0.65, vnoise2(float2(q.x * 26.0 + q.y * 30.0, q.y * 40.0))) * smoothstep(0.10, 0.0, h - q.y);
        float3 c = mix(float3(0.020, 0.024, 0.050), float3(0.006, 0.006, 0.012), k * 0.5) + float3(0.08, 0.09, 0.13) * snow * (1.0 - 0.4 * k) + float3(0.20, 0.065, 0.018) * exp(-q.y * 11.0) * glow * (0.55 + 0.45 * u.kick);
        col = mix(col, c, m);
    }
    col += lnField(q, u, hist, !water);
    col *= dep;
    if (water) {
        col += float3(0.004, 0.006, 0.014);
        float2 b = (uv - float2(-0.42 + 0.010 * u.beat, (0.0 - look) * zoom - 0.10)) / 0.12;                     // one small boat, for scale
        float hull = max(max(abs(b.x) - 1.0 + 0.55 * max(-b.y, 0.0) * 1.0, b.y - 0.10 - 0.16 * b.x * b.x), -b.y - 0.22);
        float man = min(length((b - float2(-0.30, 0.52)) * float2(1.0, 1.0)) - 0.085, max(abs(b.x + 0.30) - 0.10 - 0.05 * (0.4 - b.y), abs(b.y - 0.22) - 0.24));
        col = mix(col, float3(0.0015), smoothstep(0.03, -0.01, min(hull, man)));
        col += float3(1.0, 0.45, 0.12) * 0.045 * (0.7 + 0.8 * u.kick) / (0.03 + dot(b - float2(0.35, 0.28), b - float2(0.35, 0.28)));
    }
    return epOut(col * 1.15);
}
