// 31. MELTING POINT - a corner of a crystal, 96 cubes along each edge. Heat lifts cubes off and sets them
// down again at random, and still the boundary between frozen and molten settles on one perfect curve: the
// arctic circle theorem. The state is a table of column heights that never increase along x or y; each
// step redraws half of them, uniformly between what their neighbours allow.
constant int MN = 96;
static float meltAt(device const float2* c, int x, int y) {                  // the walls: full behind, empty in front
    if (x < 0 || y < 0) return float(MN);
    if (x >= MN || y >= MN) return 0.0;
    return c[y * MN + x].x;
}
// frame: half sweep number, trans: bias (+ builds, - melts)
kernel void melt_sweep(constant U& u [[buffer(0)]], device float2* c [[buffer(1)]], uint2 g [[thread_position_in_grid]]) {
    int x = int(g.x), y = int(g.y);
    if (u.frame < -0.5) { c[y * MN + x] = float2(float(MN), 0.0); return; }     // the unbroken crystal
    if (((x + y) & 1) != int(gmod(u.frame, 2.0))) return;
    float hi = min(meltAt(c, x - 1, y), meltAt(c, x, y - 1)), lo = max(meltAt(c, x + 1, y), meltAt(c, x, y + 1));
    float m = hi - lo, k = u.trans / float(MN), r = hash31(float3(float(x) + 0.5, float(y) + 0.5, gmod(u.frame, 8192.0) + 17.0 * fract(u.time)));
    float v = abs(k) < 1e-4 ? r * (m + 1.0) : log(1.0 + r * (exp(k * (m + 1.0)) - 1.0)) / k;
    float2 s = c[y * MN + x];
    float h = lo + clamp(floor(v), 0.0, m);
    s.y = mix(s.y, min(abs(h - s.x), 1.0), 0.012);                           // how restless this column is
    s.x = h;
    c[y * MN + x] = s;
}
static bool meltSolid(device const float2* c, float3 p) {
    if (min(p.x, min(p.y, p.z)) < 0.0) return true;
    return p.x < float(MN) && p.y < float(MN) && p.z < c[int(p.y) * MN + int(p.x)].x;
}
fragment float4 fs_melt(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], device const float2* c [[buffer(4)]]) {
    const float N = float(MN);
    float a = 0.785398 + 0.26 * sin(u.time * 0.17) + clamp(u.mouse.x, -1.0, 1.0) * 0.3, el = 0.615 + 0.12 * sin(u.time * 0.23) + clamp(u.mouse.y, -1.0, 1.0) * 0.2;
    float zoom = 3.55 - 0.65 * cos(u.time * 0.14);
    float3 d = float3(cos(a) * cos(el), sin(a) * cos(el), sin(el)), ro = float3(N * 0.5) + d * N * 3.1;
    float3 f = -d, r = normalize(cross(f, float3(0.0, 0.0, 1.0))), up = cross(r, f);
    float2 uv = centred(in.uv, u.res);
    float3 rd = min(normalize(uv.x * r + uv.y * up + zoom * f), float3(-0.02));
    float3 col = float3(0.010, 0.014, 0.034) * (1.2 - 0.5 * length(uv)) + float3(0.03, 0.012, 0.05) * u.kick * exp(-dot(uv, uv));
    // Every ray falls towards the corner and the solid is closed downwards, so once inside it stays inside:
    // the surface is found by bisection, 16 looks instead of 200 steps.
    float3 far3 = -ro / rd, near3 = (float3(N) - ro) / rd;
    float t1 = min(far3.x, min(far3.y, far3.z)), t0 = max(near3.x, max(near3.y, near3.z));
    if (t0 >= t1) return float4(col, 1.0);
    t1 += 1e-3;
    for (int i = 0; i < 17; i++) {
        float m = 0.5 * (t0 + t1);
        if (meltSolid(c, ro + rd * m)) t1 = m; else t0 = m;
    }
    float3 fa = floor(ro + rd * t0), dn = fa - floor(ro + rd * t1);
    float3 n = dn.x > 0.5 ? float3(1.0, 0.0, 0.0) : dn.y > 0.5 ? float3(0.0, 1.0, 0.0) : float3(0.0, 0.0, 1.0);
    float t = n.x > 0.5 ? (fa.x - ro.x) / rd.x : n.y > 0.5 ? (fa.y - ro.y) / rd.y : (fa.z - ro.z) / rd.z;
    float3 p = ro + rd * t, q = fract(p);
    float2 w = n.x > 0.5 ? q.yz : n.y > 0.5 ? q.xz : q.xy;                    // place on the face
    float3 e1 = n.x > 0.5 ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0), e2 = n.z > 0.5 ? float3(0.0, 1.0, 0.0) : float3(0.0, 0.0, 1.0);
    float ao = 1.0;                                                         // cubes standing against this face darken their side of it
    float3 o = p + n * 0.5;
    ao -= 0.42 * (1.0 - w.x) * (meltSolid(c, o - e1) ? 1.0 : 0.0) + 0.42 * w.x * (meltSolid(c, o + e1) ? 1.0 : 0.0);
    ao -= 0.42 * (1.0 - w.y) * (meltSolid(c, o - e2) ? 1.0 : 0.0) + 0.42 * w.y * (meltSolid(c, o + e2) ? 1.0 : 0.0);
    float3 in0 = clamp(p - n * 0.5, float3(0.0), float3(N - 1.0));
    int cx = int(in0.x), cy = int(in0.y);
    float heat = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) heat += c[clamp(cy + y, 0, MN - 1) * MN + clamp(cx + x, 0, MN - 1)].y / 9.0;
    bool edgeWall = min(p.x - n.x, min(p.y - n.y, p.z - n.z)) < 0.0;            // bare wall of the box
    // restlessness belongs to the top of a column: a wall far below it is frozen
    heat = smoothstep(0.03, 0.50, heat) * exp(-max(c[cy * MN + cx].x - p.z - 2.0, 0.0) * 0.16) * (edgeWall ? 0.4 : 1.0);
    float3 ice = n.z > 0.5 ? float3(0.38, 0.66, 0.95) : n.x > 0.5 ? float3(0.07, 0.17, 0.46) : float3(0.14, 0.34, 0.72);
    float3 lava = n.z > 0.5 ? float3(1.55, 0.72, 0.20) : n.x > 0.5 ? float3(0.62, 0.07, 0.22) : float3(1.10, 0.24, 0.14);
    float wave = ago(hist, length(p - N * 0.5) / N * 0.9).x;
    float3 b = mix(ice * 0.30, lava * (0.26 + 0.55 * wave), heat);
    float foot = t / (zoom * u.res.y), m = min(min(w.x, 1.0 - w.x), min(w.y, 1.0 - w.y));
    float edge = smoothstep(0.07 + foot * 1.5, 0.05, m) * clamp(0.12 / (foot + 0.02), 0.0, 1.0);
    b = b * ao + edge * mix(float3(0.20, 0.50, 0.85), float3(1.6, 0.85, 0.35), heat) * (0.13 + 0.45 * wave * heat);
    float3 h = normalize(normalize(float3(0.35, 0.75, 0.85)) - rd);
    b += pow(max(dot(n, h), 0.0), 60.0) * float3(0.8, 0.9, 1.0) * (1.0 - heat) * ao * 1.2;    // ice glints
    b += (1.0 - heat) * float3(0.2, 0.5, 0.9) * 0.35 * ago(hist, length(p.xy - N) / N * 0.7).y * ao;
    return float4(b, 1.0);
}
