// 6. CURVED CITY - flight over a {7,3} hyperbolic tiling. The picture plane
// itself is bent by z -> tanh(kz)/k, sliding between Poincare disc and band model.
static float2 cmul(float2 a, float2 b) { return float2(a.x * b.x - a.y * b.y, a.x * b.y + a.y * b.x); }
static float2 cdiv(float2 a, float2 b) { return float2(a.x * b.x + a.y * b.y, a.y * b.x - a.x * b.y) / max(dot(b, b), 1e-9); }
static float2 ctanh(float2 z) {
    float x = clamp(2.0 * z.x, -16.0, 16.0), y = 2.0 * z.y;
    return float2(sinh(x), sin(y)) / max(cosh(x) + cos(y), 1e-4);
}
struct Tile { float edge; float spoke; float cen; float n; float side; float rim; };

static Tile cityFold(float2 z) {
    const float P = 7.0, Q = 3.0;
    float sp = sin(PI / P), cq = cos(PI / Q);
    float cx = cq / sqrt(cq * cq - sp * sp), rr = sqrt(cx * cx - 1.0);
    Tile o;
    o.side = 0.0; o.n = 0.0;
    float m = dot(z, z);
    if (m > 1.0) { z /= m; o.side = 1.0; }
    o.rim = 1.0 - min(m, 1.0 / max(m, 1e-6));
    for (int i = 0; i < 28; i++) {
        float an = atan2(z.y, z.x);
        float k = round(an * P / TAU);
        z = rot2(-k * TAU / P) * z;
        float2 d = z - float2(cx, 0.0);
        float d2 = dot(d, d);
        if (d2 >= rr * rr) break;
        z = float2(cx, 0.0) + d * rr * rr / d2;
        o.n += 1.0;
    }
    float conf = 2.0 / max(1.0 - dot(z, z), 1e-4);                      // hyperbolic metric
    o.edge = (length(z - float2(cx, 0.0)) - rr) * conf;
    float wedge = PI / P - abs(atan2(z.y, z.x));
    o.spoke = length(z) * sin(max(wedge, 0.0)) * conf;
    o.cen = 2.0 * atanh(min(length(z), 0.9999));
    return o;
}
static float2 cityMap(float2 p, constant U& u) {
    float k = 0.785 * (0.5 - 0.5 * cos(u.time * 0.23));                 // 0 = disc, pi/4 = band
    float2 z = p * 0.93;
    z = rot2(u.time * 0.07) * z;
    if (k > 0.01) z = ctanh(z * k) / tan(k) ;
    float2 a = (0.62 + 0.18 * sin(u.time * 0.31)) * float2(cos(u.time * 0.27), sin(u.time * 0.21)) + u.mouse * 0.15;
    z = cdiv(z + a, float2(1.0, 0.0) + cmul(float2(a.x, -a.y), z));      // Moebius glide
    return rot2(-u.time * 0.11) * z;
}
static float cityHeight(Tile t, constant U& u) {
    float tower = smoothstep(0.03, 0.13, t.edge) * 0.6;
    float beat = 0.5 + 0.5 * sin(t.n * 1.7 - u.beat * PI * 0.5);
    tower += smoothstep(0.42 + 0.12 * beat, 0.30 + 0.12 * beat, t.cen) * 0.7;
    tower += smoothstep(0.17, 0.12, t.cen) * 0.5;
    return tower;
}
fragment float4 fs_city(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 p = centred(in.uv, u.res);
    float3 col = float3(0.0);
    // 2x2 rotated-grid AA: the tiling has detail at every scale. The four samples also are the finite
    // difference for the slopes, so each fold of the plane is used twice.
    Tile ts[4];
    float hs[4];
    for (int s = 0; s < 4; s++) {
        float2 o = rot2(0.46) * float2(float(s & 1) - 0.5, float(s >> 1) - 0.5) * 1.3 / u.res.y;
        ts[s] = cityFold(cityMap(p + o, u));
        hs[s] = cityHeight(ts[s], u);
    }
    float2 gr = rot2(0.46) * float2(hs[1] + hs[3] - hs[0] - hs[2], hs[2] + hs[3] - hs[0] - hs[1]) * (0.5 * 2.5 / 1.3);
    float3 n = normalize(float3(-gr, 0.22));
    for (int s = 0; s < 4; s++) {
        Tile t = ts[s];
        float3 l = normalize(float3(cos(u.time * 0.6), sin(u.time * 0.6), 0.7));
        float dif = max(dot(n, l), 0.0);
        float spc = pow(max(dot(n, normalize(l + float3(0, 0, 1))), 0.0), 40.0);
        float hue = t.n * 0.085 + 0.45 * t.side + u.time * 0.025;
        float3 a = mix(neon(hue), neon(hue + 0.08) * neon(hue + 0.08), 0.6);
        float par = gmod(t.n, 2.0);
        float3 body = mix(float3(0.025, 0.02, 0.05), a * a * a * 0.62, 0.06 + 0.94 * par);
        float3 c = body * (0.04 + 0.80 * dif * dif) + spc * mix(float3(1.0), a, 0.4) * 1.1;
        float4 ev = ago(hist, t.n * 0.075 + t.edge * 0.03);     // beats cross the city tile by tile
        float wave = min(ev.x + 0.8 * ev.y, 1.2);
        c += neon(hue + 0.3) * 0.0022 / (t.edge * t.edge + 0.0012) * (0.10 + 0.80 * wave);
        c += neon(hue + 0.55) * exp(-t.cen * t.cen * 110.0) * (0.4 + 2.0 * ago(hist, t.n * 0.075).z + 1.2 * u.arp * par);
        c += a * smoothstep(0.022, 0.0, t.spoke) * smoothstep(0.05, 0.15, t.edge) * 0.22;
        c *= mix(1.0, smoothstep(0.0, 0.05, t.rim), 0.75);
        c += float3(0.7, 0.8, 1.3) * exp(-t.rim * 90.0) * 0.35;
        col += c * 0.25;
    }
    return float4(col, 1.0);
}
