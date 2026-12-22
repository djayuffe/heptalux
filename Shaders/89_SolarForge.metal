// 15. SOLAR FORGE - a boiling star. The granules are a Kuramoto-Sivashinsky equation on the sphere:
// cells swell, split and die at sharp dark lanes, and freeze where the magnetic field is strong - the
// sunspots. The loops are true field lines of those spots, the corona is rooted in the cells below it.
constant int SUN_Q = 10;
constant float SUN_L = 80.0;                                                 // inverse length unit of the equation
constant float SUN_E = 0.019;
// Five pairs of magnetic poles just under the surface; each pair surfaces, lives and sinks.
static void sunPoles(float t, thread float4* q) {
    for (int i = 0; i < SUN_Q / 2; i++) {
        float f = float(i), life = t * 0.075 + f * 0.37, gen = floor(life);
        float h1 = hash11(f * 7.3 + gen * 3.1 + 1.0), h2 = hash11(f * 3.7 + gen * 5.9 + 2.0), h3 = hash11(f * 9.1 + gen * 1.7 + 4.0);
        float th = (f + 0.6 * h1) * TAU * 0.4, z = 0.9 * h2 - 0.45, s = sqrt(1.0 - z * z);
        float3 up = float3(cos(th) * s, z, sin(th) * s), a, b;
        orbFrame(up, a, b);
        float w = 0.13 + 0.13 * h3, tilt = 0.7 * (h1 - 0.5), g = sin(PI * fract(life));
        float3 d = a * cos(tilt) + b * sin(tilt);
        q[i * 2] = float4((up * cos(w) + d * sin(w)) * 0.93, 0.055 * g);
        q[i * 2 + 1] = float4((up * cos(w) - d * sin(w)) * 0.93, -0.055 * g);
    }
}
static float3 sunB(float3 x, thread const float4* q) {
    float r2 = dot(x, x);
    float3 s = 0.10 * x / (r2 * sqrt(r2));                                   // the open, radial wind field
    for (int i = 0; i < SUN_Q; i++) {
        float3 d = x - q[i].xyz;
        float k = dot(d, d);
        s += q[i].w * d / (k * sqrt(k));
    }
    return s;
}
kernel void sun_a(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                  uint2 g [[thread_position_in_grid]]) {
    float3 n = octaDir(g, float(dst.get_width())), gr;
    if (u.frame < 0.5) { dst.write(float4(2.0 * (vnoise(n * 23.0) - 0.5), 0.0, 0.0, 1.0), g); return; }
    float4 q[10];
    sunPoles(u.time, q);
    float spot = smoothstep(1.3, 3.8, abs(dot(sunB(n, q), n)));
    float l = orbLaplace(src, n, SUN_E, 0, gr) / (SUN_L * SUN_L);
    dst.write(float4(src.read(g).x, l, 0.5 * dot(gr, gr) / (SUN_L * SUN_L), spot), g);
}
kernel void sun_b(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                  uint2 g [[thread_position_in_grid]]) {
    float3 n = octaDir(g, float(dst.get_width())), gr;
    float4 c = src.read(g);
    float ll = orbLaplace(src, n, SUN_E, 1, gr) / (SUN_L * SUN_L);
    if (u.frame < 0.5) ll = 0.0;                                            // first pass wrote the seed, not a derivative
    float v = c.x + 0.10 * (-(1.0 - 2.0 * c.w) * c.y - ll + c.z - 0.06 * c.x - 1.19 - 1.1 * c.w);
    v += orbQuiet(src, n, SUN_E);
    dst.write(float4(clamp(v, -14.0, 14.0), 0.0, 0.0, c.w), g);
}
// Field lines from the positive pole of every pair, 32 each.
kernel void sun_trace(constant U& u [[buffer(0)]], device float4* pts [[buffer(1)]], uint id [[thread_position_in_grid]]) {
    const uint LEN = 4096u;
    float4 q[10];
    sunPoles(u.time, q);
    float4 s = q[(id % 5u) * 2u];
    float k = float(id / 5u), a = k * 2.39996, rr = 0.016 + 0.105 * sqrt((k + 0.5) / 32.0);
    float3 n = normalize(s.xyz), e1, e2;
    orbFrame(n, e1, e2);
    float3 x = normalize(n + (e1 * cos(a) + e2 * sin(a)) * rr), old = float3(0.0);
    bool live = s.w > 0.002;
    for (uint i = 0u; i < LEN; i++) {
        if (!live) { pts[id * LEN + i] = float4(x, -1.0); continue; }
        float3 f = sunB(x, q);
        float m = length(f);
        f /= max(m, 1e-6);
        pts[id * LEN + i] = float4(x, m);
        x += 0.0016 * (i == 0u ? f : 1.5 * f - 0.5 * old);                    // Adams-Bashforth: one evaluation per point
        old = f;
        float r = dot(x, x);
        live = r > 0.99 && r < 6.0;
    }
}
static void sunCam(constant U& u, thread float3& ro, thread float3& ta, thread float& roll) {
    float a = u.time * 0.09 + u.mouse.x * 2.0;
    float dist = 3.5 - 0.7 * smoothstep(0.0, 1.0, u.phase);
    ro = float3(sin(a) * dist, 0.5 * sin(u.time * 0.13) + u.mouse.y * 2.0, cos(a) * dist);
    ta = 0.38 * normalize(cross(ro, float3(0.0, 1.0, 0.0)));
    roll = 0.25 + 0.1 * sin(u.time * 0.1);
}
static float3 heat(float x) {
    return float3(1.0, 0.36, 0.06) * smoothstep(0.0, 0.45, x) * 0.9 + float3(1.0, 0.75, 0.28) * smoothstep(0.35, 0.85, x) * 1.4 + float3(0.9, 1.1, 1.5) * smoothstep(0.80, 1.25, x) * 2.4;
}
vertex PV vs_sun(uint id [[vertex_id]], constant U& u [[buffer(0)]], const device float4* pts [[buffer(3)]]) {
    uint line = id / 4096u;
    float s = float(id % 4096u) * 0.0016, k = float(line);
    float4 w = pts[id];
    float3 ro, ta, p = w.xyz;
    float roll;
    sunCam(u, ro, ta, roll);
    p.xz = rot2(-u.time * 0.05) * p.xz;                                       // the star turns
    float3 f = normalize(ta - ro), r = normalize(cross(float3(sin(roll), cos(roll), 0.0), f)), up = cross(f, r), d = p - ro;
    float z = dot(d, f), len = length(d), b = dot(ro, d) / len, disc = b * b - dot(ro, ro) + 1.0;
    bool hidden = w.w < 0.0 || z < 0.1 || (disc > 0.0 && -b - sqrt(disc) < len - 0.02);
    float h = length(p) - 1.0, px = u.res.y / 1080.0;
    float run = pow(0.5 + 0.5 * cos(TAU * (s * 1.6 - u.time * 0.55 + hash11(k * 0.37))), 10.0);    // siphon flow, foot to foot
    float strand = 0.35 + 0.9 * hash11(k * 1.71 + 3.0);
    float3 c = mix(float3(1.0, 0.36, 0.10), float3(1.0, 0.72, 0.38), smoothstep(0.0, 0.35, h));
    PV o;
    o.pos = hidden ? float4(0.0, 0.0, -1.0, 1.0) : float4(shake(float2(dot(d, r) * u.res.y / u.res.x, dot(d, up)) * 1.65 / z, u), 0.5, 1.0);
    o.size = 2.4 * px;
    o.col = hidden ? float3(0.0) : c * strand * (0.10 + (0.45 + 1.3 * u.snare) * run) * exp(-h * 1.1) * smoothstep(1.45, 0.9, h) * 0.42;
    return o;
}
fragment float4 fs_solar(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float> cells [[texture(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float3 ro, ta;
    float roll;
    sunCam(u, ro, ta, roll);
    float3 rd = camRay(uv, ro, ta, roll, 1.65);
    float b = dot(ro, rd), disc = b * b - dot(ro, ro) + 1.0;
    float3 near = ro - rd * b;
    float dc = length(near);
    float3 col = float3(0.0);
    float2x2 spin = rot2(u.time * 0.05);
    float3 g = rd * 120.0, id = floor(g);
    float hs = hash31(id);
    if (disc > 0.0) {
        float3 n = ro - rd * (b + sqrt(disc)), q = n;
        q.xz = spin * q.xz;
        float4 s = orbTap(cells, q);
        float mu = clamp(-dot(n, rd), 0.0, 1.0);
        float quake = ago(hist, acos(clamp(dot(n, normalize(ro)), -1.0, 1.0)) * 0.32).x;    // beats cross the disc
        float x = 0.44 + 0.062 * (s.x - 2.9) + 0.20 * quake + 0.10 * u.bass;
        col = heat(max(x, 0.05) * mix(1.0, 0.22, s.w)) * (0.12 + 0.44 * pow(mu, 0.6));
        col += float3(1.0, 0.25, 0.05) * pow(1.0 - mu, 4.0) * 1.3;
    } else {
        if (hs > 0.992) { float s = smoothstep(0.5, 0.0, length(fract(g) - 0.5)); col += s * s * float3(0.7, 0.8, 1.1); }
        // plasma is frozen to the field: walk the line back to the surface and ask what boils at its foot
        float h = dc - 1.0;
        float4 q[10];
        sunPoles(u.time, q);
        float3 x = near;
        x.xz = spin * x.xz;
        float3 B = sunB(x, q);
        float m0 = length(B), sg = dot(B, x) > 0.0 ? -1.0 : 1.0;
        for (int i = 0; i < 9; i++) {
            float r = length(x);
            if (r < 1.02) break;
            float3 k = sunB(x, q);
            x += sg * k / max(length(k), 1e-5) * max((r - 1.0) * 0.45, 0.015);
        }
        float foot = 0.0;
        float3 fn = normalize(x), e1, e2;
        orbFrame(fn, e1, e2);
        for (int i = 0; i < 4; i++) foot += 0.25 * orbTap(cells, normalize(fn + (i < 2 ? e1 : e2) * ((i & 1) == 0 ? 0.012 : -0.012))).x;
        float ray = clamp(0.55 + 0.055 * (foot - 2.9), 0.12, 1.2);
        float shut = smoothstep(0.10, 0.9, m0 * dc * dc);                      // closed, strong field holds dense plasma
        float cor = exp(-h * 3.4) * (0.10 + 0.95 * ray * ray + 1.1 * shut) + 0.075 * ray * ray / (1.0 + h * h * 4.0);
        col += mix(float3(1.0, 0.42, 0.12), float3(1.0, 0.66, 0.36), shut) * cor * 0.50;
        float4 ev = ago(hist, h * 0.75);
        ev = ev * ev * ev;                                                  // thin fronts
        col += (float3(1.0, 0.55, 0.22) * ev.x + float3(0.35, 0.55, 1.2) * ev.y * 0.7) * exp(-h * 1.5) * (0.05 + 0.9 * ray * ray);
        col += float3(1.0, 0.6, 0.3) * exp(-h * 26.0) * 1.1;
    }
    return float4(col, 1.0);
}
