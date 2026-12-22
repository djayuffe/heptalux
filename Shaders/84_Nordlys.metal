// 11. NORDLYS - northern lights over a fjord. The land was carved by its own rivers (stream-power
// erosion with real drainage areas, run once at start-up). The curtains are thin sheets of charge in a
// 2D plasma: they drift along E x B, shear, and roll up into the folds seen in the sky.
constant float2 LAND_O = float2(-30.0, 2.0);                                 // world x, z of the map's corner
constant float LAND_DX = 0.0625;
static float landShore(float2 p) { return p.y - 3.6 - 1.1 * vnoise2(float2(p.x * 0.45 + 3.0, 1.0)) - 0.5 * vnoise2(float2(p.x * 1.7, 4.0)); }
// state: height, drainage area in cells, direction of steepest descent (0..7, 8 = pit)
static int2 landStep(int i) {
    const int2 D[8] = { int2(1, 0), int2(1, 1), int2(0, 1), int2(-1, 1), int2(-1, 0), int2(-1, -1), int2(0, -1), int2(1, -1) };
    return D[i & 7];
}
kernel void land_erode(constant U& u [[buffer(0)]], texture2d<float, access::read> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                       uint2 g [[thread_position_in_grid]]) {
    int2 sz = int2(int(dst.get_width()), int(dst.get_height())), c = int2(g);
    float2 p = LAND_O + (float2(g) + 0.5) * LAND_DX;
    float shore = landShore(p);
    float rough = fbm3(float3(p * 0.9, 2.0));
    if (shore < 0.0) { dst.write(float4(max(shore * 0.30, -0.40), 1.0, 8.0, 0.0), g); return; }   // the sea is the base level
    if (u.frame < 0.5) { dst.write(float4(0.02 * shore + 0.35 * rough, 1.0, 8.0, 0.0), g); return; }
    float4 s = src.read(g);
    float area = 1.0, best = 0.0, low = s.x, dist = 1.0, sum = 0.0;
    int dir = 8;
    for (int i = 0; i < 8; i++) {
        int2 q = c + landStep(i);
        if (q.x < 0 || q.y < 0 || q.x >= sz.x || q.y >= sz.y) continue;
        float4 n = src.read(uint2(q));
        float l = (i & 1) == 0 ? 1.0 : 1.41421356, drop = (s.x - n.x) / l;
        if (drop > best) { best = drop; dir = i; low = n.x; dist = l; }
        if (int(n.z + 0.5) == ((i + 4) & 7)) area += n.y;                     // this neighbour drains into us
        if ((i & 1) == 0) sum += n.x - s.x;
    }
    float gap = 1.0 - 0.80 * exp(-(p.x - 1.5 - 0.15 * (p.y - 4.0)) * (p.x - 1.5 - 0.15 * (p.y - 4.0)) * 0.10);
    float lift = 0.0190 * gap * (0.35 + 1.3 * vnoise2(p * 0.16 + 9.0)) * smoothstep(-1.5, 5.0, shore) * (0.75 + 0.5 * rough);
    float h = s.x + lift + 0.16 * sum * 0.25;                                // uplift and hillslope creep
    if (dir < 8) {
        float k = 0.030 * sqrt(area) / dist;                                  // K A^1/2 S, implicit in time
        h = (h + k * low) / (1.0 + k);
        h = min(h, low + (0.70 + 1.3 * vnoise2(p * 2.6)) * dist * LAND_DX);                              // rock stands no steeper than this
    } else h += 0.004;                                                        // pits fill up
    dst.write(float4(h, area, float(dir), 0.0), g);
}
// height, normal.x, normal.z, river
kernel void land_show(texture2d<float, access::read> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) {
    uint2 m = uint2(int2(int(dst.get_width()) - 1, int(dst.get_height()) - 1));
    uint2 a = uint2(g.x > 0u ? g.x - 1u : 0u, g.y), b = uint2(g.x < m.x ? g.x + 1u : m.x, g.y);
    uint2 c = uint2(g.x, g.y > 0u ? g.y - 1u : 0u), d = uint2(g.x, g.y < m.y ? g.y + 1u : m.y);
    float4 s = src.read(g);
    float3 n = normalize(float3(src.read(a).x - src.read(b).x, 2.0 * LAND_DX, src.read(c).x - src.read(d).x));
    dst.write(float4(s.x, n.x, n.z, smoothstep(5.0, 9.0, log(s.y))), g);
}
static float4 landTap(texture2d<float> land, float2 p) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    return land.sample(smp, (p - LAND_O) / (LAND_DX * float2(float(land.get_width()), float(land.get_height()))));
}

// The plasma seen from above. uv.x runs along the arcs, uv.y across them; the sky spans 24 x 13.5 units.
constant float2 SKY_O = float2(-12.0, 0.2);
constant float2 SKY_S = float2(24.0, 13.5);
static float skyArc(int i, float x, float t) {
    float f = float(i);
    return 0.17 + 0.20 * f + 0.045 * sin(x * (5.0 + f) + t * 0.11 + f * 2.0) + 0.02 * sin(x * 13.0 - t * 0.17 + f);
}
kernel void sky_drift(constant U& u [[buffer(0)]], texture2d<float> vel [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) {
    float2 sz = float2(float(dst.get_width()), float(dst.get_height())), uv = (float2(g) + 0.5) / sz;
    float asp = sz.x / sz.y, side = 1.0;
    // each arc is a sheet of charge: the drift reverses across it
    float2 t = float2(0.0);
    for (int i = 0; i < 4; i++) {
        float d = (uv.y - skyArc(i, uv.x, u.time)) / 0.016;
        t.x += side * (d / sqrt(1.0 + d * d)) * exp(-d * d * 0.012);
        side = -side;
    }
    float amp = 0.085 + 0.10 * u.lead + 0.08 * u.kick;
    if (u.frame < 0.5) { dst.write(float4(t * amp, 0.0, 1.0), g); return; }
    float2 v = inkTap(vel, uv).xy;
    v = inkTap(vel, uv - v * INK_DT * float2(1.0 / asp, 1.0)).xy;
    v += (t * amp - v) * INK_DT * 0.9;
    float3 q = float3(uv * float2(16.0, 9.0) * 1.6, u.time * 0.6);
    v += (float2(vnoise(q), vnoise(q + 31.0)) - 0.5) * INK_DT * 0.12;         // ripples that the shear amplifies
    float2 e = smoothstep(float2(0.0), float2(0.04), uv) * smoothstep(float2(0.0), float2(0.04), 1.0 - uv);
    dst.write(float4(v * e.y * e.x, 0.0, 1.0), g);
}
kernel void sky_rain(constant U& u [[buffer(0)]], texture2d<float> dye [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                     texture2d<float> vel [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    float2 sz = float2(float(dst.get_width()), float(dst.get_height())), uv = (float2(g) + 0.5) / sz;
    float s = 0.0;                                                          // electrons raining in along the sheets
    for (int i = 0; i < 4; i++) {
        float d = (uv.y - skyArc(i, uv.x, u.time)) / 0.0060;
        float lit = smoothstep(0.12, 0.60, vnoise2(float2(uv.x * 3.0 - u.time * 0.10, float(i) * 7.0 + u.time * 0.06)));
        float rays = vnoise2(float2(uv.x * 210.0 + u.time * 1.3, float(i) * 5.0 + u.time * 0.9));
        s += exp(-d * d) * lit * (0.25 + 1.5 * rays * rays);
    }
    if (u.frame < 0.5) { dst.write(float4(s, 0.0, 0.0, 1.0), g); return; }
    float2 k = INK_DT * float2(sz.y / sz.x, 1.0), v = inkTap(vel, uv).xy;
    v = inkTap(vel, uv - 0.5 * v * k).xy;
    float c = inkSharp(dye, uv - v * k).x * (1.0 - 0.85 * INK_DT) + s * INK_DT * (4.0 + 5.0 * u.lead + 7.0 * u.kick);
    dst.write(float4(clamp(c, 0.0, 6.0), 0.0, 0.0, 1.0), g);
}
static float chapman(float z) { return exp(1.0 - z - exp(-z)); }              // energy deposited by particles entering a thickening gas
static float3 auroraSky(float3 rd, constant U& u, float jit, texture2d<float> rain) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float3 c = mix(float3(0.010, 0.020, 0.045), float3(0.002, 0.004, 0.016), smoothstep(0.0, 0.6, rd.y));
    float3 g = rd * 150.0, id = floor(g);
    float h = hash31(id);
    if (h > 0.992) {
        float s = smoothstep(0.5, 0.0, length(fract(g) - 0.5));
        c += s * s * (0.6 + 0.4 * sin(u.time * 3.0 + h * 900.0)) * mix(float3(0.7, 0.85, 1.2), float3(1.2, 0.95, 0.7), hash31(id + 3.0));
    }
    if (rd.y > 0.02) {
        float3 a = float3(0.0);
        const int N = 32;
        for (int i = 0; i < N; i++) {
            float f = (float(i) + jit) / float(N);
            float2 q = (rd.xz * (2.2 + f * 3.4) / (rd.y + 0.10) - SKY_O) / SKY_S;
            float2 e = smoothstep(float2(0.0), float2(0.06), q) * smoothstep(float2(0.0), float2(0.06), 1.0 - q);
            // N2 fringe at the bottom, atomic oxygen green, and red where the gas is thin enough not to quench it
            float3 k = float3(0.95, 0.22, 0.75) * 0.15 * chapman((f - 0.03) / 0.022) + float3(0.10, 1.00, 0.42) * chapman((f - 0.12) / 0.075)
                     + float3(0.34, 0.20, 1.00) * 0.30 * chapman((f - 0.34) / 0.12) + float3(1.0, 0.10, 0.26) * 0.22 * chapman((f - 0.58) / 0.15);
            a += k * rain.sample(smp, q).x * e.x * e.y;
        }
        c += a * (5.0 / float(N)) * smoothstep(0.02, 0.20, rd.y) * (0.75 + 0.7 * u.lead + 0.3 * u.kick);
    }
    return c;
}
static void fjordCam(constant U& u, thread float3& ro, thread float3& ta) {
    ro = float3(1.2 * sin(u.time * 0.06), 0.42, -3.0 + 0.10 * u.st);
    ta = ro + float3(0.25 * sin(u.time * 0.07) + u.mouse.x, 0.30 + 0.3 * u.mouse.y, 1.0);
}
// 9 000 flakes in a box that travels with the camera; wind gusts, tumbling, lens blur.
vertex PV vs_snow(uint id [[vertex_id]], constant U& u [[buffer(0)]]) {
    float f = float(id);
    float3 ro, ta;
    fjordCam(u, ro, ta);
    const float3 box = float3(9.0, 5.0, 8.0);
    float h1 = hash11(f * 0.173 + 1.0), h2 = hash11(f * 0.319 + 5.0), h3 = hash11(f * 0.237 + 9.0);
    float fall = 0.45 + 0.35 * h1;
    float3 p = float3(h1, h2, h3) * box * 7.0 + float3(u.time * 0.35 + 0.8 * sin(u.time * 0.23), -u.time * fall, -0.1 * u.time);
    p += 0.10 * float3(sin(u.time * (1.0 + h2) + f), 0.0, cos(u.time * (1.2 + h3) + f * 1.7));
    float3 q = (p - ro) / box;
    p = ro + (q - floor(q) - float3(0.5, 0.5, 0.0)) * box;
    float3 fw = normalize(ta - ro), rt = normalize(cross(float3(0, 1, 0), fw)), up = cross(fw, rt), d = p - ro;
    float z = dot(d, fw);
    PV o;
    if (z < 0.15 || p.y < 0.0) { o.pos = float4(0.0, 0.0, -2.0, 1.0); o.size = 1.0; o.col = float3(0.0); return o; }
    float px = u.res.y / 1080.0, foc = 3.5;
    float size = clamp((9.0 / z * (0.6 + 0.8 * h2) + 13.0 * abs(z - foc) / (z * foc)) * px, 1.3, 46.0);
    float real = 9.0 / z * px;
    o.pos = float4(shake(float2(dot(d, rt) * u.res.y / u.res.x, dot(d, up)) * 1.05 / z, u), 0.5, 1.0);
    o.size = size;
    o.col = (float3(0.26, 0.34, 0.44) + float3(0.05, 0.38, 0.20) * u.lead) * min(real * real / (size * size), 1.0) * smoothstep(0.15, 0.6, z) * smoothstep(8.0, 5.0, z) * 0.9;
    return o;
}
fragment float4 fs_nordlys(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]],
                           texture2d<float> rain [[texture(0)]], texture2d<float> land [[texture(1)]]) {
    float2 uv = centred(in.uv, u.res);
    float3 ro, ta;
    fjordCam(u, ro, ta);
    float3 rd = camRay(uv, ro, ta, 0.0, 1.05);
    float jit = hash21(in.uv * u.res + fract(u.time) * 17.0);
    float3 org = ro, d = rd;
    float mirror = 1.0;
    float3 lake = float3(0.0);
    float depth = 0.0;
    // water first: everything it shows is the same scene along the reflected ray
    if (rd.y < 0.0) {
        float tw = -ro.y / rd.y;
        float3 p = ro + rd * tw;
        if (p.z < 60.0) {
            float hw = landTap(land, p.xz).x;
            if (hw < 0.0) {
                float amp = 0.030 / (1.0 + tw * 0.25);
                float r1 = vnoise2(float2(p.x * 5.0 + u.time * 0.4, p.z * 9.0 - u.time * 0.5)) - 0.5, r2 = vnoise2(float2(p.x * 6.0 + 7.0 - u.time * 0.3, p.z * 4.0 + u.time * 0.4)) - 0.5;
                float2 q = p.xz - float2(ro.x, ro.z + 3.0);
                float dr = length(q);
                float drop = (ago(hist, dr * 0.30).x - ago(hist, dr * 0.30 + 0.05).x) * 0.10 / (1.0 + dr);   // each low beat is a drop
                float3 n = normalize(float3(r1 * amp * 2.0 + q.x / max(dr, 0.1) * drop, 1.0, r2 * amp * 2.0 + q.y / max(dr, 0.1) * drop));
                d = reflect(rd, n); d.y = abs(d.y) + 0.002; d = normalize(d);
                org = p + float3(0.0, 0.01, 0.0);
                mirror = 0.30 + 0.65 * pow(1.0 - max(-rd.y, 0.0), 3.0);
                lake = float3(0.002, 0.007, 0.012);
                depth = tw;
            }
        }
    }
    // land only exists between the shore and the fog, below 4.2: skip straight to that box
    bool hit = false;
    float t = d.z > 0.0 ? max((3.0 - org.z) / d.z, 0.05) : 100.0;
    float far = d.y > 0.0 ? min((7.5 - org.y) / d.y, 45.0) : 45.0;
    float step0 = 0.0;
    for (int i = 0; i < 72 && t < far; i++) {
        float3 p = org + d * t;
        float h = p.y - landTap(land, p.xz).x;
        if (h < 0.004 * t) { hit = true; break; }
        step0 = h * 0.60 + 0.004 * t;
        t += step0;
    }
    if (hit) {                                                              // settle on the surface
        float a = max(t - step0, 0.0), b = t;
        for (int i = 0; i < 5; i++) {
            float m = 0.5 * (a + b);
            float3 p = org + d * m;
            if (p.y < landTap(land, p.xz).x) b = m; else a = m;
        }
        t = b;
    }
    float3 col;
    if (hit) {
        float3 p = org + d * t;
        float4 l = landTap(land, p.xz);
        float3 n = float3(l.y, sqrt(max(1.0 - l.y * l.y - l.z * l.z, 0.01)), l.z);
        float near1 = smoothstep(16.0, 4.0, t);                               // the map ends at 6 cm: rock texture below that
        if (near1 > 0.0) {
            float3 q = p * 6.0;
            float n0 = fbm3(q);
            n = normalize(n - near1 * 0.9 * float3(fbm3(q + float3(0.12, 0.0, 0.0)) - n0, 0.0, fbm3(q + float3(0.0, 0.0, 0.12)) - n0) / 0.12 * 0.35);
        }
        float snow = smoothstep(0.46, 0.74, n.y + 0.10 * vnoise(p * 3.0));
        float3 base = mix(float3(0.020, 0.024, 0.032), float3(0.62, 0.72, 0.85), snow);
        base = mix(base, float3(0.20, 0.42, 0.62), l.w * 0.6);                  // frozen rivers
        float3 green = float3(0.10, 0.75, 0.42) * (0.20 + 0.40 * u.lead + 0.15 * u.kick);
        float moon = max(dot(n, normalize(float3(-0.6, 0.45, -0.35))), 0.0);
        col = base * (float3(0.22, 0.30, 0.48) * moon * 0.75 + green * max(n.y, 0.0) * 0.40 + 0.012);
        col = mix(float3(0.010, 0.026, 0.045), col, exp(-(t + depth) * 0.045));
    } else col = auroraSky(d, u, jit, rain);
    col = col * mirror + lake;
    return float4(col * 1.15, 1.0);
}
