// 57. CABLE SALAD - flying through a loom of twisted cable. Every strand carries one drum of the tune as light,
// and it travels down the copper at a fixed speed, so a bar of rhythm is laid out in front of the camera.
struct CableScene {
    // x = distance, y = strand number, z = bundle hash
    float3 near(float3 p) const {
        float2 id = floor(p.xy / 3.0 + 0.5), q = p.xy - 3.0 * id;
        float h = hash21(id + 0.37), w = p.z * 0.35 + h * 40.0;
        q -= 0.30 * float2(sin(w), cos(w * 0.8 + 1.0));
        float a = p.z * (h > 0.5 ? 0.55 : -0.55) + h * 9.0, c = cos(a), s = sin(a);
        q = float2(c * q.x - s * q.y, s * q.x + c * q.y);
        float n = h < 0.35 ? 4.0 : 6.0, rr = h < 0.35 ? 0.40 : 0.53, sr = h < 0.35 ? 0.275 : 0.255;
        float sec = TAU / n, k = floor(atan2(q.y, q.x) / sec + 0.5), b = k * sec;
        float d = length(q - rr * float2(cos(b), sin(b))) - sr, core = length(q) - 0.26;
        float lx = 1.5 - max(abs(p.x - 3.0 * id.x), abs(p.y - 3.0 * id.y)) + 0.36;
        return float3(min(min(d, core), lx), gmod(k, n), h);
    }
    float map(float3 p) const { return near(p).x; }
};
fragment float4 fs_cables(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float z = 1.9 * u.beat, sw = u.beat * TAU / 32.0;
    CableScene s;
    float3 ro = float3(1.5 + 0.28 * sin(sw * 2.0), 1.5 + 0.28 * cos(sw * 3.0), z);
    float3 rd = camRay(uv, ro, float3(1.5 + 1.5 * sin(sw) + 2.0 * u.mouse.x, 1.5 + 1.3 * cos(sw * 1.5) + 2.0 * u.mouse.y, z + 4.0), 0.8 * sin(sw), 1.15);
    float t = hzMarch(s, ro, rd, 0.05, 34.0, 80, 0.80);
    float3 fog = float3(0.020, 0.024, 0.040), col = fog;
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.003 + 0.0005 * t), m = s.near(x);
        float pick = fract(m.z * 7.3 + m.y * 0.31);
        float3 base = pick < 0.28 ? HZ_ORANGE : pick < 0.46 ? HZ_WHITE : pick < 0.62 ? HZ_YELLOW : pick < 0.76 ? HZ_TEAL : HZ_INK * 1.8;
        float ao = hzOcc(s, x, n, 0.18);
        float3 l = normalize(float3(0.3, 0.8, -0.5));
        col = hzLit(base, 1.0, 0.0, n, rd, l, ao, ao, float3(0.85, 0.88, 1.0), float3(0.16, 0.19, 0.27));
        float ring = smoothstep(0.06, 0.03, abs(fract(x.z * 0.5 + m.y * 0.37) - 0.5));               // cable ties
        col = mix(col, col * 0.25, ring);
        float far = max(x.z - ro.z, 0.0), kind = gmod(m.y, 3.0);
        float4 a = ago(hist, far * 0.09);
        float pulse = kind < 0.5 ? a.x : kind < 1.5 ? a.y : a.w;
        float3 hot = kind < 0.5 ? float3(1.0, 0.26, 0.03) : kind < 1.5 ? float3(0.15, 0.65, 1.0) : float3(1.0, 0.85, 0.35);
        col += hot * pulse * pulse * (0.9 + 6.0 * pow(max(dot(n, -rd), 0.0), 2.0)) * (1.0 - ring) * ao;
        col += base * float3(1.0, 0.9, 0.8) * 0.5 * max(dot(n, -rd), 0.0) / (1.0 + 0.4 * t * t);
        col = mix(fog, col, exp(-t * 0.085));
    }
    return hzOut(col);
}

// 58. ROBOT CHORUS - a hall of welding robots that would rather dance. The four routines are solved once per
// frame, a rank each; the ranks behind come in later. Grippers clap on the snare.
struct RobotScene {
    float3 yaw[4];                                                              // cos, sin, gripper
    float2 elbow[4], wrist[4], tip[4];
    float arm(float3 q, int v) const {
        float2 y = yaw[v].xy;
        float3 p = float3(y.x * q.x + y.y * q.z, q.y, -y.y * q.x + y.x * q.z);      // the arm now lives in the plane z = 0
        float d = max(length(q.xz) - 0.44, abs(q.y - 0.16) - 0.16);
        d = min(d, hzBox(p - float3(0.0, 0.55, 0.0), float3(0.24, 0.30, 0.27), 0.05));
        float2 a = float2(0.0, 0.72);
        float az = abs(p.z);
        d = min(d, max(hzSeg(p.xy, a, elbow[v]) - 0.15, abs(az - 0.13) - 0.055));   // twin plates
        d = min(d, max(hzSeg(p.xy, elbow[v], wrist[v]) - 0.115, az - 0.085));
        d = min(d, max(min(length(p.xy - a), length(p.xy - elbow[v])) - 0.10, az - 0.24));
        d = min(d, max(length(p.xy - wrist[v]) - 0.12, az - 0.14));
        d = min(d, max(hzSeg(p.xy, wrist[v], tip[v]) - 0.050, abs(az - yaw[v].z) - 0.035));
        return d;
    }
    int rank(float z) const { return int(gmod(z, 4.0)); }
    float map(float3 p) const {
        float2 id = floor(p.xz / float2(2.9, 3.0) + 0.5);
        float3 q = float3(p.x - 2.9 * id.x, p.y, p.z - 3.0 * id.y);
        float edge = min(1.45 - abs(q.x), 1.5 - abs(q.z)) + 0.20;
        if (gmod(id.x, 2.0) > 0.5) q.x = -q.x;                                     // every other one is a mirror image
        float d = p.y > 2.75 ? p.y - 2.6 : arm(q, rank(id.y));
        return min(p.y, min(d * 0.92, edge));
    }
};
fragment float4 fs_robots(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    RobotScene s;
    for (int v = 0; v < 4; v++) {
        float late = 0.25 * float(v), b = max(u.beat - late, 0.0), k = floor(b), e = hzEase((b - k) * 1.5);
        float routine = gmod(floor(u.beat / 8.0), 4.0);
        float h0 = hash21(float2(gmod(k - 1.0, 8.0), routine)), h1 = hash21(float2(gmod(k, 8.0), routine));
        float g0 = hash21(float2(gmod(k - 1.0, 8.0) + 20.0, routine)), g1 = hash21(float2(gmod(k, 8.0) + 20.0, routine));
        float f0 = hash21(float2(gmod(k - 1.0, 8.0) + 40.0, routine)), f1 = hash21(float2(gmod(k, 8.0) + 40.0, routine));
        float y = 1.5 * (mix(h0, h1, e) - 0.5) * PI, sh = 0.55 * (mix(g0, g1, e) - 0.5) + 0.10, el = 0.55 + 1.5 * mix(f0, f1, e), wr = el + 0.5 + 0.9 * sin(b * PI);
        float bob = 0.07 * ago(hist, late * 60.0 / u.bpm).x;
        s.yaw[v] = float3(cos(y), sin(y), 0.045 + 0.075 * (1.0 - ago(hist, late * 60.0 / u.bpm).y));
        s.elbow[v] = float2(0.0, 0.72) + 0.92 * float2(sin(sh), cos(sh)) - float2(0.0, bob);
        s.wrist[v] = s.elbow[v] + 0.74 * float2(sin(el), cos(el));
        s.tip[v] = s.wrist[v] + 0.30 * float2(sin(wr), cos(wr));
    }
    float cut = floor(u.beat / 8.0), b = u.beat - cut * 8.0, h = hash11(cut + 4.9);
    float ang = 0.9 * (h - 0.5) + 0.03 * b + u.mouse.x, el = 0.12 + 0.42 * hash11(cut + 1.2) + 0.5 * max(u.mouse.y, -0.15), dist = 5.6 + 6.0 * hash11(cut + 7.4);
    float3 ta = float3(2.9 * floor(h * 9.0) + 0.16 * b, 1.15, 12.0 * floor(h * 5.0)), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el));
    float3 rd = camRay(uv, ro, ta, 0.0, 1.8);
    float3 back = float3(0.60, 0.66, 0.70), col = back;
    float tn = ro.y > 2.7 && rd.y < 0.0 ? (2.7 - ro.y) / rd.y : 0.1, tf = rd.y < 0.0 ? -ro.y / rd.y : 1e5;
    float t = ro.y > 2.7 && rd.y >= 0.0 ? -1.0 : hzMarch(s, ro, rd, tn, 42.0, 72, 0.98);
    if (t < 0.0 && tf < 42.0) t = tf;
    if (t > 0.0) {
        float3 x = ro + rd * t;
        bool fl = x.y < 0.004 + 0.0008 * t;
        float3 n = fl ? float3(0, 1, 0) : hzNormal(s, x, 0.004);
        float2 id = floor(x.xz / float2(2.9, 3.0) + 0.5);
        float3 q = float3(x.x - 2.9 * id.x, x.y, x.z - 3.0 * id.y);
        if (gmod(id.x, 2.0) > 0.5) q.x = -q.x;
        int v = s.rank(id.y);
        float3 l = normalize(float3(-0.5, 0.85, -0.35)), base;
        float2 y = s.yaw[v].xy;
        float2 p = float2(y.x * q.x + y.y * q.z, q.y);
        float gloss = 0.7, metal = 0.0;
        if (fl) {
            base = float3(0.52, 0.55, 0.56);
            float ring = length(q.xz);
            if (abs(ring - 1.18) < 0.06) base = fract((atan2(q.z, q.x) / TAU + 0.5) * 24.0) < 0.5 ? HZ_YELLOW : HZ_INK;
            gloss = 0.5;
        } else {
            base = HZ_ORANGE;
            float j = min(length(p - s.elbow[v]), min(length(p - float2(0.0, 0.72)), length(p - s.wrist[v])));
            if (hash21(id + 0.2) > 0.86) base = HZ_WHITE;
            if (j < 0.105 || q.y < 0.325) base = HZ_INK * 1.6;
            if (hzSeg(p, s.wrist[v], s.tip[v]) < 0.056 && length(p - s.wrist[v]) > 0.115) { base = float3(0.75); metal = 1.0; }
        }
        float sh = hzShadow(s, x + n * 0.02, l, 0.04, 3.2, 20, 17.0), ao = hzOcc(s, x, n, 0.20);
        col = hzLit(base, gloss, metal, n, rd, l, sh, ao, float3(1.25, 1.18, 1.05), float3(0.40, 0.46, 0.54));
        if (!fl) {                                                                  // the clap throws a spark
            float2 w = p - s.tip[v];
            col += float3(0.5, 0.8, 1.0) * 5.0 * exp(-dot(w, w) * 90.0) * pow(ago(hist, 0.25 * float(v) * 60.0 / u.bpm).y, 3.0);
        }
        col = mix(back, col, exp(-pow(t / 27.0, 3.0)));
    }
    return hzOut(col);
}

// 59. RUBBER - a floor of balls, each with a note value. Quarters, halves, eighths and whole notes all land exactly on
// their own beat, so the rows drift apart and meet again every bar. Volume is kept while they squash.
struct RubberScene {
    float beat;
    float4 ball(float2 id) const {                                                // height, vertical and flat radius, height above rest
        float row = gmod(id.y + 2.0 * gmod(id.x, 2.0), 4.0), len = row < 0.5 ? 1.0 : row < 1.5 ? 2.0 : row < 2.5 ? 0.5 : 4.0;
        float ph = beat / len + (gmod(id.x, 4.0) < 1.5 ? 0.0 : 0.5) * step(1.0, len);
        float x = fract(ph), R = 0.42, top = 1.75 * pow(len, 0.6);
        float y = 4.0 * top * x * (1.0 - x), hit = exp(-x * len * 13.0) + exp(-(1.0 - x) * len * 26.0), v = abs(1.0 - 2.0 * x);
        float sy = (1.0 - 0.42 * hit) * (1.0 + 0.16 * v * smoothstep(0.0, 0.4, y));
        return float4(R * sy + y, R * sy, R / sqrt(sy), y);
    }
    float map(float3 p) const {
        if (p.y > 5.0) return p.y - 4.7;
        float2 id = floor(p.xz / 1.5 + 0.5), q = p.xz - 1.5 * id;
        float4 b = ball(id);
        float3 e = float3(q.x, p.y - b.x, q.y), r = b.zyz;
        float k0 = length(e / r), k1 = length(e / (r * r));
        float d = k1 > 1e-5 ? k0 * (k0 - 1.0) / k1 : -0.1;
        float edge = 0.75 - max(abs(q.x), abs(q.y)) + 0.18;
        return min(d, max(edge, 0.12));
    }
};
static float3 rbFloor(float3 x, RubberScene s, constant U& u, float t) {
    float2 id = floor(x.xz / 1.5 + 0.5);
    float3 c = gmod(id.x + id.y, 2.0) < 0.5 ? float3(0.70, 0.69, 0.66) : float3(0.055, 0.058, 0.068);
    float occ = 0.0, ring = 0.0;
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {                 // blob shadows and landing rings
        float2 k = id + float2(float(i), float(j));
        float4 b = s.ball(k);
        float2 q = x.xz - 1.5 * k;
        float r = length(q), w = b.z * (1.0 + 0.7 * b.w);
        occ += exp(-r * r / (w * w) * 1.3) / (1.0 + 2.6 * b.w);
        float row = gmod(k.y + 2.0 * gmod(k.x, 2.0), 4.0), len = row < 0.5 ? 1.0 : row < 1.5 ? 2.0 : row < 2.5 ? 0.5 : 4.0;
        float age = fract(u.beat / len + (gmod(k.x, 4.0) < 1.5 ? 0.0 : 0.5) * step(1.0, len)) * len;
        ring += exp(-abs(r - 0.35 - 1.1 * age) * 26.0) * exp(-age * 4.5);
    }
    c *= 1.0 - 0.85 * min(occ, 1.0);
    return c * float3(1.25, 1.2, 1.1) + ring * HZ_ORANGE * 1.6;
}
fragment float4 fs_rubber(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = floor(u.beat / 8.0), b = u.beat - cut * 8.0, h = hash11(cut + 3.1);
    RubberScene s;
    s.beat = u.beat;
    float ang = TAU * h + 0.05 * b + 2.0 * u.mouse.x, el = 0.16 + 0.42 * hash11(cut + 5.0) + 0.5 * max(u.mouse.y, -0.1), dist = 8.0 + 5.0 * hash11(cut + 9.9);
    float3 ta = float3(0.35 * u.beat, 1.0, 0.2 * u.beat), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el));
    float3 rd = camRay(uv, ro, ta, 0.0, 1.9), back = mix(float3(0.98, 0.22, 0.03), float3(0.62, 0.055, 0.03), smoothstep(-0.1, 0.5, rd.y)), col = back;
    float3 l = normalize(float3(-0.4, 0.9, -0.3));
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e5, t = hzMarch(s, ro, rd, 0.1, min(tf, 46.0), 64, 0.95);
    float far = 0.0;
    if (t > 0.0 && t < tf) {
        float3 x = ro + rd * t;
        float2 id = floor(x.xz / 1.5 + 0.5);
        float4 a = s.ball(id);
        float3 e = x - float3(1.5 * id.x, a.x, 1.5 * id.y), n = normalize(e / (a.zyz * a.zyz)), r = reflect(rd, n);
        float row = gmod(id.y + 2.0 * gmod(id.x, 2.0), 4.0);
        float3 base = row < 0.5 ? HZ_ORANGE : row < 1.5 ? HZ_WHITE : row < 2.5 ? HZ_YELLOW : float3(0.72, 0.74, 0.78);
        float metal = row > 2.5 ? 1.0 : 0.0, ao = 0.55 + 0.45 * smoothstep(-0.9, 0.6, n.y + a.w);
        col = hzLit(base, 1.0, metal, n, rd, l, 1.0, ao, float3(1.1, 1.05, 0.95), float3(0.42, 0.36, 0.34));
        if (r.y < 0.0) {                                                            // the floor, seen in the ball
            float3 g = rbFloor(x - r * x.y / r.y, s, u, 0.0);
            float fr = 0.04 + 0.96 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0), w = metal > 0.5 ? 0.85 : fr;
            col = mix(col, g, w * exp(x.y / r.y * 0.15));
        } else if (metal > 0.5) col = mix(col, hzStudio(r) * base, 0.6);
        far = t;
    } else if (tf < 80.0) {
        float3 x = ro + rd * tf, r = float3(rd.x, -rd.y, rd.z);
        col = rbFloor(x, s, u, tf);
        float fr = 0.05 + 0.95 * pow(1.0 - r.y, 5.0), t2 = tf < 24.0 ? hzMarch(s, x, r, 0.03, 9.0, 26, 1.0) : -1.0;
        float3 m = back * 0.8;
        if (t2 > 0.0) {
            float3 y = x + r * t2;
            float2 id = floor(y.xz / 1.5 + 0.5);
            float4 a = s.ball(id);
            float3 n = normalize((y - float3(1.5 * id.x, a.x, 1.5 * id.y)) / (a.zyz * a.zyz));
            float row = gmod(id.y + 2.0 * gmod(id.x, 2.0), 4.0);
            m = (row < 0.5 ? HZ_ORANGE : row < 1.5 ? HZ_WHITE : row < 2.5 ? HZ_YELLOW : float3(0.5)) * (0.35 + 0.8 * max(dot(n, l), 0.0));
        }
        col = mix(col, m, 0.12 + 0.75 * fr);
        far = tf;
    }
    col = mix(back, col, exp(-pow(far / 30.0, 3.0)));
    return hzOut(col);
}

// 60. ONE SHEET - a single sheet of paper in the Miura fold. Folding never bends or stretches a panel, so what is
// printed on it stays exact: every pattern below is read in the paper's own coordinates, not in space.
struct SheetScene {
    float H, S, V, L;                                                           // height, half pitch x, zigzag, half pitch y
    float tri(float x) const { return abs(x - 2.0 * floor(x * 0.5 + 0.5)); }            // 0 at even, 1 at odd integers
    float height(float2 p) const { return H * tri((p.y - V * tri(p.x / S)) / L); }
    float map(float3 p) const { float g = H / L; return (p.y - height(p.xz)) / sqrt(1.0 + g * g * (1.0 + V * V / (S * S))); }
};
fragment float4 fs_sheet(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float k = floor(u.beat / 2.0), f = u.beat - 2.0 * k;                         // a new fold every two beats
    float a0 = hash11(gmod(k - 1.0, 64.0) * 1.31 + 0.2), a1 = hash11(gmod(k, 64.0) * 1.31 + 0.2);
    float th = mix(0.18 + 1.12 * a0, 0.18 + 1.12 * a1, hzEase(f * 0.75)) + 0.10 * u.kick;
    float ga = 1.02, ct = cos(th), tg = tan(ga), w = sqrt(1.0 + ct * ct * tg * tg);
    SheetScene s;
    s.H = sin(th) * sin(ga); s.S = ct * tg / w; s.V = 1.0 / w; s.L = sqrt(1.0 - s.H * s.H);         // panel edges are 1 x 1, always
    float cut = floor(u.beat / 8.0), b = u.beat - cut * 8.0, h = hash11(cut + 6.3);
    float ang = TAU * h + 0.05 * b + 2.0 * u.mouse.x, el = 0.55 + 0.55 * hash11(cut + 0.8) + 0.4 * u.mouse.y, dist = 8.5 + 3.0 * h;
    float3 ta = float3(0.0), ro = dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.25 * (h - 0.5), 1.8);
    float3 back = float3(0.96, 0.18, 0.015), col = back;
    if (rd.y < -0.02) {
        float t = (1.0 * s.H - ro.y) / rd.y, tp = t, te = -ro.y / rd.y;
        float d = 0.0;
        for (int i = 0; i < 44; i++) { d = s.map(ro + rd * t); if (d < 0.0006 * t) break; t += d; }
        t = min(t, te);
        float3 x = ro + rd * t;
        float2 q = float2(x.x / s.S, 0.0);
        q.y = (x.z - s.V * s.tri(q.x)) / s.L;                                      // the crease grid: panel = whole numbers
        float2 id = floor(q), c = q - id;
        float sx = gmod(id.x, 2.0) < 0.5 ? 1.0 : -1.0, sy = gmod(id.y, 2.0) < 0.5 ? 1.0 : -1.0;
        float gy = sy * s.H / s.L;
        float3 n = normalize(float3(gy * sx * s.V / s.S, 1.0, -gy));
        float3 l = normalize(float3(-0.62, 0.62, 0.35));
        float sh = 1.0, st = max(0.08 * s.H, 0.02);
        for (int i = 1; i <= 14; i++) { float3 y = x + n * 0.01 + l * st * float(i) * 1.25; sh = min(sh, 1.0 + (y.y - s.height(y.xz)) * 14.0 / (0.6 + 0.3 * float(i))); }
        sh = clamp(sh, 0.0, 1.0);
        // print: one motif per panel, in the paper's coordinates (edges of length 1, corner angle ga)
        float pick = hash21(id + floor(u.beat / 8.0) * 0.0 + 0.6);
        float2 m = c - 0.5;
        float3 paper = float3(0.86, 0.84, 0.79), ink = HZ_INK;
        float3 print = paper;
        if (pick < 0.22) print = length(m) < 0.30 ? HZ_ORANGE : paper;
        else if (pick < 0.40) print = fract(c.x * 6.0) < 0.5 ? ink : paper;
        else if (pick < 0.54) print = HZ_TEAL;
        else if (pick < 0.68) { float2 g = fract(c * 8.0) - 0.5; print = length(g) < 0.12 + 0.40 * c.y ? ink : paper; }
        else if (pick < 0.80) print = c.x + c.y < 1.0 ? HZ_YELLOW : paper;
        else if (pick < 0.90) { uint ch = 65u + uint(hash21(id + 7.0) * 25.9); print = glyphBit(ch, float2(c.x * 9.0 - 2.0, (1.0 - c.y) * 11.0 - 2.0)) > 0.5 ? ink : HZ_ORANGE; }
        float flash = ago(hist, 0.02 * length(id)).y * step(0.80, hash21(id + floor(u.beat) * 3.0));
        print = mix(print, float3(1.0, 0.55, 0.2), 0.7 * flash);
        float2 e = min(c, 1.0 - c);
        float crease = smoothstep(0.0, 0.018, min(e.x, e.y)), low = mix(0.45, 1.0, smoothstep(0.0, 0.9, s.tri(q.y)));
        float ao = mix(1.0, low, s.H);
        float through = 0.16 * (1.0 - max(dot(n, l), 0.0)) * (1.0 - s.H * 0.5);       // light through the paper
        col = print * (float3(1.35, 1.25, 1.05) * (max(dot(n, l), 0.0) * sh + through) + float3(0.36, 0.42, 0.52) * (0.5 + 0.5 * n.y) * ao) * (0.80 + 0.20 * crease);
        float fibre = vnoise2(q * float2(90.0, 70.0));
        col *= 0.95 + 0.08 * fibre;
        float2 lim = abs(q) - 14.0;                                                // the sheet has an edge
        col = mix(col, back * 0.9, smoothstep(9.0, 16.0, t - dist));
        if (lim.x > 0.0 || lim.y > 0.0) col = back;
    }
    return hzOut(col);
}

// 61. ONE SEED - one branch, folded over and over: each level is the same twig, seen in a mirror. A level grows every
// two bars; the wind is the bass line, and the blossoms open on the snare.
struct SeedScene {
    float grow, bloom;
    float2x2 lean[2], spin;
    int levels;
    // x = distance to wood, y = to blossom, z = level of the wood
    float3 parts(float3 p) const {
        float s = 1.0, wood = 1e5, lev = 0.0, fl = 1e5;
        for (int i = 0; i < levels; i++) {
            float g = clamp(grow - float(i), 0.0, 1.0), L = g * (i == 0 ? 1.45 : 1.0);
            float y = clamp(p.y, 0.0, L), d = (length(float3(p.x, p.y - y, p.z)) - mix(0.125, 0.090, L > 0.0 ? y / max(L, 1e-3) : 0.0) * (0.25 + 0.75 * clamp((grow - float(i)) * 0.4, 0.0, 1.0))) * s;
            if (d < wood) { wood = d; lev = float(i); }
            p.y -= L;
            if (i > 2) fl = min(fl, length(p) * s - 0.115 * bloom * g * (0.7 + 0.6 * fract(float(i) * 0.61)));   // blossoms keep their size, twigs do not
            if (i == levels - 1 || g < 1.0) break;
            p.x = abs(p.x);
            p.xy = lean[i & 1] * p.xy;
            p.xz = spin * p.xz;
            p /= 0.735; s *= 0.735;
        }
        return float3(wood, fl, lev);
    }
    float map(float3 p) const { float3 a = parts(p); return min(min(a.x, a.y), p.y + 0.02 * 0.0); }
};
fragment float4 fs_seed(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    SeedScene s;
    s.grow = 1.0 + u.beat / 5.0 + 0.10 * u.kick;
    s.levels = clamp(int(s.grow) + 1, 1, 9);
    s.bloom = smoothstep(3.0, 6.5, s.grow) * (0.72 + 0.42 * u.snare);
    float wind = 0.05 * sin(u.beat * PI * 0.5) + 0.05 * u.bass;
    s.lean[0] = rot2(0.52 + wind); s.lean[1] = rot2(0.44 - wind);            // branches lean out from the mirror
    s.spin = rot2(1.95 + 0.10 * sin(u.beat * PI / 16.0));
    float ang = 0.12 * u.beat + 2.0 * u.mouse.x, zoom = smoothstep(0.0, 26.0, u.beat), el = 0.10 + 0.10 * sin(u.beat * 0.07) + 0.5 * max(u.mouse.y, -0.1);
    float dist = mix(3.6, 6.9, zoom);
    float3 ta = float3(0.0, mix(0.9, 1.85, zoom), 0.0), ro = ta + dist * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(uv, ro, ta, 0.0, 2.0);
    float2 disc = uv - float2(0.0, 0.16);                                          // a paper sun that beats
    float3 back = mix(float3(0.78, 0.80, 0.74), float3(0.50, 0.66, 0.66), smoothstep(-0.6, 1.0, uv.y));
    float rad = 0.80 + 0.05 * u.kick;
    back = mix(back, float3(1.0, 0.17, 0.02), smoothstep(rad + 0.004, rad - 0.004, length(disc)));
    float3 col = back, l = normalize(float3(-0.5, 0.75, -0.45)), c0 = float3(0.0, 1.9, 0.0);
    float3 oc = ro - c0;
    float bb = dot(oc, rd), dd = bb * bb - dot(oc, oc) + 3.6 * 3.6, tf = rd.y < 0.0 ? -ro.y / rd.y : 1e5, t = -1.0;
    if (dd > 0.0) t = hzMarch(s, ro, rd, max(-bb - sqrt(dd), 0.05), min(-bb + sqrt(dd), tf + 0.1), 72, 0.92);
    bool fl = false;
    if ((t < 0.0 || t > tf) && tf < 60.0) { t = tf; fl = true; }
    if (t > 0.0) {
        float3 x = ro + rd * t, a = s.parts(x), n = fl || x.y < 0.003 + 0.001 * t ? float3(0, 1, 0) : hzNormal(s, x, 0.003);
        fl = fl || x.y < 0.003 + 0.001 * t;
        bool in3 = length(x) < 5.0;
        float sh = in3 ? hzShadow(s, x + n * 0.015, l, 0.03, 5.0, 22, 10.0) : 1.0, ao = in3 ? hzOcc(s, x, n, 0.12) : 1.0;
        float3 base = fl ? float3(0.74, 0.76, 0.70) : a.y < a.x ? mix(float3(0.95, 0.78, 0.72), float3(0.98, 0.16, 0.10), step(0.45, hash31(floor(x * 4.0)))) : mix(HZ_INK * 1.6, float3(0.20, 0.10, 0.06), a.z / 8.0);
        float3 c = hzLit(base, fl ? 0.1 : 0.6, 0.0, n, rd, l, sh, ao, float3(1.15, 1.05, 0.92), float3(0.42, 0.48, 0.52));
        if (!fl && a.y < a.x) c += base * (0.12 + 0.9 * u.snare);
        float fade = fl ? exp(-pow(length(x.xz) / 6.5, 4.0)) : 1.0;
        if (fl) {                                                                   // roots of light run out on the kick
            float r = length(x.xz), an = atan2(x.z, x.x);
            float vein = smoothstep(0.10, 0.02, abs(sin(an * 4.0 + 1.6 * vnoise2(float2(r * 1.6, 3.0)) * r)) * min(r, 1.6));
            c = mix(c, float3(1.1, 0.20, 0.02), vein * pow(ago(hist, r * 0.11).x, 2.0) * exp(-r * 0.30));
        }
        col = mix(back, c, fade);
    }
    return hzOut(col);
}
