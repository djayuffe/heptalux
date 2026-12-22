// 20. INFINITE CLOCK - a Droste movement. The picture contains itself along a logarithmic
// spiral, so zooming in for ever only ever finds the same clock, ticking on the beat.
constant float DROSTE = 5.2;                                                 // size ratio between generations
static float gearSd(float2 p, float r, float teeth, float ang, float hole) {
    float l = length(p), a = atan2(p.y, p.x) + ang;
    float s = abs(fract(a * teeth / TAU) - 0.5) * 2.0;                       // 0 at the gap, 1 at the tooth
    float d = l - r - 0.060 * r * smoothstep(0.30, 0.62, s) + 0.030 * r;
    float sp = abs(fract(a * 5.0 / TAU) - 0.5) * TAU / 5.0 * l;              // five spokes
    float win = max(max(l - r * 0.78, r * 0.36 - l), r * 0.09 - sp);
    d = max(d, -win);
    return max(d, hole - l);
}
static float bevel(float d, float w) { return smoothstep(0.0, -w, d); }

static float2 clockLayer(float2 p, constant U& u) {                           // height, material
    float tick = floor(u.beat * 2.0) + smoothstep(0.0, 0.30, fract(u.beat * 2.0)) + 0.06 * sin(fract(u.beat * 2.0) * 30.0) * exp(-fract(u.beat * 2.0) * 9.0);
    float a = tick * TAU / 48.0;
    float2 h = float2(0.0, 0.0);
    // frame ring carrying the next generation's outside
    float l = length(p);
    float ring = max(l - 5.05, 4.35 - l);
    float v = bevel(ring, 0.10);
    if (v > 0.0) {
        float th = atan2(p.y, p.x) / TAU * 60.0;
        float mark = step(abs(fract(th + 0.5) - 0.5), 0.10) * step(abs(l - 4.72), 0.20);
        h = float2(0.95 * v + 0.10 * mark, mark > 0.5 ? 3.0 : 1.0);
    }
    for (int i = 0; i < 5; i++) {
        float f = float(i), an = f * TAU / 5.0 + 0.3;
        float2 c = float2(cos(an), sin(an)) * 2.95;
        float rr = i % 2 == 0 ? 1.12 : 0.86, tt = i % 2 == 0 ? 24.0 : 18.0;
        float d = gearSd(p - c, rr, tt, a * 24.0 / tt * (i % 2 == 0 ? 1.0 : -1.0) * 2.0 + f, rr * 0.10);
        float z = (i % 2 == 0 ? 0.62 : 0.42) * bevel(d, 0.045);
        if (z > h.x) h = float2(z, i % 2 == 0 ? 1.0 : 2.0);
        float hub = bevel(length(p - c) - rr * 0.17, 0.05) * 0.85;
        if (hub > h.x) h = float2(hub, 3.0);
    }
    float inner = gearSd(p, 1.72, 48.0, -a, 1.02);
    float z = 0.30 * bevel(inner, 0.04);
    if (z > h.x) h = float2(z, 2.0);
    return h;
}
static float2 clockMap(float2 p, constant U& u, thread float& gen) {
    float L = log(DROSTE);
    float2 w = float2(log(max(length(p), 1e-5)), atan2(p.y, p.x));
    float al = L / TAU;                                                     // one turn = one generation
    float tw = 0.5 - 0.5 * cos(u.time * 0.10);                              // the spiral winds up and relaxes
    al *= floor(tw * 1.99);
    w = float2(w.x - al * w.y, w.y + al * w.x);
    w.x -= u.time * 0.28;
    gen = floor(w.x / L);
    w.x = w.x - gen * L;
    float r = exp(w.x);
    float2 q = r * float2(cos(w.y), sin(w.y));
    float2 h = clockLayer(q, u);
    float2 k = clockLayer(q * DROSTE, u);                                   // neighbours overlap the seam
    if (k.x > h.x) h = k;
    return h;
}
fragment float4 fs_clock(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 p = centred(in.uv, u.res) + u.mouse * 0.3;
    p = rot2(u.time * 0.05) * p;
    float3 col = float3(0.0);
    for (int s = 0; s < 2; s++) {
        float2 q = p + (float(s) - 0.5) * float2(0.9, 0.7) / u.res.y;
        float e = 2.0 / u.res.y, gen, g2;
        float2 h = clockMap(q, u, gen);
        float hx = clockMap(q + float2(e, 0.0), u, g2).x - h.x, hy = clockMap(q + float2(0.0, e), u, g2).x - h.x;
        float sc = 0.10 * max(length(q), 0.05);                              // slopes scale with the generation
        float3 n = normalize(float3(-hx, -hy, e / sc * 0.55));
        float3 l = normalize(float3(cos(u.time * 0.3), sin(u.time * 0.3), 0.8)), v = float3(0, 0, 1);
        float3 r = reflect(-v, n);
        float brush = 0.85 + 0.15 * vnoise2(float2(atan2(q.y, q.x) * 90.0, log(length(q) + 1e-4) * 60.0));
        float3 metal = h.y < 1.5 ? float3(1.0, 0.62, 0.22) : (h.y < 2.5 ? float3(0.95, 0.42, 0.28) : float3(0.75, 0.85, 1.0));
        float env = 0.10 + 0.55 * smoothstep(0.2, 0.9, r.y * 0.5 + 0.5 + 0.25 * sin(r.x * 6.0 + u.time * 0.4));
        float3 c = metal * env * brush + pow(max(dot(r, l), 0.0), 26.0) * (metal * 0.6 + 0.4) * 1.5;
        c *= 0.25 + 0.75 * h.x / 0.95;
        float w = ago(hist, fract(-log(length(q) + 1e-4) * 0.16) * 1.6).x;
        float3 deep = neon(0.58 + 0.07 * u.chord + 0.08 * gen);
        float3 back = deep * deep * (0.05 + 1.1 * w) ;                       // the beat glows behind the movement
        if (h.y > 2.5) c += deep * (0.15 + 1.4 * u.arp);
        col += 0.5 * mix(back, c, smoothstep(0.02, 0.12, h.x));
    }
    col += neon(0.58 + 0.07 * u.chord) * exp(-length(p) * 9.0) * (0.4 + 2.0 * u.kick);
    return float4(col, 1.0);
}
