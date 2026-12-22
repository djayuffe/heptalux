// 8. SINGING SAND - 600 000 grains find the still lines of a vibrating plate.
// The plate's mode pair is the chord being played, so the figure changes with the harmony.
static float4 sandMode(float chord) {                  // (n, m) now, (n, m) before
    const float2 M[4] = { float2(3.0, 5.0), float2(2.0, 7.0), float2(4.0, 7.0), float2(5.0, 8.0) };
    int i = int(chord) & 3;
    float2 a = M[i], b = M[(i + 3) & 3];
    return float4(a.x, a.y, b.x, b.y);
}
static float3 sandOne(float2 p, float2 nm) {           // value, gradient
    float2 q = (p * 0.5 + 0.5) * PI;
    float cnx = cos(nm.x * q.x), cmy = cos(nm.y * q.y), cmx = cos(nm.y * q.x), cny = cos(nm.x * q.y);
    float snx = sin(nm.x * q.x), smy = sin(nm.y * q.y), smx = sin(nm.y * q.x), sny = sin(nm.x * q.y);
    return float3(cnx * cmy - cmx * cny,
                  (-nm.x * snx * cmy + nm.y * smx * cny) * PI * 0.5,
                  (-nm.y * cnx * smy + nm.x * cmx * sny) * PI * 0.5);
}
static float3 sandField(float2 p, constant U& u) {
    float4 m = sandMode(u.chord);
    float k = smoothstep(0.0, 1.6, u.chordBeats);
    float3 f = mix(sandOne(p, m.zw), sandOne(p, m.xy), k);
    // a slow breathing diagonal keeps the lines alive inside a chord
    float w = 0.16 * sin(u.time * 0.7);
    f.x += w * p.x * p.y * 2.0; f.y += w * p.y * 2.0; f.z += w * p.x * 2.0;
    return f;
}
static void sandCam(constant U& u, thread float3& ro, thread float3& f, thread float3& r, thread float3& up) {
    float a = u.time * 0.11 + u.mouse.x * 2.0;
    float el = 0.85 + 0.25 * sin(u.time * 0.17) + u.mouse.y * 0.5;
    ro = 2.75 * float3(sin(a) * cos(el), sin(el), cos(a) * cos(el));
    f = normalize(float3(0.0, 0.05, 0.0) - ro);
    r = normalize(cross(float3(0, 1, 0), f));
    up = cross(f, r);
}
vertex PV vs_sand(uint id [[vertex_id]], constant U& u [[buffer(0)]]) {
    float fid = float(id);
    float2 h = float2(hash11(fid * 0.0913 + 0.7), hash11(fid * 0.0717 + 31.3));
    float2 p = h * 2.0 - 1.0;
    float3 f = float3(0.0);
    for (int i = 0; i < 9; i++) {                      // walk downhill to a node line
        f = sandField(p, u);
        float2 g = f.yz;
        float2 s = -g * f.x / (dot(g, g) + 0.8);
        float l = length(s);
        p += s * min(1.0, 0.06 / max(l, 1e-5)) * 0.8;
        p = float2(clamp(p.x, -1.0, 1.0), clamp(p.y, -1.0, 1.0));
    }
    float h3 = hash11(fid * 0.271 + 3.0), h4 = hash11(fid * 0.533 + 9.0);
    float shake = 0.022 + 0.035 * u.kick + 0.02 * u.arp;
    p += (float2(h3, h4) - 0.5) * shake * (0.4 + h.x);
    float hop = pow(hash11(fid * 0.41 + floor(u.beat)), 5.0);
    float y = 0.004 + hop * 0.55 * u.kick * (1.0 - u.kick) * 4.0 + 0.02 * abs(f.x) * u.lead;
    float3 pos = float3(p.x, y, p.y);
    float3 ro, fw, r, up;
    sandCam(u, ro, fw, r, up);
    float3 d = pos - ro;
    float z = max(dot(d, fw), 0.1), px = u.res.y / 1080.0;
    float2 xy = float2(dot(d, r), dot(d, up)) * 1.9 / z;
    PV o;
    float size = clamp((1.5 + 2.5 * h4 * h4) * px * 3.0 / z, 1.2, 9.0);
    o.pos = float4(xy.x * u.res.y / u.res.x, xy.y, 0.5, 1.0);
    o.size = size;
    float settle = exp(-abs(f.x) * 5.0);
    float glint = pow(hash11(fid * 0.19 + floor(u.time * 9.0) * 0.37), 40.0);
    float3 gold = mix(float3(1.0, 0.50, 0.14), float3(1.0, 0.86, 0.60), h3);
    float3 hot = neon(0.56 + 0.13 * u.chord + 0.10 * length(p));
    float3 c = mix(hot * hot * 1.3, gold, settle) * (0.13 + 0.10 * settle + 0.30 * u.arp * h4);
    o.col = (c + glint * float3(3.5, 3.0, 2.4)) * px * px * 0.62 / (size * size);
    return o;
}
fragment float4 fs_sandbg(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float3 ro, fw, r, up;
    sandCam(u, ro, fw, r, up);
    float3 rd = normalize(uv.x * r + uv.y * up + 1.9 * fw);
    float3 tint = neon(0.56 + 0.13 * u.chord);
    float3 col = float3(0.006, 0.006, 0.014) + tint * tint * 0.05 * exp(-dot(uv, uv) * 0.8) * (0.4 + u.kick);
    float t = -ro.y / rd.y;
    if (t > 0.0) {
        float3 p = ro + rd * t;
        float e = max(abs(p.x), abs(p.z));
        if (e < 1.02) {
            float3 f = sandField(p.xz, u);
            float ring = ago(hist, length(p.xz) * 0.35).x;          // kick rolls out from the driver
            float3 n = normalize(float3(-f.y * 0.012 * (1.0 + 3.0 * ring), 1.0, -f.z * 0.012 * (1.0 + 3.0 * ring)));
            float3 q = reflect(rd, n);
            float sheen = pow(max(dot(q, normalize(float3(0.4, 0.8, -0.3))), 0.0), 30.0) + 0.35 * pow(max(dot(q, normalize(float3(-0.7, 0.6, 0.5))), 0.0), 12.0);
            float brushed = 0.85 + 0.15 * hash21(floor(float2(length(p.xz) * 420.0, 3.0)));
            col = float3(0.012, 0.014, 0.024) + float3(0.10, 0.12, 0.18) * sheen * brushed;
            col += tint * tint * abs(f.x) * (0.020 + 0.30 * ring + 0.05 * u.lead);
            col += tint * smoothstep(0.985, 1.0, e) * (0.35 + 1.4 * u.kick);
            col += float3(1.0, 0.9, 0.7) * exp(-dot(p.xz, p.xz) * 900.0) * (0.3 + 3.0 * u.kick);
        } else col += tint * 0.05 * exp(-(e - 1.0) * 5.0) * (0.5 + 2.0 * u.kick);
    }
    return float4(col, 1.0);
}
