// Ten forces (108-117): weight, flocks, reflection, water, demolition, spin and time. One idea of geometry each.

// Shadows of things as tall as these: the steps may grow with the distance, which hzShadow does not allow.
template <typename S> static float ffShadow(thread const S& s, float3 p, float3 l, float t, float far, int n, float soft) {
    float r = 1.0;
    for (int i = 0; i < n && t < far; i++) { float d = s.map(p + l * t); r = min(r, soft * d / t); if (r < 0.01) break; t += clamp(d, 0.04 + 0.004 * t, 9.0); }
    r = clamp(r, 0.0, 1.0); return r * r * (3.0 - 2.0 * r);
}

// 108. QUARRY - a marble mountain, taken away in blocks until it is a hole. Every column of stone is found by walking
// the grid cell by cell, so each edge is exact and there is nothing to march.
struct QuarryScene {
    float beat;
    float height(float2 id) const {
        float2 c = id - float2(0.5); float r = max(abs(c.x + 0.35 * c.y), abs(c.y - 0.35 * c.x)) * 0.86, w = 4.6;
        float one = hash21(id * 1.7), v = (r + 2.3 * hash21(floor(id / float2(5.0, 4.0)) * 1.3 + 5.0) + 0.22 * one - 7.5 - 0.105 * beat) / w, k = floor(v), f = v - k;
        return clamp((k + hzEase(f * 6.0)) * 3.0, -1.0, 60.0) + step(0.955, one);
    }
    // t, or -1. n is the face, h the height of the column that was hit, open the floor in front of a wall.
    float trace(float3 ro, float3 rd, int steps, thread float3& n, thread float2& cell, thread float& open) const {
        float2 id = floor(ro.xz), sg = float2(rd.x < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0), inv = 1.0 / max(abs(rd.xz), float2(1e-5));
        float2 nx = float2(rd.x < 0.0 ? ro.x - id.x : id.x + 1.0 - ro.x, rd.z < 0.0 ? ro.z - id.y : id.y + 1.0 - ro.z) * inv;
        float t = 0.0; n = float3(0.0, 1.0, 0.0); open = -1.0; float3 face = n;
        for (int i = 0; i < steps; i++) {
            float h = height(id), y0 = ro.y + rd.y * t, t1 = min(nx.x, nx.y);
            if (y0 < h && i > 0) { n = face; cell = id; return t; }
            if (rd.y < 0.0 && ro.y + rd.y * t1 < h) { n = float3(0.0, 1.0, 0.0); cell = id; open = h; return (h - ro.y) / rd.y; }
            if (rd.y > 0.0 && y0 > 40.0) return -1.0;
            open = h; t = t1;
            if (nx.x < nx.y) { nx.x += inv.x; id.x += sg.x; face = float3(-sg.x, 0.0, 0.0); } else { nx.y += inv.y; id.y += sg.y; face = float3(0.0, 0.0, -sg.y); }
        }
        return -1.0;
    }
};
static float3 qrStone(thread const QuarryScene& s, float3 x, float3 n, float2 id, float open, float sh, float3 l) {
    float ao = 1.0; float2 f = x.xz - floor(x.xz);
    if (n.y > 0.5) {
        f = x.xz - id;
        for (int k = 0; k < 4; k++) { float2 d = k == 0 ? float2(1.0, 0.0) : k == 1 ? float2(-1.0, 0.0) : k == 2 ? float2(0.0, 1.0) : float2(0.0, -1.0); float up = s.height(id + d) - x.y, e = k == 0 ? 1.0 - f.x : k == 1 ? f.x : k == 2 ? 1.0 - f.y : f.y; ao *= 1.0 - 0.55 * smoothstep(0.0, 1.5, up) * exp(-e * 2.2); }
    } else ao = 1.0 - 0.6 * exp(-max(x.y - open, 0.0) * 0.8);
    float along = abs(n.x) > 0.5 ? x.z : x.x, vein = vnoise(x * float3(0.33, 0.8, 0.33) + 2.6 * vnoise(x * 0.21));
    float3 base = float3(0.60, 0.585, 0.545) * (0.80 + 0.22 * hash31(float3(id, floor(x.y)))) * (1.0 - 0.30 * smoothstep(0.47, 0.50, vein) * smoothstep(0.54, 0.51, vein));
    if (n.y < 0.5) { base *= 0.90 + 0.10 * step(0.5, fract(x.y * 6.0 + 0.2 * hash21(id))); float g = min(abs(fract(x.y) - 0.5), abs(fract(along) - 0.5)); (void)g; base *= 1.0 - 0.55 * smoothstep(0.465, 0.485, max(abs(fract(x.y) - 0.5), abs(fract(along) - 0.5))); }
    else base *= 1.0 - 0.45 * smoothstep(0.465, 0.485, max(abs(f.x - 0.5), abs(f.y - 0.5)));
    return clLit(base, n, l, sh, ao, 0.78);
}
fragment float4 fs_quarry(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    QuarryScene s; s.beat = u.beat + 0.4 * u.kick;
    float cut = gmod(floor(u.beat / 16.0), 3.0), a = 0.35 + u.beat * 0.020 + 1.3 * cut + 0.8 * u.mouse.x;
    float3 ro = cut < 0.5 ? float3(33.0 * cos(a), 36.0, 33.0 * sin(a)) : cut < 1.5 ? float3(7.5 * cos(a), 4.6, 7.5 * sin(a)) : float3(6.0 * cos(a), 45.0, 6.0 * sin(a));
    float3 ta = cut < 0.5 ? float3(0.0, 2.0, 0.0) : cut < 1.5 ? float3(-14.0 * cos(a), 12.0 + 6.0 * u.mouse.y, -14.0 * sin(a)) : float3(-2.0 * cos(a), 0.0, -2.0 * sin(a));
    if (cut > 0.5 && cut < 1.5) ro.y = max(ro.y, s.height(floor(ro.xz)) + 1.6);
    float3 rd = camRay(uv, ro, ta, 0.0, cut < 0.5 ? 1.25 : 0.95), l = normalize(float3(-0.50, 0.66, 0.40)), sky = clSky(rd.y, 1.05), col = sky, n, m; float2 id, id2; float open, op2;
    float t = s.trace(ro, rd, 74, n, id, open);
    float3 lift = float3(3.5 * sin(u.beat * PI / 16.0), 4.0 + 1.25 * gmod(u.beat, 16.0), 2.5 * cos(u.beat * PI / 16.0)), hs = float3(1.0, 1.0, 1.6), bn;   // the one on the hook
    if (t > 0.0) {
        float3 x = ro + rd * t; bool pool = n.y > 0.5 && x.y < 0.02;
        float3 e = x + n * 0.01, q; float sh = s.trace(e, l, 18, q, id2, op2) > 0.0 ? 0.0 : 1.0; if (sh > 0.0 && wkBox(e, l, lift - hs, lift + hs, q) < 1e4) sh = 0.0;
        if (pool) {                                                                                      // rain water at the bottom
            float2 w = float2(vnoise2(x.xz * 3.0 + u.beat * 0.4), vnoise2(x.zx * 3.0 - u.beat * 0.4)) - 0.5; m = normalize(float3(w.x * 0.05, 1.0, w.y * 0.05));
            float3 r = reflect(rd, m); r.y = abs(r.y); float tr = s.trace(e, r, 20, q, id2, op2), fr = 0.04 + 0.96 * pow(1.0 - max(dot(m, -rd), 0.0), 5.0);
            float3 y = e + r * max(tr, 0.0); col = float3(0.012) + (tr > 0.0 ? qrStone(s, y, q, id2, op2, 0.6, l) : clSky(r.y, 1.0)) * (0.16 + 0.84 * fr);
        } else col = qrStone(s, x, n, id, open, sh, l);
        if (n.y > 0.5 && !pool) {                                                                        // a few at work, one step per beat
            float2 f = x.xz - id - 0.5; if (hash21(id * 3.1 + 7.0) > 0.93) col *= 1.0 - 0.85 * smoothstep(0.16, 0.10, length(f - 0.18 * sin(u.beat * PI + id)));
        }
        col = mix(sky, col, exp(-pow(t * 0.0102, 2.6)));
    } else t = 1e5;
    float tb = wkBox(ro, rd, lift - hs, lift + hs, bn);
    if (tb < t) { t = tb; col = clLit(RED * 1.25, bn, l, 1.0, 1.0, 1.0) * (0.92 + 0.08 * step(0.5, fract((ro.y + rd.y * tb) * 5.0))); }
    for (int i = 0; i < 4; i++) {                                                                        // its ropes, up out of the picture
        float3 a0 = lift + float3(i & 1 ? 0.9 : -0.9, 1.0, i & 2 ? 1.5 : -1.5), d = normalize(lift + float3(0.0, 7.0, 0.0) - a0); if (i == 3) { a0 = lift + float3(0.0, 1.0, 0.0); d = float3(0.0, 1.0, 0.0); }
        float3 w = a0 - ro; float k = dot(rd, d), dn = max(1.0 - k * k, 1e-4), tc = (dot(w, rd) - k * dot(w, d)) / dn, sc = (k * dot(w, rd) - dot(w, d)) / dn, mx = i == 3 ? 90.0 : 7.0; sc = clamp(sc, 0.0, mx); tc = dot(a0 + d * sc - ro, rd);
        if (tc > 0.0 && tc < t) { float g = length(a0 + d * sc - ro - rd * tc), px = 0.0011 * tc; col = mix(col, INK, smoothstep(0.035 + px, 0.035, g)); }
    }
    return epOut(col);
}

// 109. STARLINGS - thirty thousand birds and not one of them in charge. Forty sheets of sky, each bird in its own cell;
// how many there are is a cloud that folds over itself, and the kick runs through it as a wave of turning wings.
static float slCloud(float3 p, float b) {
    float w = b * TAU / 32.0;
    p.x -= 9.0 * sin(w); p.y -= 14.5 + 2.5 * sin(w * 2.0 + 1.0);
    float tw = 0.9 * sin(w * 1.5 + p.x * 0.10); p.yz = rot2(tw) * p.yz; p.y += 2.6 * sin(p.x * 0.19 + w * 3.0) + 1.2 * sin(p.z * 0.3 - w * 2.0);
    float neck = 0.45 + 0.55 * smoothstep(0.0, 8.0, abs(p.x + 6.0 * sin(w * 2.0)));                      // it splits, nearly, and thinks better of it
    float3 q = p / float3(23.0, 8.4 * neck, 10.5 * neck); float d = 1.0 - dot(q, q);
    return d <= 0.0 ? 0.0 : smoothstep(0.0, 0.5, d) * (0.22 + 0.78 * smoothstep(0.26, 0.60, vnoise(p * float3(0.17, 0.30, 0.20) + float3(-w * 5.0, 0.0, w * 3.0))));
}
fragment float4 fs_starlings(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = gmod(floor(u.beat / 16.0), 2.0); float3 ro = float3(4.0 * sin(u.beat * 0.03), 1.7, cut < 0.5 ? -33.0 : -25.0), rd = camRay(uv, ro, float3(6.0 * u.mouse.x + (cut < 0.5 ? 0.0 : 6.0 * sin(u.beat * TAU / 32.0)), cut < 0.5 ? 10.5 : 12.0 + 4.0 * u.mouse.y, 0.0), 0.0, cut < 0.5 ? 1.35 : 1.5);
    float3 r = rd; float wet = 0.0, tw = 1e5;
    if (rd.y < 0.0) { tw = -ro.y / rd.y; float2 q = ro.xz + rd.xz * tw; float k = 0.10 / (1.0 + 0.03 * tw); r.x += k * (vnoise2(q * float2(0.7, 2.2) + u.beat * 0.3) - 0.5); r.y = -rd.y + k * 0.8 * (vnoise2(q * float2(0.9, 3.1) - u.beat * 0.25) - 0.5); r.y = max(r.y, 0.0008); r = normalize(r); wet = 1.0; }
    float3 o = wet > 0.5 ? float3(ro.x, -ro.y, ro.z) : ro;                                               // the lagoon: the same sky, from underneath
    float3 col = mix(float3(0.80, 0.765, 0.68), float3(0.34, 0.338, 0.325), smoothstep(-0.02, 0.62, r.y)); col *= 0.92 + 0.16 * epFbm(float2(r.x * 2.2, r.y * 9.0) + 3.0);
    float2 sd = float2(r.x / r.z + 0.40, r.y / r.z - 0.105); float sun = length(sd), px = 1.6 / u.res.y; col = mix(col, RED * 1.75, smoothstep(px, -px, sun - 0.085)); col += float3(0.09, 0.03, 0.015) * exp(-sun * 5.0);
    float hill = 0.018 + 0.020 * vnoise2(float2(r.x / r.z * 5.0, 1.0)) + 0.010 * vnoise2(float2(r.x / r.z * 60.0, 4.0)); col = mix(col, float3(0.115, 0.113, 0.108), smoothstep(px, -px, r.y / r.z - hill));
    float ink = 0.0, thick = 0.0;
    if (r.z > 0.05) for (int i = 0; i < 40; i++) {
        float z = -13.0 + 0.66 * float(i) , t = (z - o.z) / r.z; float3 p = o + r * t; if (t < 1.0 || p.y < 0.6 || p.y > 30.0) continue;
        float si = float(i), c = 0.42; float2 g = p.xy / c + float2(-2.6 * u.beat * (1.0 + 0.10 * sin(si * 2.0)) + si * 7.3, 0.9 * sin(u.beat * 0.5 + si) + si * 3.7), id = floor(g), f = g - id - 0.5; float h = hash21(id + si * 17.0);
        float3 at = float3(p.xy - f * c, z); float dens = slCloud(at, u.beat); thick += dens;
        if (dens * 0.92 < h) continue;
        float wave = ago(hist, 0.045 * length(at - float3(-12.0, 11.0, 0.0))).x, a = (hash11(h * 91.0) - 0.5) * 1.2 + 0.5 * sin(u.beat * 0.4 + at.x * 0.2); f -= (float2(hash11(h * 37.0), hash11(h * 57.0)) - 0.5) * 0.62; f = rot2(a) * f;
        float flap = sin(u.beat * TAU * 2.0 + h * 40.0), span = 0.30 + 0.12 * wave, ax = abs(f.x), body = max(abs(f.y - (0.45 * flap) * ax + 0.05) - (0.062 + 0.10 * wave) * (1.0 - ax / span) - 0.012, ax - span), e = max(1.1 * t / (u.res.y * c * 0.5), 0.02);
        ink = max(ink, smoothstep(e, -e * 0.4, body) * (0.75 + 0.25 * wave) * (1.0 - 0.006 * t));
    }
    col = mix(col * exp(-thick * 0.045), INK, ink);
    if (wet > 0.5) { col *= mix(0.62, 0.90, exp(-tw * 0.02)); col = mix(col, col * 0.55, smoothstep(9.0, 2.0, tw)); }
    for (int i = 0; i < 3; i++) {                                                                        // reeds
        float k = float(i), sc = 26.0 - 6.0 * k, x = uv.x * sc + 40.0 * k + 0.6 * u.beat * 0.02, id = floor(x), h = hash11(id * 1.7 + k * 9.0), y = uv.y + 1.02, top = (0.22 + 0.42 * h * h) * (0.7 + 0.22 * k), sway = 0.20 * sin(u.beat * PI / 4.0 + h * 5.0 + 0.2 * id) * y * y * 3.0;
        if (h > 0.45 && y < top) { float d = abs(x - id - 0.5 - (h - 0.7) * y - sway) - 0.050 * (1.0 - y / top) - 0.010 - 0.075 * smoothstep(0.80, 0.84, y / top) * smoothstep(0.97, 0.93, y / top); col = mix(col, INK * 1.3, smoothstep(sc * px, -sc * px * 0.5, d)); }
    }
    return epOut(col);
}

static float mrCap(float3 ro, float3 rd, float3 a, float3 b, float r) {                                // capsule, first hit or 1e5
    float3 ba = b - a, oa = ro - a; float bb = dot(ba, ba), bd = dot(ba, rd), bo = dot(ba, oa), A = bb - bd * bd, B = bb * dot(rd, oa) - bo * bd, C = bb * dot(oa, oa) - bo * bo - r * r * bb, h = B * B - A * C;
    if (h < 0.0) return 1e5;
    float t = (-B - sqrt(h)) / max(A, 1e-6), y = bo + t * bd; if (y > 0.0 && y < bb) return t > 0.0 ? t : 1e5;
    float3 oc = y <= 0.0 ? oa : ro - b; B = dot(rd, oc); C = dot(oc, oc) - r * r; h = B * B - C; if (h < 0.0) return 1e5; t = -B - sqrt(h); return t > 0.0 ? t : 1e5;
}

// 110. FIVE FINGERS - somebody is bored. The hand is as big as a church and drums on the square: little finger, ring,
// middle, index, four sixteenths, then the thumb on the snare. The people go up when it comes down.
static float ffCone(float3 p, float3 a, float3 b, float ra, float rb) { float3 d = b - a; p -= a; float h = clamp(dot(p, d) / dot(d, d), 0.0, 1.0); return length(p - d * h) - mix(ra, rb, h); }
static float ffMin(float a, float b, float k) { float h = max(k - abs(a - b), 0.0) / k; return min(a, b) - h * h * k * 0.25; }
struct HandScene {
    float2 eye;
    float3 k[5], j[5], m[5], e[5]; float hop, beat; constant float4* hist;
    float hand(float3 p) const {
        float far = max(max(abs(p.x - 1.4) - 9.4, p.y - 16.0), max(p.z - 12.0, -26.0 - p.z)); if (far > 2.5) return far;      // nothing of it is outside this box
        float d = ffCone(p, float3(-3.2, 5.0, -7.0), float3(-3.9, 6.0, 0.2), 1.75, 1.05);                // back of the hand
        d = ffMin(d, ffCone(p, float3(-0.6, 5.3, -7.5), float3(-1.3, 6.5, 0.3), 1.8, 1.1), 1.1);
        d = ffMin(d, ffCone(p, float3(1.6, 5.2, -7.2), float3(1.5, 6.5, 0.2), 1.75, 1.1), 1.1);
        d = ffMin(d, ffCone(p, float3(2.6, 4.7, -7.0), float3(3.9, 6.1, 0.0), 1.75, 1.1), 1.1);
        d = ffMin(d, ffCone(p * float3(0.85, 1.0, 1.0), float3(0.0, 5.0, -8.0), float3(0.0, 9.5, -24.0), 2.5, 3.2), 1.6);
        float fb = max(-7.6 - p.z, max(p.y - 10.5, abs(p.x - 1.4) - 9.4)); if (fb > 1.5) return min(d, fb);
        for (int i = 0; i < 5; i++) {
            float w = i == 4 ? 1.12 : i == 0 ? 0.80 : 0.96;
            float f = ffCone(p, k[i], j[i], 1.05 * w, 0.88 * w); f = ffMin(f, ffCone(p, j[i], m[i], 0.86 * w, 0.76 * w), 0.35); f = ffMin(f, ffCone(p, m[i], e[i], 0.76 * w, 0.62 * w), 0.30);
            d = ffMin(d, f, 0.75);
        }
        return d;
    }
    float map(float3 p) const { return hand(p); }
    float3 one(float2 id) const {                                                  // who stands in this cell: x, z and how high off the ground; z < -9 = nobody
        float2 c = float2(2.1), w = (id + 0.5) * c; float h = hash21(id * 1.9 + 3.0); if (h < 0.42 || length(w - eye) < 5.5) return float3(0.0, 0.0, -10.0);
        float up = dot(ago(hist, 0.028 * length(w - float2(0.0, 4.0))).xy, float2(1.0, 0.8)); return float3(w + (float2(hash11(h * 71.0), hash11(h * 31.0)) - 0.5) * 0.9, max(3.3 * up * (1.0 - up), 0.0));
    }
    float crowd(float3 ro, float3 rd, float t0, float t1, int steps, thread float3& n, thread float2& cell) const {      // cell by cell, each one a body and a head
        float a = (2.6 - ro.y) / rd.y, b = -ro.y / rd.y; if (abs(rd.y) > 1e-4) { t0 = max(t0, min(a, b)); t1 = min(t1, max(a, b)); } else if (ro.y > 2.6) return 1e5;
        if (t0 >= t1) return 1e5;
        float2 o = (ro.xz + rd.xz * t0) / 2.1, d = rd.xz / 2.1, id = floor(o), sg = float2(d.x < 0.0 ? -1.0 : 1.0, d.y < 0.0 ? -1.0 : 1.0), inv = 1.0 / max(abs(d), float2(1e-5)), nx = float2(d.x < 0.0 ? o.x - id.x : id.x + 1.0 - o.x, d.y < 0.0 ? o.y - id.y : id.y + 1.0 - o.y) * inv;
        for (int i = 0; i < steps; i++) {
            float3 m = one(id); if (m.z > -9.0) { float3 A = float3(m.x, 0.15 + m.z, m.y), B = A + float3(0.0, 0.50, 0.0), H = A + float3(0.0, 0.77, 0.0); float t = mrCap(ro, rd, A, B, 0.128), q = mrCap(ro, rd, H, H + float3(0.0, 0.02, 0.0), 0.088); float h = min(t, q); if (h < t1) { float3 x = ro + rd * h; n = q < t ? normalize(x - H) : normalize(x - A - float3(0.0, clamp(x.y - A.y, 0.0, 0.5), 0.0)); cell = id; return h; } }
            if (min(nx.x, nx.y) + t0 > t1) return 1e5;
            if (nx.x < nx.y) { nx.x += inv.x; id.x += sg.x; } else { nx.y += inv.y; id.y += sg.y; }
        }
        return 1e5;
    }
};
fragment float4 fs_fingers(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    HandScene s; s.hist = hist; s.beat = u.beat; s.hop = 0.0; s.eye = float2(0.0);
    for (int i = 0; i < 5; i++) {
        float x = i == 4 ? 0.0 : -3.9 + 2.55 * float(i), len = i == 0 ? 0.80 : i == 1 ? 0.96 : i == 2 ? 1.04 : 0.98;
        float f = i == 4 ? fract((u.beat - 1.0) * 0.5) * 2.0 : fract((u.beat - 0.25 * float(i)) * 0.5) * 2.0, up = smoothstep(0.35, 1.3, f) * (1.0 - smoothstep(1.80, 2.0, f)); up += 0.10 * up * sin(u.beat * PI + float(i));   // strikes at 0
        if (i == 4) { s.k[4] = float3(3.4, 4.6, -5.8); s.j[4] = float3(6.6, 3.6 + 1.0 * up, -2.9); s.m[4] = float3(8.0, 2.0 + 2.6 * up, 0.0); s.e[4] = float3(8.3, 0.70 + 3.6 * up, 2.4); }
        else { s.k[i] = float3(x, i == 0 ? 6.0 : 6.5, 0.2); s.j[i] = float3(x * 1.14, 6.9 + 1.7 * up, 4.0 * len); s.m[i] = float3(x * 1.20, 3.6 + 3.3 * up, 6.5 * len + 0.8 * up); s.e[i] = float3(x * 1.22, 0.62 + 5.2 * up, 7.5 * len + 1.7 * up); }
    }
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-11.0 + 0.5 * b, 2.4, 19.5) : cut < 1.5 ? float3(17.0, 1.7, 13.0 - 0.3 * b) : float3(-9.0 + 0.4 * b, 22.0, 20.0), ta = cut < 0.5 ? float3(-0.2, 4.9, 0.0) : cut < 1.5 ? float3(-1.0, 3.4, 3.4) : float3(0.0, 2.0, 1.5);
    ro.xz += 6.0 * u.mouse; ro.y += 0.10 * u.kick; s.eye = ro.xz;
    float3 rd = camRay(uv, ro, ta, 0.0, 1.35), l = normalize(float3(0.60, 0.62, 0.42)), sky = clSky(rd.y, 1.15), col = sky;
    float3 iv = 1.0 / (rd + float3(1e-6)), b0 = (float3(-8.1, 0.0, -26.1) - ro) * iv, b1 = (float3(10.9, 16.1, 12.1) - ro) * iv, lo = min(b0, b1), hi = max(b0, b1); float ta0 = max(max(lo.x, max(lo.y, lo.z)), 0.1), ta1 = min(hi.x, min(hi.y, hi.z)), t = ta0 < ta1 ? hzMarch(s, ro, rd, ta0, ta1, 58, 0.94) : -1.0;
    float2 who = float2(0.0), w2; float3 mn = float3(0.0, 1.0, 0.0), m2; if (t < 0.0) t = 1e5; bool hnd = t < 1e4; float tc = s.crowd(ro, rd, 0.3, min(t, 95.0), 56, mn, who); bool man = tc < t; if (man) { t = tc; hnd = false; }
    if (!man && !hnd) t = rd.y < -0.002 ? min(-ro.y / rd.y, 500.0) : -1.0;
    if (t > 0.0) {
        float3 x = ro + rd * t; bool fl = !hnd && !man; float3 n = fl ? float3(0.0, 1.0, 0.0) : man ? mn : hzNormal(s, x, 0.012), e = x + n * 0.05;
        float3 li = 1.0 / l, c0 = (float3(-8.1, 0.0, -26.1) - e) * li, c1 = (float3(10.9, 16.1, 12.1) - e) * li, cl = min(c0, c1), ch = max(c0, c1); float s0 = max(max(cl.x, max(cl.y, cl.z)), 0.12), s1 = min(ch.x, min(ch.y, ch.z)), sh = s0 < s1 ? hzShadow(s, e, l, s0, min(s1, 24.0), 15, 11.0) : 1.0; if (!hnd && t < 70.0 && s.crowd(e, l, 0.05, 4.0, 3, m2, w2) < 1e4) sh = 0.0;
        float ao = hnd ? hzOcc(s, x, n, 0.8) : clamp(0.45 + 0.55 * smoothstep(0.0, 1.6, s.hand(x)), 0.0, 1.0); float3 base = PAPER * 0.62;
        if (fl) {
            float2 g = abs(fract(x.xz / 2.1 + float2(0.5 * gmod(floor(x.z / 2.1), 2.0), 0.0)) - 0.5); base *= (0.90 + 0.14 * hash21(floor(x.xz / 2.1))) * (1.0 - 0.35 * smoothstep(0.475, 0.49, max(g.x, g.y)) * exp(-t * 0.02));
            for (int i = 0; i < 5; i++) { float2 q = x.xz - s.e[i].xz; float r = length(q), a = r > 1e-3 ? atan2(q.y, q.x) : 0.0, cr = abs(sin(a * 3.5 + 2.2 * vnoise2(q * 0.8 + float(i) * 9.0))) * r; base *= 1.0 - 0.75 * smoothstep(0.10, 0.02, cr) * smoothstep(4.2, 0.8, r); }   // the paving has had enough
        } else if (man) base = hash21(who + 5.0) > 0.94 ? RED * 1.2 : INK * 1.6;
        else {
            base = float3(0.30, 0.292, 0.272); base *= 0.86 + 0.20 * vnoise(x * float3(1.3, 1.3, 1.3)) ;
            for (int i = 0; i < 5; i++) { float3 q = x - s.j[i]; float r = length(q); base *= 1.0 - 0.30 * smoothstep(1.35, 0.9, r) * smoothstep(0.35, 0.0, n.z) * smoothstep(0.2, 0.7, abs(sin(q.z * 9.0 + 0.6 * sin(q.x * 3.0))));      // knuckle creases
                float3 a = normalize(s.e[i] - s.m[i]), v = x - s.e[i]; float up = i == 4 ? 0.45 : 0.62, al = dot(v, a); float3 sd = normalize(cross(a, i == 4 ? float3(0.3, 0.9, 0.2) : float3(0.0, 0.5, 1.0))), nl = normalize(cross(sd, a)); if (nl.z < 0.0 && i != 4) nl = -nl; float lat = dot(v, sd); if (dot(v, nl) > 0.28 * up && abs(lat) < 0.42 && al > -0.55 && al < 0.45 + 0.1 * (1.0 - lat * lat * 5.0)) base = RED * 1.15; }
        }
        col = clLit(base, n, l, sh, ao, 0.95); if (!fl && !man) col += float3(0.05) * pow(max(dot(n, normalize(l - rd)), 0.0), 18.0) * sh;
        col = mix(sky, col, exp(-pow(t * 0.0150, 2.2)));
    }
    return epOut(col);
}

// 111. MIRROR ROOM - one person, one lamp, and three to six walls of glass. The ray is really reflected, twenty times over;
// every other person in the picture is him.
fragment float4 fs_mirrors(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = gmod(floor(u.beat / 16.0), 4.0), N = cut < 0.5 ? 4.0 : cut < 1.5 ? 3.0 : cut < 2.5 ? 6.0 : 5.0, R = 3.4, H = 4.2, b = gmod(u.beat, 16.0);
    float wa = u.beat * PI / 16.0 + cut, st = u.beat * PI; float3 man = float3(1.15 * cos(wa), 0.0, 1.15 * sin(wa)), fw = float3(-sin(wa), 0.0, cos(wa)), sd = float3(fw.z, 0.0, -fw.x);
    float ca = wa + 2.7 + 0.03 * b; float3 ro = float3(2.0 * cos(ca), 1.65 + 0.9 * step(2.5, cut), 2.0 * sin(ca)); if (cut > 0.5 && cut < 1.5) ro *= float3(0.75, 1.0, 0.75);
    float3 rd = camRay(uv, ro, float3(-0.35 * ro.x + 2.0 * u.mouse.x, 1.55 + u.mouse.y, -0.35 * ro.z), 0.0, 0.85), lamp = float3(0.0, 3.35, 0.0);
    float sw = 0.38 * sin(st), aw = 0.30 * sin(st); float3 hip = man + float3(0.0, 0.92, 0.0), neck = man + float3(0.0, 1.46, 0.0), f0 = hip + fw * sw * 1.1 + sd * 0.10 - float3(0.0, 0.86, 0.0), f1 = hip - fw * sw * 1.1 - sd * 0.10 - float3(0.0, 0.86, 0.0), h0 = neck - fw * aw + sd * 0.27 - float3(0.0, 0.56, 0.0), h1 = neck + fw * aw - sd * 0.27 - float3(0.0, 0.56, 0.0);
    float3 col = float3(0.0), mul = float3(1.0); float far = 0.0;
    for (int i = 0; i < 20; i++) {
        float tw = 1e5; float2 wn = float2(1.0, 0.0);
        for (int k = 0; k < int(N); k++) { float2 n = float2(cos(TAU * (float(k) + 0.5) / N), sin(TAU * (float(k) + 0.5) / N)); float dn = dot(rd.xz, n), t = (R - dot(ro.xz, n)) / dn; if (dn > 1e-5 && t < tw) { tw = t; wn = n; } }
        float tf = rd.y < 0.0 ? -ro.y / rd.y : (H - ro.y) / max(rd.y, 1e-5), t = min(tw, tf); int what = tf < tw ? 1 : 0;
        float2 mo = man.xz - ro.xz; float2 hd = normalize(rd.xz + float2(1e-6)); float off = abs(mo.x * hd.y - mo.y * hd.x);
        float3 c0 = float3(0.0), c1 = c0; float rr = 0.1;
        if (off < 0.62) {                                                                                // him
            float q = mrCap(ro, rd, hip + float3(0.0, 0.10, 0.0), neck - float3(0.0, 0.10, 0.0), 0.165); if (q < t) { t = q; what = 2; c0 = hip + float3(0.0, 0.10, 0.0); c1 = neck - float3(0.0, 0.10, 0.0); rr = 0.165; }
            q = mrCap(ro, rd, neck + float3(0.0, 0.19, 0.0), neck + float3(0.0, 0.23, 0.0), 0.115); if (q < t) { t = q; what = 3; c0 = neck + float3(0.0, 0.19, 0.0); c1 = neck + float3(0.0, 0.23, 0.0); rr = 0.115; }
            q = mrCap(ro, rd, hip + sd * 0.08, f0, 0.080); if (q < t) { t = q; what = 3; c0 = hip + sd * 0.08; c1 = f0; rr = 0.08; }
            q = mrCap(ro, rd, hip - sd * 0.08, f1, 0.080); if (q < t) { t = q; what = 3; c0 = hip - sd * 0.08; c1 = f1; rr = 0.08; }
            q = mrCap(ro, rd, neck + sd * 0.17 - float3(0.0, 0.06, 0.0), h0, 0.055); if (q < t) { t = q; what = 2; c0 = neck + sd * 0.17 - float3(0.0, 0.06, 0.0); c1 = h0; rr = 0.055; }
            q = mrCap(ro, rd, neck - sd * 0.17 - float3(0.0, 0.06, 0.0), h1, 0.055); if (q < t) { t = q; what = 2; c0 = neck - sd * 0.17 - float3(0.0, 0.06, 0.0); c1 = h1; rr = 0.055; }
        }
        float ql = mrCap(ro, rd, lamp, lamp + float3(0.0, 0.01, 0.0), 0.13); if (ql < t) { t = ql; what = 4; }
        far += t; float beatAgo = ago(hist, far * 0.030).y, lum = 0.80 + 1.1 * beatAgo;                  // the snare is a flash, seen again one reflection later
        float3 x = ro + rd * t, hz = float3(0.030, 0.0295, 0.028) + 0.10 * beatAgo; float fog = exp(-far * 0.026);
        if (what == 4) { col += mul * mix(hz, float3(3.6, 3.45, 3.1) * (0.7 + beatAgo), fog); mul = float3(0.0); break; }
        if (what > 0) {
            float3 n = what == 1 ? float3(0.0, rd.y < 0.0 ? 1.0 : -1.0, 0.0) : normalize(x - c0 - (c1 - c0) * clamp(dot(x - c0, c1 - c0) / dot(c1 - c0, c1 - c0), 0.0, 1.0)), l = lamp - x; float d2 = dot(l, l); l /= sqrt(d2); (void)rr;
            float3 base = what == 2 ? RED * 1.35 : what == 3 ? INK * 2.0 : PAPER * 0.62; float sh = 1.0;
            if (what == 1) {
                if (rd.y < 0.0) { float2 g = float2(x.x / 0.42, x.z / 2.4 + 0.5 * gmod(floor(x.x / 0.42), 2.0)); base *= (0.78 + 0.30 * hash21(floor(g))) * (1.0 - 0.55 * smoothstep(0.47, 0.49, max(abs(fract(g.x) - 0.5), abs(fract(g.y) - 0.5) + 0.0)));
                    float3 e = x + n * 0.01; if (min(min(mrCap(e, l, hip, neck, 0.165), mrCap(e, l, neck + float3(0.0, 0.19, 0.0), neck + float3(0.0, 0.23, 0.0), 0.115)), min(mrCap(e, l, hip, f0, 0.08), min(mrCap(e, l, hip, f1, 0.08), min(mrCap(e, l, neck + sd * 0.17, h0, 0.055), mrCap(e, l, neck - sd * 0.17, h1, 0.055))))) < 1e4) sh = 0.0; }
                else { float2 g = abs(fract(x.xz / 1.1) - 0.5); base = float3(0.10, 0.098, 0.093) * (1.0 - 0.6 * smoothstep(0.46, 0.48, max(g.x, g.y))); }
            }
            float3 c = base * lum * (float3(5.6, 5.4, 4.95) * max(dot(n, l), 0.0) * sh / (0.9 + d2) + float3(0.13, 0.13, 0.13) * (0.7 + 0.3 * n.y));
            col += mul * mix(hz, c, fog); mul = float3(0.0); break;
        }
        float along = dot(x.xz, float2(-wn.y, wn.x)), half1 = R * tan(PI / N), ed = min(half1 - abs(along), min(x.y, H - x.y)), w = 0.055 + 0.0008 * far;      // the frames
        if (ed < w) { col += mul * mix(hz, INK * 1.5 + 0.05 * step(ed, w * 0.35), fog); mul = float3(0.0); break; }
        ro = x; rd.xz -= 2.0 * dot(rd.xz, wn) * wn; ro.xz -= wn * 1e-4; mul *= float3(0.955, 0.960, 0.950);
        if (far > 130.0) break;
    }
    col += mul * float3(0.030, 0.0295, 0.028);
    return epOut(col);
}
