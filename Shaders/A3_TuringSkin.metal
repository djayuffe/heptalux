// 18. TURING SKIN - Gray-Scott reaction and diffusion living on a torus that it deforms.
// Coral, mitosis, maze and holes trade places with the chords.
kernel void turing_step(constant U& u [[buffer(0)]], texture2d<float, access::read> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                        uint2 g [[thread_position_in_grid]]) {
    int2 sz = int2(int(src.get_width()), int(src.get_height()));
    if (u.frame < 0.5) {
        float2 cell = floor(float2(g) / 24.0);
        float2 f = fract(float2(g) / 24.0) - 0.5;
        float on = step(0.80, hash21(cell + 3.0)) * step(length(f), 0.30);
        dst.write(float4(1.0 - 0.5 * on, 0.35 * on, 0.0, 1.0), g);
        return;
    }
    float2 c = float2(0.0), a = float2(0.0);
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        int2 q = (int2(g) + int2(x, y) + sz) % sz;
        float2 s = src.read(uint2(q)).xy;
        if (x == 0 && y == 0) c = s;
        else a += s * ((x == 0 || y == 0) ? 0.20 : 0.05);
    }
    float2 lap = a - c;
    const float2 P[4] = { float2(0.0545, 0.0620), float2(0.0367, 0.0649), float2(0.0290, 0.0570), float2(0.0420, 0.0610) };
    int i = int(u.chord) & 3;
    float2 fk = mix(float3(P[(i + 3) & 3], 0.0), float3(P[i], 0.0), smoothstep(0.0, 3.0, u.chordBeats)).xy;
    float r = c.x * c.y * c.y;
    float2 n = c + float2(lap.x - r + fk.x * (1.0 - c.x), 0.5 * lap.y + r - (fk.x + fk.y) * c.y);
    // the kick plants a ring of seeds that walks round the tube
    float2 w = float2(g) / float2(float(sz.x), float(sz.y));
    float ph = fract(floor(u.beat) * 0.618);
    float d = abs(fract(w.x - ph + 0.5) - 0.5);
    n.y += 0.020 * u.kick * smoothstep(0.004, 0.0, d) * step(0.6, sin(w.y * TAU * 9.0));
    dst.write(float4(clamp(n.x, 0.0, 1.0), clamp(n.y, 0.0, 1.0), 0.0, 1.0), g);
}
static float2 skinUV(float3 p, float t) {
    float q = length(p.xz) - 1.55;
    return float2(atan2(p.z, p.x) / TAU + t * 0.010, atan2(p.y, q) / TAU + t * 0.018);
}
static float skinMap(float3 p, constant U& u, texture2d<float> gs, thread float& v) {
    constexpr sampler smp(filter::linear, address::repeat);
    float q = length(p.xz) - 1.55;
    float d = length(float2(q, p.y)) - 0.62 - 0.03 * u.bass;
    v = 0.0;
    if (d > 0.22) return d - 0.14;
    v = smoothstep(0.08, 0.34, gs.sample(smp, skinUV(p, u.time)).y);
    return (d - 0.11 * v) * 0.62;
}
fragment float4 fs_turing(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float> gs [[texture(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.16 + u.mouse.x * 2.0, el = 0.62 + 0.42 * sin(u.time * 0.21) + u.mouse.y;
    float3 ro = 4.5 * float3(sin(a) * cos(el), sin(el), cos(a) * cos(el));
    float3 rd = camRay(uv, ro, float3(0.0, -0.05, 0.0), 0.2 * sin(u.time * 0.13), 1.6);
    float3 hA = neon(0.95 + 0.07 * u.chord), hB = neon(0.45 + 0.07 * u.chord);
    float3 bg = float3(0.010, 0.008, 0.022) + hB * hB * 0.05 * exp(-dot(uv, uv) * 0.9) * (0.5 + u.kick);
    float b = dot(ro, rd), disc = b * b - dot(ro, ro) + 5.6;
    if (disc < 0.0) return float4(bg, 1.0);
    float t = -b - sqrt(disc), end = -b + sqrt(disc), v = 0.0;
    bool hit = false;
    for (int i = 0; i < 90 && t < end; i++) {
        float d = skinMap(ro + rd * t, u, gs, v);
        if (d < 0.0014) { hit = true; break; }
        t += d;
    }
    if (!hit) return float4(bg, 1.0);
    float3 p = ro + rd * t;
    float2 e = float2(0.006, -0.006);
    float dm;
    float3 n = normalize(e.xyy * skinMap(p + e.xyy, u, gs, dm) + e.yyx * skinMap(p + e.yyx, u, gs, dm) +
                         e.yxy * skinMap(p + e.yxy, u, gs, dm) + e.xxx * skinMap(p + e.xxx, u, gs, dm));
    float3 r = reflect(rd, n);
    float rim = pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 3.0);
    float3 l = normalize(float3(0.5, 0.9, 0.4));
    float dif = max(dot(n, l), 0.0);
    float pt = skinUV(p, 0.0).x + 0.5;
    float w = ago(hist, abs(fract(pt - 0.25) - 0.5) * 2.4).x;                // beats run both ways round the ring
    float3 base = mix(hB * hB * 0.10 + 0.01, mix(hA, float3(1.0, 0.85, 0.7), 0.25), v);
    float3 c = base * (0.10 + 0.85 * dif) + pow(max(dot(r, l), 0.0), mix(18.0, 70.0, v)) * 0.9;
    c += (0.5 + 0.5 * cos(TAU * (rim + v * 0.5) + float3(0.0, 2.0, 4.0))) * rim * 0.5;
    c += hB * (1.0 - v) * (0.05 + 1.9 * w);                                  // light leaks up between the ridges
    return float4(c, 1.0);
}
