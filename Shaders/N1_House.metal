// 52. TYPE FOUNDRY - a word a bar, cast in solid type. The kick drops the letters in one by one; the snare
// kicks one out of line. The outline is the half-way contour between the font's own pixels, so it is round.
constant uchar TF_WORD[64] = { 'S','O','L','I','D',' ',' ',' ', 'T','Y','P','E',' ',' ',' ',' ', 'O','N',' ','A',' ',' ',' ',' ', 'S','O','F','T',' ',' ',' ',' ',
                               'M','A','C','H','I','N','E',' ', 'M','O','V','E',' ',' ',' ',' ', 'Y','O','U','R',' ',' ',' ',' ', 'P','I','X','E','L','S',' ',' ' };
constant int TF_LEN[8] = { 5, 4, 4, 4, 7, 4, 4, 6 };
struct TypeScene {
    int word, len;
    float up[8], out[8];
    float glyph(uint ch, float2 c) const {                                    // cells, y down
        float2 b = abs(c - float2(2.5, 3.5)) - float2(2.7, 3.7);
        float o = length(max(b, 0.0));
        if (o > 0.7) return o;
        float2 g = floor(c - 0.5), f = c - 0.5 - g;
        float v = mix(mix(glyphBit(ch, g + 0.5), glyphBit(ch, g + float2(1.5, 0.5)), f.x), mix(glyphBit(ch, g + float2(0.5, 1.5)), glyphBit(ch, g + 1.5), f.x), f.y);
        return (0.30 - v) * 0.72;
    }
    float map(float3 p) const {
        float fl = p.y, x = p.x + 3.0 * float(len);
        int i = clamp(int(floor(x / 6.0)), 0, len - 1);
        float lx = x - 6.0 * float(i) - 0.5;
        float d2 = glyph(uint(TF_WORD[word * 8 + i]), float2(lx, 7.0 - (p.y - up[i])));
        float dz = abs(p.z - out[i]) - 1.5;
        float2 w = float2(d2, dz) + 0.10;
        float d = min(max(w.x, w.y), 0.0) + length(max(w, 0.0)) - 0.10;
        float side = min(i > 0 ? lx + 0.5 : 9.0, i < len - 1 ? 5.5 - lx : 9.0) + 0.45;   // the next letter cannot be nearer than this
        return min(fl, min(d, max(side, 0.45)));
    }
};
fragment float4 fs_type(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float bar = floor(u.beat / 4.0), b = u.beat - bar * 4.0;
    TypeScene s;
    s.word = int(gmod(bar, 8.0));
    s.len = TF_LEN[s.word];
    int kicked = int(hash11(bar * 1.7 + 3.0) * float(s.len));
    for (int i = 0; i < 8; i++) {
        float t = b - 0.12 * float(i);                                        // they fall like a drum fill
        float fall = max(1.0 - t * 2.2, 0.0), gone = max(b - 3.72, 0.0) / 0.28;
        s.up[i] = 26.0 * fall * fall + 0.9 * abs(sin(t * 9.0)) * exp(-4.0 * max(t - 0.45, 0.0)) * step(0.45, t) + (i == kicked ? 0.0 : 0.35 * u.kick * step(1.0, b)) - 9.0 * gone * gone;
        s.out[i] = i == kicked ? -3.2 * hzEase((b - 1.0) * 0.8) * step(1.0, b) + 3.2 * hzEase((b - 3.0) * 0.9) * step(3.0, b) : 0.0;
    }
    float h = hash11(bar + 0.5), side = gmod(bar, 2.0) * 2.0 - 1.0, span = 3.0 * float(s.len);
    float ang = side * (0.62 - 0.14 * b) * (0.6 + 0.6 * h) + u.mouse.x * 1.5, el = 0.10 + 0.34 * hash11(bar + 9.1) + 0.5 * max(u.mouse.y, -0.1);
    float dist = span * 1.25 + 8.0;
    float3 ta = float3(0.0, 3.6, 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el));
    float3 rd = camRay(uv, ro, ta, 0.07 * side * (1.0 - 0.3 * b), 2.05 + 0.06 * u.kick);
    bool dark = gmod(bar, 4.0) == 3.0;
    float3 ground = dark ? HZ_INK * 1.6 : (gmod(bar, 4.0) == 1.0 ? HZ_ORANGE : HZ_WHITE), back = ground * (dark ? 1.0 : 0.95);
    float3 face = dark ? HZ_ORANGE : (gmod(bar, 4.0) == 1.0 ? HZ_WHITE : HZ_INK), sides = gmod(bar, 4.0) == 1.0 ? HZ_INK : (dark ? HZ_WHITE : HZ_ORANGE);
    float3 l = normalize(float3(-0.45 * side, 0.85, -0.55)), key = float3(1.05, 1.0, 0.92), sky = float3(0.42, 0.45, 0.50);
    // only the slab that can hold letters is marched
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e5;
    float tn = max((-5.0 - ro.z) / max(rd.z, 1e-3), 0.0), te = min((5.0 - ro.z) / max(rd.z, 1e-3), tf + 0.2);
    float t = -1.0;
    if (te > tn) t = hzMarch(s, ro, rd, tn, te, 64, 0.95);
    float3 col = back * (0.75 + 0.25 * smoothstep(1.2, -0.6, length(uv)));
    bool hit = t > 0.0;
    if (!hit && tf < 900.0) { t = tf; hit = true; }
    if (hit) {
        float3 x = ro + rd * t;
        bool fl = x.y < 0.03 + 0.0015 * t;
        float3 n = fl ? float3(0, 1, 0) : hzNormal(s, x, 0.02);
        float sh = abs(x.z) < 14.0 && abs(x.x) < span + 10.0 ? hzShadow(s, x + n * 0.05, l, 0.08, 16.0, 26, 40.0) : 1.0, ao = hzOcc(s, x, n, 0.7);
        float3 base = fl ? ground : (abs(n.z) > 0.8 ? face : sides);
        if (fl) {
            float2 q = abs(fract(x.xz / 3.0) - 0.5);                             // composing table: a fine ruled grid
            base = mix(base, base * 0.72, smoothstep(0.485, 0.495, max(q.x, q.y)) * smoothstep(120.0, 30.0, t));
            float age = max(b - 0.45, 0.0), rr = length(x.xz * float2(0.6, 1.0));
            base *= 1.0 + 0.5 * exp(-pow((rr - 16.0 * age) * 0.5, 2.0)) * exp(-age * 1.6);
        }
        float3 c = hzLit(base, fl ? 0.25 : 0.8, 0.0, n, rd, l, sh, ao, key, sky);
        col = fl ? mix(back * 0.92, c, exp(-t * 0.010)) : c;
    }
    col *= 1.0 + 0.22 * exp(-b * 9.0);
    return hzOut(col);
}

// 53. SPEAKER WALL - a wall of loudspeakers that really play the tune: big cones follow the kick, small ones the
// hats and the snare, and each hears it a little later the farther it is from the middle of the wall.
struct SpeakerScene {
    constant float4* hist;
    float2 mid;
    float cab(float2 id) const { return 0.34 * hash21(id + 0.7) * step(0.6, hash21(id + 5.0)) + 0.16 * ago(hist, 0.045 * length(id - mid)).y * step(0.5, hash21(id + 2.2)); }
    // front of the wall at p.xy: x = height towards the viewer, y = radius / cone radius (9 = the cabinet itself)
    float2 front(float2 p) const {
        float2 id = floor(p / 2.0), q = p - id * 2.0 - 1.0;
        float lift = cab(id), edge = max(abs(q.x), abs(q.y));
        bool four = hash21(id + 1.3) > 0.56;
        float rad = 0.84;
        float4 e = ago(hist, 0.045 * length(id - mid));
        float push = 0.30 * e.x;
        if (four) { q = abs(q) - 0.47; rad = 0.40; push = 0.16 * max(e.w, e.y); }
        float r = length(q) / rad;
        if (edge > 0.965) return float2(lift - 0.5, 9.0);
        if (r > 1.0) return float2(lift, 9.0);
        float z;
        if (r > 0.80) { float k = (r - 0.90) * 10.0; z = 0.10 * rad * sqrt(max(1.0 - k * k, 0.0)) + push * (1.0 - r) * 5.0 * rad; }
        else if (r > 0.30) z = push * rad - 0.62 * rad * (0.80 - r) / 0.5;
        else z = push * rad - 0.62 * rad + 0.26 * rad * sqrt(max(1.0 - r * r / 0.0905, 0.0));
        return float2(lift + z, r);
    }
    float map(float3 p) const { return -p.z - front(p.xy).x; }
};
fragment float4 fs_speakers(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = floor(u.beat / 8.0), b = u.beat - cut * 8.0, h = hash11(cut + 0.3), sd = gmod(cut, 2.0) < 0.5 ? 1.0 : -1.0;
    SpeakerScene s;
    s.hist = hist;
    float2 look = float2(sd * (0.8 * b - 3.0) + 14.0 * h, 6.0 * hash11(cut + 4.4) + 0.12 * b);
    s.mid = floor(look / 2.0);
    float ang = sd * (gmod(cut, 4.0) > 1.5 ? 0.12 : 0.55 + 0.45 * hash11(cut + 7.7)) + 0.03 * sd * b + u.mouse.x, el = 0.35 - 0.7 * hash11(cut + 2.1) + u.mouse.y * 0.7, dist = 6.5 + 4.5 * hash11(cut + 8.8);
    float3 ta = float3(look, 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el));
    ro.xy += 0.03 * u.kick * float2(sin(u.time * 71.0), cos(u.time * 63.0));
    float3 rd = camRay(uv, ro, ta, 0.14 * sd, 1.75);
    float3 col = float3(0.0);
    if (rd.z > 0.02) {
        float t = (-0.95 - ro.z) / rd.z, tp = t, te = (0.62 - ro.z) / rd.z, dt = (te - t) / 26.0;
        bool hit = false;
        for (int i = 0; i < 27; i++) { float3 x = ro + rd * t; if (s.map(x) < 0.0) { hit = true; break; } tp = t; t += dt; }
        if (hit) for (int i = 0; i < 7; i++) { float m = 0.5 * (t + tp); if (s.map(ro + rd * m) < 0.0) t = m; else tp = m; }
        float3 x = ro + rd * t;
        float2 f = s.front(x.xy), id = floor(x.xy / 2.0);
        float e = 0.012;
        float3 n = normalize(float3(-(s.front(x.xy + float2(e, 0)).x - s.front(x.xy - float2(e, 0)).x), -(s.front(x.xy + float2(0, e)).x - s.front(x.xy - float2(0, e)).x), -2.0 * e));
        float r = f.y, pick = hash21(id + 3.9);
        float3 cone = pick < 0.34 ? HZ_ORANGE : pick < 0.55 ? HZ_YELLOW : pick < 0.78 ? HZ_WHITE : HZ_TEAL, base = HZ_INK * 2.2;
        float gloss = 0.5, metal = 0.0;
        if (r > 8.0) { base = pick > 0.8 ? HZ_WHITE * 0.85 : HZ_INK * 2.6; gloss = 0.35; }
        else if (r > 0.80) { base = HZ_INK; gloss = 0.7; }
        else if (r > 0.30) { base = cone * (0.82 + 0.18 * cos(r * 90.0)); gloss = 0.3; }
        else { base = cone; gloss = 1.0; metal = pick < 0.34 ? 0.0 : 0.85; }
        float2 sc = abs(x.xy - id * 2.0 - 1.0) - 0.88;                            // corner screws
        if (r > 8.0 && dot(sc, sc) < 0.0016) { base = float3(0.7); metal = 1.0; gloss = 1.0; }
        float3 l = normalize(float3(-0.55, 0.75, -0.8));
        float sh = 1.0;
        for (int i = 1; i <= 6; i++) { float3 q = x + n * 0.02 + l * 0.125 * float(i); sh = min(sh, 1.0 + 9.0 * s.map(q) / (0.4 + 0.1 * float(i))); }
        float dep = clamp(1.0 + 1.1 * min(f.x, 0.0), 0.2, 1.0);
        float4 a = ago(hist, 0.045 * length(id - s.mid));
        float3 key = float3(1.5, 1.42, 1.3) * (0.8 + 0.7 * a.x);
        col = hzLit(base, gloss, metal, n, rd, l, clamp(sh, 0.0, 1.0), dep, key, float3(0.26, 0.29, 0.34));
        if (r > 0.80 && r < 1.02) col += cone * 2.8 * a.x * smoothstep(0.03, 0.0, abs(r - 0.985));    // rim light on the hit
        col *= exp(-0.045 * max(t - dist, 0.0) * 1.5);
    }
    return hzOut(col * smoothstep(2.4, 0.5, length(uv)));
}

// 54. TRENCH RUN - down a trench of machinery at two bulkheads a bar. Three sizes of box, one rule for all.
struct TrenchScene {
    float wide;
    float greeble(float2 q, float seed) const {
        float2 a = floor(q * 0.55 + seed), b = floor(q * float2(1.7, 1.1)), c = floor(q * float2(3.7, 5.3));
        float ha = hash21(a + seed), hb = hash21(b + seed * 3.1), hc = hash21(c + seed * 5.7);
        return 0.75 * ha * ha + 0.30 * hb * step(0.35, hb) + 0.09 * hc * step(0.5, hb);
    }
    float map(float3 p) const {
        float side = p.x < 0.0 ? 11.0 : 3.0;
        float d = min(p.y - greeble(p.xz, 1.0), wide - abs(p.x) - greeble(float2(p.y, p.z), side));
        float3 q = float3(p.x, p.y - 3.1, p.z - 8.0 * floor(p.z / 8.0) - 4.0);   // bulkheads
        q.y -= 0.8 * (hash11(floor(p.z / 8.0)) - 0.5);
        float beam = hzBox(q, float3(4.0, 0.34, 0.30), 0.04);
        beam = min(beam, hzBox(float3(abs(q.x) - 1.5, q.y - 0.25, q.z), float3(0.28, 0.5, 0.5), 0.04));
        return min(d, beam);
    }
};
fragment float4 fs_trench(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float z = 8.0 * u.beat * 0.5 + 0.4, sway = u.beat * TAU / 16.0;            // a beam passes on every second beat
    TrenchScene s;
    s.wide = 2.9;
    float3 ro = float3(0.9 * sin(sway) + 0.5 * u.mouse.x, 1.75 + 0.35 * sin(sway * 2.0 + 1.0) + 0.3 * u.mouse.y, z);
    float3 ta = float3(0.9 * sin(sway + 0.45), 1.8 + 0.25 * sin(sway * 2.0 + 1.6), z + 5.0);
    float3 rd = camRay(uv, ro, ta, -0.55 * cos(sway), 1.05 + 0.10 * u.kick);
    float t = 0.05, d = 0.0, glow = 0.0;
    for (int i = 0; i < 84; i++) {
        float3 x = ro + rd * t;
        d = s.map(x);
        if (d < 0.0015 * t || t > 46.0) break;
        t += min(d * 0.62, 0.9);
    }
    float3 fog = float3(0.42, 0.13, 0.035) * (0.55 + 0.6 * u.bass) + float3(0.10, 0.05, 0.04), col = fog;
    if (t < 46.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.004 + 0.0008 * t);
        bool wall = abs(n.x) > 0.5 || abs(x.x) > 2.0;
        float2 q = wall ? float2(x.y, x.z) : float2(x.x, x.z);
        float seed = wall ? (x.x < 0.0 ? 11.0 : 3.0) : 1.0, id = hash21(floor(q * float2(1.7, 1.1)) + seed * 3.1);
        float3 base = mix(float3(0.10, 0.11, 0.125), float3(0.32, 0.33, 0.34), id * id);
        if (id > 0.93) base = HZ_ORANGE * 0.9;
        float2 pl = abs(fract(q * float2(1.7, 1.1) * 2.0) - 0.5);
        base *= 1.0 - 0.4 * smoothstep(0.45, 0.48, max(pl.x, pl.y));
        float ao = hzOcc(s, x, n, 0.22);
        float3 l = normalize(float3(0.35, 0.9, 0.55));
        float sun = smoothstep(1.2, 4.2, x.y + 0.8 * x.x * 0.5);
        col = hzLit(base, 0.55, 0.0, n, rd, l, sun, ao, float3(1.6, 1.0, 0.6), float3(0.10, 0.15, 0.22));
        col += base * float3(1.0, 0.75, 0.5) * 2.6 / (1.0 + 0.5 * t * t) * max(dot(n, -rd), 0.0);        // our own headlight
        float2 wc = floor(q * float2(7.4, 5.3)), wf = fract(q * float2(7.4, 5.3));                    // windows, switched by the hat
        float lit = step(0.86, hash21(wc + seed)) * step(0.45, id) * step(0.2, wf.x) * step(wf.x, 0.8) * step(0.25, wf.y) * step(wf.y, 0.75);
        float far = max(x.z - ro.z, 0.0);
        col += lit * (hash21(wc + 9.0) > 0.4 ? float3(1.0, 0.72, 0.35) : float3(0.3, 0.75, 1.0)) * (0.9 + 3.0 * ago(hist, far * 0.012 + hash21(wc) * 0.1).w);
        float rail = smoothstep(0.05, 0.03, abs(abs(x.x) - 2.05)) * step(x.y, 1.4) + smoothstep(0.05, 0.03, abs(x.y - 2.35)) * step(1.6, abs(x.x));
        col += rail * float3(1.0, 0.30, 0.05) * (0.12 + 7.0 * pow(ago(hist, far * 0.022).x, 2.0));                 // kicks race down the rails
        float f = exp(-t * t * 0.0022);
        col = mix(fog, col, f);
    }
    glow = exp(-6.0 * length(uv - float2(0.0, 0.05)));
    col += float3(1.0, 0.45, 0.15) * glow * (0.12 + 0.5 * u.kick);
    return hzOut(col);
}

// 55. IN MESH - gears that could be cut from steel. On a square grid every gear turns against all four of its
// neighbours, which works out exactly when the tooth count is a multiple of four; they step a tooth a beat.
struct GearScene {
    float turn;
    float gear(float2 q, float2 id, float z) const {
        float odd = gmod(id.x + id.y, 2.0), a = atan2(q.y, q.x) + (odd > 0.5 ? -turn + PI / 20.0 : turn), r = length(q);
        float w = cos(20.0 * a), tooth = clamp(w * 1.9, -1.0, 1.0);
        float d = (r - 1.0 - 0.066 * tooth) * 0.80;                              // pitch circle radius 1 = half the pitch of the grid
        float kind = hash21(id + 0.9);
        float k = kind < 0.4 ? 5.0 : (kind < 0.75 ? 3.0 : 6.0), s = TAU / k, b = a - s * floor(a / s + 0.5);
        float2 h = r * float2(cos(b), sin(b));
        float hole = kind < 0.4 ? length(h - float2(0.55, 0.0)) - 0.21 : (kind < 0.75 ? max(max(0.34 - r, r - 0.76), abs(b) * r * 0.9 - 0.42 * r - 0.02) : length(h - float2(0.60, 0.0)) - 0.13);
        d = max(d, -hole);
        float2 v = float2(d, abs(z) - 0.17) + 0.025;
        float g = min(max(v.x, v.y), 0.0) + length(max(v, 0.0)) - 0.025;
        g = min(g, max(r - 0.24, abs(z) - 0.30));
        return max(min(g, max(r - 0.10, abs(z) - 0.42)), 0.09 - max(r, abs(z) < 0.36 ? 0.2 : 0.0));
    }
    float map(float3 p) const {
        float2 id = floor(p.xy / 2.0 + 0.5), q = p.xy - 2.0 * id;
        if (p.z < -0.75) return -0.5 - p.z;
        float2 o = abs(q.x) > abs(q.y) ? float2(sign(q.x), 0.0) : float2(0.0, sign(q.y));
        float d = gear(q, id, p.z);
        d = max(abs(q.x), abs(q.y)) < 0.72 ? min(d, 0.20) : min(d, gear(q - 2.0 * o, id + o, p.z));       // the neighbour cannot reach in here
        return min(d, 0.55 - p.z);
    }
};
fragment float4 fs_gears(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = floor(u.beat / 8.0), b = u.beat - cut * 8.0, h = hash11(cut + 1.9), f = fract(u.beat);
    GearScene s;
    s.turn = (floor(u.beat) + hzEase(f * 1.6)) * TAU / 20.0;
    float ang = (h - 0.5) * 1.7 + 0.05 * b + u.mouse.x, el = -0.75 + 0.6 * hash11(cut + 5.5) + u.mouse.y, dist = 5.0 + 5.5 * hash11(cut + 3.3);
    float3 ta = float3(20.0 * h + 0.22 * b, 9.0 * hash11(cut + 6.1) + 0.12 * b, 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el));
    float3 rd = camRay(uv, ro, ta, 0.6 * (hash11(cut + 8.0) - 0.5), 1.9);
    float3 col = float3(0.0);
    if (rd.z > 0.01) {
        float t = hzMarch(s, ro, rd, max((-0.5 - ro.z) / rd.z, 0.0), 60.0, 42, 0.95);
        if (t < 0.0) t = (0.55 - ro.z) / rd.z;
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.004);
        float2 id = floor(x.xy / 2.0 + 0.5), q = x.xy - 2.0 * id;
        if (length(q) > 1.0 && x.z < 0.5) {                                      // on a tooth that reaches over: whose is it?
            float2 o = abs(q.x) > abs(q.y) ? float2(sign(q.x), 0.0) : float2(0.0, sign(q.y));
            if (s.gear(q - 2.0 * o, id + o, x.z) < s.gear(q, id, x.z)) { id += o; q -= 2.0 * o; }
        }
        float pick = hash21(id + 2.7), r = length(q);
        float3 base = pick < 0.30 ? HZ_ORANGE : pick < 0.50 ? HZ_WHITE : pick < 0.68 ? HZ_YELLOW : pick < 0.82 ? HZ_TEAL : float3(0.62, 0.64, 0.66);
        float metal = pick > 0.82 ? 1.0 : 0.0, gloss = 0.9;
        if (x.z > 0.53) { base = float3(0.13, 0.14, 0.155); gloss = 0.3; metal = 0.0; }
        else if (r < 0.245) { base = float3(0.75, 0.74, 0.72); metal = 1.0; }
        float3 l = normalize(float3(-0.6, 0.7, -0.75));
        float sh = hzShadow(s, x + n * 0.01, l, 0.03, 1.6, 10, 10.0), ao = hzOcc(s, x, n, 0.12);
        float3 key = float3(1.35, 1.25, 1.1) * (0.9 + 0.35 * u.kick);
        col = hzLit(base, gloss, metal, n, rd, l, sh, ao, key, float3(0.34, 0.38, 0.44));
        float2 m = q - float2(0.0);                                                // sparks of light where teeth meet, on the tick
        float2 c = float2(1.0 - abs(m.x), m.y), e = float2(m.x, 1.0 - abs(m.y));
        float near = min(dot(c, c), dot(e, e));
        col += float3(1.0, 0.55, 0.15) * 1.6 * exp(-near * 60.0) * exp(-f * 9.0) * step(x.z, 0.5);
        col *= exp(-0.02 * max(t - dist, 0.0));
    }
    return hzOut(col);
}

// 56. DOMINO DAY - the tilt of every stone is the solved contact chain: its top edge rests on the back of the next,
// all the way to the front that is still falling. One table serves all, because the wave is steady.
constant float2 DM_TILT[65] = {                                                // cos, sin of the tilt, every eighth of a stone behind the front
    float2(1.0000, 0.0000), float2(0.9999, 0.0130), float2(0.9992, 0.0395), float2(0.9972, 0.0754), float2(0.9928, 0.1194), float2(0.9854, 0.1702),
    float2(0.9739, 0.2269), float2(0.9574, 0.2888), float2(0.9349, 0.3548), float2(0.9303, 0.3669), float2(0.9204, 0.3911), float2(0.9061, 0.4230),
    float2(0.8876, 0.4606), float2(0.8647, 0.5023), float2(0.8374, 0.5465), float2(0.8058, 0.5921), float2(0.7700, 0.6381), float2(0.7632, 0.6462),
    float2(0.7494, 0.6621), float2(0.7307, 0.6827), float2(0.7082, 0.7060), float2(0.6824, 0.7310), float2(0.6540, 0.7565), float2(0.6234, 0.7819),
    float2(0.5914, 0.8064), float2(0.5856, 0.8106), float2(0.5740, 0.8188), float2(0.5588, 0.8293), float2(0.5410, 0.8410), float2(0.5214, 0.8533),
    float2(0.5006, 0.8657), float2(0.4791, 0.8778), float2(0.4573, 0.8893), float2(0.4535, 0.8913), float2(0.4458, 0.8951), float2(0.4360, 0.9000),
    float2(0.4246, 0.9054), float2(0.4122, 0.9111), float2(0.3993, 0.9168), float2(0.3864, 0.9223), float2(0.3733, 0.9277), float2(0.3710, 0.9286),
    float2(0.3665, 0.9304), float2(0.3608, 0.9327), float2(0.3541, 0.9352), float2(0.3470, 0.9379), float2(0.3397, 0.9405), float2(0.3323, 0.9432),
    float2(0.3250, 0.9457), float2(0.3237, 0.9462), float2(0.3212, 0.9470), float2(0.3180, 0.9481), float2(0.3143, 0.9493), float2(0.3103, 0.9506),
    float2(0.3062, 0.9520), float2(0.3022, 0.9532), float2(0.2982, 0.9545), float2(0.2974, 0.9547), float2(0.2961, 0.9552), float2(0.2943, 0.9557),
    float2(0.2923, 0.9563), float2(0.2902, 0.9570), float2(0.2880, 0.9576), float2(0.2858, 0.9583), float2(0.2836, 0.9590)
};
struct DominoScene {
    float beat;
    float2 tilt(float idx, float n, float ring) const {
        float x = gmod(n * (beat + 2.0 * ring) / 8.0 - idx, n);
        float up = smoothstep(0.62, 0.70, x / n);                                 // and they stand up again behind it
        float k = min(x * 8.0, 63.99) * (1.0 - up), f = floor(k);
        return mix(DM_TILT[int(f)], DM_TILT[int(f) + 1], k - f);
    }
    float map(float3 p) const {
        float r = length(p.xz), ring = clamp(floor((r - 1.3) / 1.05 + 0.5), 0.0, 9.0), R = 1.3 + 1.05 * ring;
        float n = floor(TAU * R / 0.30 + 0.5), a = atan2(p.z, p.x) / TAU, k = floor(a * n + 0.5);
        float d = 0.55;
        if (abs(r - R) < 0.60 && p.y < 0.9) {
          float c0 = (k - 2.0) / n * TAU, st = TAU / n, cc = 1.0 - 0.5 * st * st, ss = st - st * st * st / 6.0;
          float2 e = float2(cos(c0), sin(c0));
          for (int i = -2; i <= 1; i++) {
            float2 cs2 = tilt(gmod(k + float(i), n), n, ring);
            float along = dot(p.xz, float2(-e.y, e.x)) - 0.04, out = dot(p.xz, e) - R;     // pivot: the leading bottom edge
            float cs = cs2.x, sn = cs2.y;
            float2 q = float2(cs * along - sn * p.y, sn * along + cs * p.y);
            d = min(d, hzBox(float3(q.x + 0.04, q.y - 0.31, out), float3(0.04, 0.31, 0.34), 0.012));
            e = float2(e.x * cc - e.y * ss, e.x * ss + e.y * cc);                    // on to the next stone
          }
        } else d = max(max(abs(r - R) - 0.36, p.y - 0.64), 0.22);
        return min(p.y, d);
    }
    float2 owner(float3 p) const {                                              // ring, index of the nearest stone
        float r = length(p.xz), ring = clamp(floor((r - 1.3) / 1.05 + 0.5), 0.0, 9.0), R = 1.3 + 1.05 * ring;
        float n = floor(TAU * R / 0.30 + 0.5), k = floor(atan2(p.z, p.x) / TAU * n + 0.5), best = 9.0, w = k;
        for (int i = -2; i <= 1; i++) {
            float id = k + float(i), c = id / n * TAU;
            float2 cs2 = tilt(gmod(id, n), n, ring);
            float2 e = float2(cos(c), sin(c));
            float along = dot(p.xz, float2(-e.y, e.x)) - 0.04, cs = cs2.x, sn = cs2.y;
            float2 q = float2(cs * along - sn * p.y, sn * along + cs * p.y);
            float d = max(abs(q.x + 0.04) - 0.04, abs(q.y - 0.31) - 0.31);
            if (d < best) { best = d; w = id; }
        }
        return float2(ring, gmod(w, n));
    }
};
fragment float4 fs_domino(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = floor(u.beat / 8.0), b = u.beat - cut * 8.0, h = hash11(cut + 2.4);
    DominoScene s;
    s.beat = u.beat;
    float ang = TAU * h + 0.11 * b + 2.0 * u.mouse.x, el = 0.30 + 0.55 * hash11(cut + 6.6) + u.mouse.y * 0.5, dist = gmod(cut, 2.0) < 0.5 ? 6.0 + 3.0 * h : 14.0;
    if (dist > 10.0) el = max(el, 0.5);
    float3 ta = dist > 10.0 ? float3(0.0) : float3(3.4 * cos(ang + 0.9), 0.2, 3.4 * sin(ang + 0.9)), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el));
    float3 rd = camRay(uv, ro, ta, 0.0, 2.0);
    float3 l = normalize(float3(-0.55, 0.75, 0.35)), back = float3(0.80, 0.77, 0.70), col = back * 0.85;
    if (rd.y < -0.01) {
        float t = hzMarch(s, ro, rd, max((0.66 - ro.y) / rd.y, 0.0), 60.0, 60, 0.85), tf = -ro.y / rd.y;
        if (t < 0.0 || t > tf) t = tf;
        float3 x = ro + rd * t;
        bool fl = x.y < 0.002 + 0.001 * t;
        float3 n = fl ? float3(0, 1, 0) : hzNormal(s, x, 0.003);
        float sh = hzShadow(s, x + n * 0.012, l, 0.03, 1.4, 16, 12.0), ao = hzOcc(s, x, n, 0.12);
        float3 base = back;
        if (!fl) {
            float2 o = s.owner(x - n * 0.004);
            float m = gmod(o.y, 8.0), sw = gmod(o.x, 3.0);
            base = sw < 0.5 ? (m < 4.0 ? HZ_ORANGE : HZ_WHITE) : sw < 1.5 ? (m < 1.0 ? HZ_YELLOW : HZ_INK * 1.5) : (m < 4.0 ? HZ_TEAL : HZ_WHITE);
        } else base *= 1.0 - 0.05 * smoothstep(0.48, 0.5, abs(fract(length(x.xz) / 1.05 - 0.71) - 0.5));
        col = hzLit(base, fl ? 0.15 : 0.8, 0.0, n, rd, l, sh, ao, float3(1.1, 1.0, 0.86) * (1.0 + 0.12 * u.kick), float3(0.38, 0.43, 0.52));
        col = mix(back * 0.85, col, exp(-pow(length(x.xz) / 15.0, 6.0)));
    }
    return hzOut(col);
}
