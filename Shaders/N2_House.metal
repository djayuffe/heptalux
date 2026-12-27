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
    float3 fog = float3(0.030, 0.030, 0.030), col = fog;
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.003 + 0.0005 * t), m = s.near(x);
        float pick = fract(m.z * 7.3 + m.y * 0.31);
        float3 base = pick < 0.28 ? HZ_OCHRE : pick < 0.46 ? HZ_WHITE : pick < 0.62 ? HZ_YELLOW : pick < 0.76 ? HZ_TEAL : HZ_INK * 1.8;
        float ao = hzOcc(s, x, n, 0.18);
        float3 l = normalize(float3(0.3, 0.8, -0.5));
        col = hzLit(base, 1.0, 0.0, n, rd, l, ao, ao, float3(0.95, 0.93, 0.88), float3(0.17, 0.17, 0.17));
        float ring = smoothstep(0.06, 0.03, abs(fract(x.z * 0.5 + m.y * 0.37) - 0.5));               // cable ties
        col = mix(col, col * 0.25, ring);
        float far = max(x.z - ro.z, 0.0), kind = gmod(m.y, 3.0);
        float4 a = ago(hist, far * 0.09);
        float pulse = kind < 0.5 ? a.x : kind < 1.5 ? a.y : a.w;
        float3 hot = kind < 0.5 ? float3(1.0, 0.55, 0.12) : kind < 1.5 ? float3(0.95, 0.92, 0.85) : float3(0.55, 0.53, 0.48);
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
    float3 back = float3(0.60, 0.60, 0.58), col = back;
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
            col += float3(1.0, 0.95, 0.85) * 2.0 * exp(-dot(w, w) * 90.0) * pow(ago(hist, 0.25 * float(v) * 60.0 / u.bpm).y, 3.0);
        }
        col = mix(back, col, exp(-pow(t / 27.0, 3.0)));
    }
    return hzOut(col);
}
