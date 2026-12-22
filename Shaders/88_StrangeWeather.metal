// 14. STRANGE WEATHER - a sheet of a million points folded six times through Pickover's map.
// Few enough folds that the chaos stays silk; the harmony moves the coefficients.
static Spark stormSpark(uint id, constant U& u) {
    const uint N = 1024u;
    float2 g = float2(float(id % N), float(id / N)) / float(N);
    g += (float2(hash11(float(id) * 0.117), hash11(float(id) * 0.231 + 5.0)) - 0.5) / float(N);
    float th = g.x * TAU, z = g.y * 2.0 - 1.0, s = sqrt(max(1.0 - z * z, 0.0));
    float3 p = float3(cos(th) * s, sin(th) * s, z) * (1.0 + 0.10 * u.bass);
    float t = u.time;
    float a = 1.75 + 0.35 * sin(t * 0.13), b = 0.72 + 0.25 * sin(t * 0.17 + 1.0);
    float c = -0.95 + 0.30 * sin(t * 0.11 + 2.0), d = -1.65 + 0.30 * sin(t * 0.15 + 4.0);
    float3 prev = p;
    float stretch = 0.0;
    float folds = 3.0 + 3.0 * smoothstep(0.0, 0.35, u.phase);                // folds in one by one
    for (int i = 0; i < 6; i++) {
        float k = clamp(folds - float(i), 0.0, 1.0);
        float3 q = float3(sin(a * p.y) - p.z * cos(b * p.x), p.z * sin(c * p.x) - cos(d * p.y), sin(p.x + 0.4 * sin(t * 0.2)));
        prev = p;
        p = mix(p, q, k * k * (3.0 - 2.0 * k));
        stretch += length(p - prev);
    }
    Spark o;
    o.pos = (p - float3(0.0, 0.0, 0.1)) * 1.45 + (p / max(length(p), 0.2)) * u.kick * 0.10 * hash11(float(id) * 0.713);
    float hue = 0.58 + 0.055 * stretch + 0.06 * u.chord + 0.10 * p.z;
    float3 h = neon(hue);
    float vein = pow(0.5 + 0.5 * cos(th * 12.0 + z * 5.0 - t * 2.0), 24.0);  // threads woven into the sheet
    float spark = pow(hash11(float(id) * 0.377 + floor(t * 12.0) * 0.071), 200.0);
    o.col = h * h * (0.95 + 0.7 * u.lead) + (h + 0.4) * vein * (0.8 + 2.4 * u.arp) + float3(30.0) * spark * (0.3 + u.hat);
    return o;
}
vertex PV vs_storm(uint id [[vertex_id]], constant U& u [[buffer(0)]]) { return loomProject(stormSpark(id, u), u); }
