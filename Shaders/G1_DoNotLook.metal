// 36. DO NOT LOOK - a thing that grows only where nobody is looking. Rays from the camera mark every cell of it that is
// visible. What is seen stops growing, pales, turns to stone and crumbles; what is hidden grows, in full colour. So the
// gaze eats its way in, always laying bare something no eye has touched, and the far side heals. The eye blinks.
constant int SHY = 96;
constant float SHYL = 1.25;                                                   // half width of the volume
constexpr sampler ssmp(filter::linear, address::clamp_to_edge);
static float shyLid(float beat) {                                            // 0 open, 1 shut; a blink every eight beats, one beat long
    float x = gmod(beat - 6.75, 8.0);
    return beat < 4.0 ? 0.0 : smoothstep(0.0, 0.25, x) * (1.0 - smoothstep(1.25, 1.6, x));
}
struct ShyEye { float3 ro, ta; float roll; };
static ShyEye shyEye(constant U& u) {
    float shot = floor((u.beat + 0.65) / 8.0), q = u.beat / 8.0 - shot, side = gmod(shot, 2.0) * 2.0 - 1.0;      // it looks elsewhere after every blink
    float a = shot * 2.4 + side * 0.55 * q + 0.4 + u.mouse.x * 2.5, e = 0.55 * sin(shot * 1.9 + 0.4) + 0.12 * q + u.mouse.y, d = 2.75 - 0.65 * hash11(shot + 3.0) - 0.30 * q;
    ShyEye o;
    o.ro = d * float3(cos(e) * sin(a), sin(e), cos(e) * cos(a));
    o.ta = float3(0.12 * sin(shot * 3.1), 0.10 * cos(shot * 2.3), 0.0);
    o.roll = 0.10 * sin(shot * 1.3);
    return o;
}
static float3 shyCell(uint3 g) { return ((float3(g) + 0.5) / float(SHY) * 2.0 - 1.0) * SHYL; }
static float shyBody(float3 p, float beat) {                                   // how far inside the outline it wants to fill, changing every 16 beats
    float k = gmod(floor((beat + 0.65) / 16.0), 4.0), a;
    p *= 1.0 + 0.11 * sin(p.x * 4.1 + 1.0) * sin(p.y * 3.7 + k * 2.0) + 0.09 * sin(p.z * 5.3) * sin(p.x * 3.1 + 2.0);
    a = length(p) - 1.02;
    if (k > 2.5) { float2 q = float2(length(p.xz) - 0.70, p.y); return -(length(q) - 0.40); }
    if (k > 1.5) { float3 q = abs(p) - 0.80; return -(length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - 0.08); }
    if (k > 0.5) { float3 q = float3(p.x, abs(p.y) - 0.52, p.z); return -(length(q) - 0.62); }
    return -a;
}
// x: matter 0..1, y: how long it has been stared at, z: free cells around it (a lower bound), w: its colour
// Beyond the outline the pattern is told "half full", or the emptiness there would make it grow a shell.
static float shyTaste(texture3d<float> src, float3 c, float beat) { return mix(0.46, src.sample(ssmp, c).x, smoothstep(-0.02, 0.02, shyBody((c * 2.0 - 1.0) * SHYL, beat))); }
kernel void shy_seed(constant U& u [[buffer(0)]], device float* seen [[buffer(1)]], texture3d<float, access::write> dst [[texture(1)]], uint3 g [[thread_position_in_grid]]) {
    float3 p = shyCell(g);
    float n = fbm3(p * 9.0 + 3.0);
    dst.write(float4(n > 0.48 && shyBody(p, 0.0) > 0.0 ? 1.0 : 0.0, 0.0, 0.0, fract(length(p) * 0.5)), g);
    seen[(int(g.z) * SHY + int(g.y)) * SHY + int(g.x)] = -100.0;
}
kernel void shy_grow(constant U& u [[buffer(0)]], device const float* seen [[buffer(1)]], texture3d<float> src [[texture(0)]], texture3d<float, access::write> dst [[texture(1)]], uint3 g [[thread_position_in_grid]]) {
    float3 c = (float3(g) + 0.5) / float(SHY), p = shyCell(g);
    float4 o = src.sample(ssmp, c);
    bool warm = u.trans > 0.5, watched = !warm && u.time - seen[(int(g.z) * SHY + int(g.y)) * SHY + int(g.x)] < 0.09;
    float dt = warm ? 0.12 : 1.0 / 30.0, h = 1.0 / float(SHY), n = vnoise(p * 6.0 + 9.0), z = 32.0;
    // near friends help, distant ones hinder: the pattern of corals, everywhere in space
    float a = 0.0, b = 0.0;
    for (int i = 0; i < 6; i++) {
        float3 d = float3(i / 2 == 0 ? 1.0 : 0.0, i / 2 == 1 ? 1.0 : 0.0, i / 2 == 2 ? 1.0 : 0.0) * (i % 2 == 0 ? 1.0 : -1.0);
        a += shyTaste(src, c + d * h * 2.6, u.beat);
        b += shyTaste(src, c + d * h * 6.5, u.beat);
        z = min(z, src.sample(ssmp, c + d * h).z);
    }
    for (int i = 0; i < 8; i++) {
        float3 d = float3(i % 2 == 0 ? 0.577 : -0.577, (i / 2) % 2 == 0 ? 0.577 : -0.577, i / 4 == 0 ? 0.577 : -0.577);
        a += shyTaste(src, c + d * h * 2.6, u.beat);
        b += shyTaste(src, c + d * h * 6.5, u.beat);
    }
    float body = shyBody(p, u.beat), want = smoothstep(-0.035, 0.035, (a - b) / 14.0 - 0.020) * smoothstep(-0.05, 0.03, body);
    if (watched) {
        ShyEye eye = shyEye(u);
        float3 f = normalize(eye.ta - eye.ro), w = p - eye.ro;
        float centre = exp(-3.0 * dot(w - f * dot(w, f), w - f * dot(w, f)));   // the middle of the gaze burns
        o.y = min(o.y + dt * (0.22 + 0.75 * centre) * (0.35 + 1.3 * n) * (1.0 + 0.8 * u.kick), 1.0);
        if (o.y > 0.70) o.x = max(o.x - dt * 3.0, 0.0);
    } else {
        o.y = max(o.y - dt * 1.6, 0.0);
        float was = o.x;
        o.x += (want - o.x) * min(dt * (warm ? 4.0 : 6.5), 1.0);
        if (was < 0.5 && o.x >= 0.5) { o.w = fract(u.time * 0.043 + length(p) * 0.35 + 0.08 * n); o.y = 0.0; }
    }
    o.z = o.x > 0.20 ? 0.0 : min(z + 1.0, 24.0);
    dst.write(o, g);
}
static float shyTrace(float3 ro, float3 rd, texture3d<float> vol, int steps) {       // distance to the surface, or -1
    float3 inv = 1.0 / (rd + float3(rd.x < 0.0 ? -1e-6 : 1e-6, rd.y < 0.0 ? -1e-6 : 1e-6, rd.z < 0.0 ? -1e-6 : 1e-6)), a = (-SHYL - ro) * inv, b = (SHYL - ro) * inv, lo = min(a, b), hi = max(a, b);
    float t = max(max(lo.x, max(lo.y, lo.z)), 0.0) + 1e-3, t1 = min(hi.x, min(hi.y, hi.z)), h = 2.0 * SHYL / float(SHY), last = 0.0, tl = t;
    for (int i = 0; i < steps && t < t1; i++) {
        float4 v = vol.sample(ssmp, (ro + rd * t) / SHYL * 0.5 + 0.5);
        if (v.x > 0.5) return mix(tl, t, clamp((0.5 - last) / max(v.x - last, 1e-3), 0.0, 1.0));
        last = v.x; tl = t;
        t += h * max(0.65, (v.z - 1.0) * 0.57);                                // the count is in steps along the axes, hence 1 / sqrt(3)
    }
    return -1.0;
}
kernel void shy_look(constant U& u [[buffer(0)]], device float* seen [[buffer(1)]], texture3d<float> vol [[texture(0)]], uint2 g [[thread_position_in_grid]]) {
    if (shyLid(u.beat) > 0.75) return;                                       // eyes shut: nothing is seen
    ShyEye e = shyEye(u);
    float2 uv = (float2(g) + float2(hash21(float2(g) + u.frame), hash21(float2(g) + u.frame + 77.0))) / float2(256.0, 144.0);
    float3 rd = camRay(centred(uv, u.res), e.ro, e.ta, e.roll, 1.7);
    float t = shyTrace(e.ro, rd, vol, 110);
    if (t < 0.0) return;
    float3 c = floor(((e.ro + rd * (t + 0.012)) / SHYL * 0.5 + 0.5) * float(SHY));
    for (int i = 0; i < 27; i++) {
        float3 q = clamp(c + float3(float(i % 3), float((i / 3) % 3), float(i / 9)) - 1.0, 0.0, float(SHY - 1));
        seen[(int(q.z) * SHY + int(q.y)) * SHY + int(q.x)] = u.time;
    }
}
fragment float4 fs_shy(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture3d<float> vol [[texture(2)]]) {
    ShyEye e = shyEye(u);
    float2 q = centred(in.uv, u.res);
    float3 rd = camRay(q, e.ro, e.ta, e.roll, 1.7);
    float bq = dot(e.ro, rd), miss = length(e.ro - rd * bq);
    float3 col = float3(0.002, 0.003, 0.006) + float3(0.012, 0.030, 0.050) * exp(-miss * 1.3) * (0.7 + 0.6 * u.kick);
    float t = shyTrace(e.ro, rd, vol, 150);
    if (t > 0.0) {
        float3 x = e.ro + rd * t, c = x / SHYL * 0.5 + 0.5;
        float h = 1.6 / float(SHY);
        float3 n = -normalize(float3(vol.sample(ssmp, c + float3(h, 0.0, 0.0)).x - vol.sample(ssmp, c - float3(h, 0.0, 0.0)).x, vol.sample(ssmp, c + float3(0.0, h, 0.0)).x - vol.sample(ssmp, c - float3(0.0, h, 0.0)).x,
                                     vol.sample(ssmp, c + float3(0.0, 0.0, h)).x - vol.sample(ssmp, c - float3(0.0, 0.0, h)).x) + 1e-6);
        float4 v = vol.sample(ssmp, c - n * 0.6 / float(SHY));
        float ao = 1.0 - 0.45 * vol.sample(ssmp, c + n * 3.0 / float(SHY)).x - 0.35 * vol.sample(ssmp, c + n * 6.0 / float(SHY)).x - 0.20 * vol.sample(ssmp, c + n * 10.0 / float(SHY)).x;
        float grain = vnoise(x * 26.0), stare = clamp(v.y + 0.05 * (grain - 0.5), 0.0, 1.0), live = exp(-stare * stare * 16.0), deep = smoothstep(1.05, 0.35, length(x));
        float3 L = normalize(float3(0.5, 0.8, 0.35)), hue = cosPal(0.90 + 0.95 * v.w + 0.45 * deep, float3(0.0, 0.36, 0.62));
        hue = hue * hue * 1.25;
        float dif = max(dot(n, L), 0.0), rim = pow(1.0 - max(-dot(n, rd), 0.0), 3.0), sp = pow(max(dot(reflect(rd, n), L), 0.0), 30.0);
        float3 stone = mix(float3(0.10, 0.12, 0.16), float3(0.22, 0.22, 0.23), grain);
        float3 lit = mix(stone, hue, live) * (float3(1.15, 1.05, 0.92) * dif + float3(0.10, 0.15, 0.22) * (0.6 + 0.4 * n.y)) * ao;
        lit += hue * live * (0.55 + 0.9 * rim + 0.7 * u.bass) * (0.45 + 0.55 * ao);        // what no one has seen yet still shines
        lit += float3(1.0, 0.33, 0.06) * smoothstep(0.60, 0.70, stare) * (0.25 + 1.5 * u.snare) * (0.3 + rim);     // the edge that is crumbling
        lit += sp * (0.10 + 0.6 * live) * ao + float3(0.10, 0.16, 0.22) * rim * ao;
        col = mix(col, lit, exp(-max(t - 1.6, 0.0) * 0.22));
    }
    // the eyelids
    float lid = shyLid(u.beat), open = mix(1.55, -0.12, lid), edge = open - 0.30 * q.x * q.x * lid;
    col *= smoothstep(-0.02, 0.10, edge - abs(q.y + 0.12 * lid));
    return float4(col, 1.0);
}
