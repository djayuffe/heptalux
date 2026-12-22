// 24. KNOTTED LIGHT - exact solutions of Maxwell's equations in which every field line is a
// closed, linked loop on nested torus knots (Bateman construction, after Kedia et al. 2013):
// F = E + iB = grad(alpha^p) x grad(beta^q). A compute pass integrates the lines themselves.
static float2 cm(float2 a, float2 b) { return float2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
static float2 cinv(float2 a) { return float2(a.x, -a.y) / max(dot(a, a), 1e-12); }

static void lightField(float3 x, float t, int p, int q, thread float3& E, thread float3& B) {
    float r2 = dot(x, x);
    float2 di = cinv(float2(r2 - t * t + 1.0, 2.0 * t));                      // 1 / (r^2 - (t - i)^2)
    float2 a = cm(float2(r2 - t * t - 1.0, 2.0 * x.z), di), b = cm(float2(2.0 * x.x, -2.0 * x.y), di);
    float2 ax = 2.0 * x.x * di, ay = 2.0 * x.y * di, az = cm(float2(2.0 * x.z, 2.0), di);
    float2 bx = 2.0 * di, by = cm(float2(0.0, -2.0), di), bz = float2(0.0);
    float2 gx = 2.0 * x.x * di, gy = 2.0 * x.y * di, gz = 2.0 * x.z * di;     // grad of the denominator, over it
    ax -= cm(a, gx); ay -= cm(a, gy); az -= cm(a, gz);
    bx -= cm(b, gx); by -= cm(b, gy); bz -= cm(b, gz);
    float2 k = float2(float(p * q), 0.0);
    for (int i = 1; i < p; i++) k = cm(k, a);
    for (int i = 1; i < q; i++) k = cm(k, b);
    float2 fx = cm(k, cm(ay, bz) - cm(az, by)), fy = cm(k, cm(az, bx) - cm(ax, bz)), fz = cm(k, cm(ax, by) - cm(ay, bx));
    E = float3(fx.x, fy.x, fz.x); B = float3(fx.y, fy.y, fz.y);
}
static int2 knotKind(float bar) {
    const int2 K[4] = { int2(1, 1), int2(2, 3), int2(1, 2), int2(3, 2) };
    return K[int(floor(bar * 0.5)) & 3];
}
static float knotTime(constant U& u) { return 0.85 * sin(u.time * 0.21); }     // Maxwell runs equally well backwards

// Electric lines keep Im(alpha^p beta^q), magnetic lines keep Re(alpha^p beta^q). Where that is
// extreme the surface shrinks to a single closed line: the knot itself. Around it lie nested tubes.
// Per field and per sign of the extreme: 4 core lines, 12 on a slim tube, 24 on a wide one.
static float3 knotSeed(uint id, int2 pq, float t) {
    bool mag = (id & 1u) == 1u;
    float sgn = ((id >> 1u) & 1u) == 0u ? 0.0 : PI;
    int m = int(id >> 2u);
    float p = float(pq.x), q = float(pq.y), rad = m < 4 ? 0.02 : (m < 16 ? 0.20 : 0.46);
    float ph = TAU * (m < 4 ? float(m) / 4.0 : (m < 16 ? float(m - 4) / 12.0 : float(m - 16) / 24.0));
    float a2 = clamp(p / (p + q) + 0.42 * rad * sin(ph), 0.02, 0.98), sum = (mag ? 0.0 : 0.5 * PI) + sgn + 1.9 * rad * cos(ph);
    float aa = 0.7 + 2.4 * float(m), ab = (sum - p * aa) / q;                 // p aa + q ab = sum
    float2 al = sqrt(a2) * float2(cos(aa), sin(aa)), be = sqrt(1.0 - a2) * float2(cos(ab), sin(ab));
    // back from (alpha, beta) on the 3-sphere to the point in space that carries it at time t
    float A = (1.0 + al.x - 2.0 * t * al.y) / max(1.0 - al.x, 1e-3);
    float2 w = 0.5 * cm(be, float2(A + 1.0, 2.0 * t));
    return float3(w.x, -w.y, 0.5 * (al.y * (A + 1.0) + 2.0 * t * al.x));
}
kernel void light_trace(constant U& u [[buffer(0)]], device float4* pts [[buffer(1)]], uint id [[thread_position_in_grid]]) {
    const uint LEN = 4096u;
    float T = knotTime(u);
    int2 pq = knotKind(u.bar);
    float3 x = knotSeed(id, pq, T);
    bool mag = (id & 1u) == 1u;
    for (uint i = 0u; i < LEN; i++) {
        float3 E, B;
        lightField(x, T, pq.x, pq.y, E, B);
        float3 f = mag ? B : E;
        float en = dot(f, f);
        pts[id * LEN + i] = float4(x - float3(0.0, 0.0, T), en / (en + 0.6));
        float3 c = x - float3(0.0, 0.0, T);
        float h = 0.0046 * (0.7 + 0.6 * dot(c, c));                            // finer where the field is tight
        lightField(x + 0.5 * h * f / max(sqrt(en), 1e-9), T, pq.x, pq.y, E, B);   // midpoint rule
        f = mag ? B : E;
        x += h * f / max(length(f), 1e-9);
    }
}
vertex PV vs_knot(uint id [[vertex_id]], constant U& u [[buffer(0)]], const device float4* pts [[buffer(3)]]) {
    uint line = id / 4096u;
    float s = float(id % 4096u) / 4096.0, k = float(line >> 2u);
    float4 p = pts[id];
    bool mag = (line & 1u) == 1u;
    float b = gmod(u.beat, 8.0), fade = smoothstep(0.0, 0.5, b) * smoothstep(8.0, 7.75, b);     // the knot type changes every two bars
    float run = pow(0.5 + 0.5 * cos(TAU * (s * 5.0 - u.beat * 0.5 + hash11(k * 0.37))), 18.0);
    bool other = ((line >> 1u) & 1u) == 1u;
    float3 c = mag ? (other ? float3(0.10, 1.10, 0.75) : float3(0.12, 0.42, 1.45)) : (other ? float3(1.35, 0.12, 0.62) : float3(1.40, 0.62, 0.10));
    float level = k < 4.0 ? 1.5 : (k < 16.0 ? 0.42 : 0.16);                   // bright knot, veiled tubes
    Spark o;
    o.pos = p.xyz * 0.98;
    o.col = (c * (0.40 + 0.5 * (mag ? u.bass : u.lead)) + (c + 0.35) * run * (0.6 + 2.2 * (mag ? u.kick : u.arp))) * level
          * smoothstep(3.6, 1.8, length(p.xyz)) * fade * smoothstep(0.0, 0.02, s) * smoothstep(1.0, 0.98, s) * 2.2;
    return loomProject(o, u);
}
