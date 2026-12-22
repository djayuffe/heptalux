// 23. MIDNIGHT - fireworks written by the score: every half beat fires one shell, its type, colour
// and place drawn from the beat number. 480 000 sparks, reflected in black water.
static float3 nightCam(float3 p, constant U& u, thread float& z) {
    float a = 0.10 * sin(u.time * 0.13) + u.mouse.x * 0.5;
    p -= float3(0.0, 1.1, -8.0);
    p.xz = rot2(a) * p.xz;
    p.yz = rot2(0.33 + 0.03 * sin(u.time * 0.19) + u.mouse.y * 0.3) * p.yz;
    z = p.z;
    return p;
}
static float3 shellPos(float k) { return float3((hash11(k * 1.37 + 0.3) - 0.5) * 15.0, 5.4 + 4.2 * hash11(k * 2.11 + 1.0), 0.5 + 4.5 * hash11(k * 3.3 + 2.0)); }
static float3 shellHue(float k) { float3 h = neon(hash11(k * 4.7 + 5.0)); return h * h + 0.06; }

vertex PV vs_midnight(uint id [[vertex_id]], constant U& u [[buffer(0)]]) {
    const uint PER = 15000u;
    uint q = id % 240000u;
    float slot = float(q / PER), fi = float(q % PER);
    bool mirror = id >= 240000u;
    float spb = 30.0 / max(u.bpm, 1.0);                                      // half beats
    float k = floor(u.beat * 2.0) - slot + 2.0;                              // the first two slots still climb
    float age = (u.beat * 2.0 - k) * spb;
    float h1 = hash11(fi * 0.317 + k * 1.7), h2 = hash11(fi * 0.531 + k * 2.3 + 7.0), h3 = hash11(fi * 0.177 + k * 0.7 + 3.0);
    float3 c = shellPos(k), pos = c, col = float3(0.0);
    float kind = floor(hash11(k * 5.9 + 0.7) * 8.0);
    if (k >= 2.0 && k < 1e5) {
        if (age < 0.0) {                                                     // rocket trail, one beat of climb
            float s = 1.0 + age / (2.0 * spb) - h1 * 0.22;
            if (fi < 1200.0 && s > 0.0) {
                pos = float3(c.x * (0.7 + 0.3 * s), c.y * (1.0 - (1.0 - s) * (1.0 - s)), c.z);
                pos += (float3(h2, h3, hash11(fi)) - 0.5) * 0.10 * h1;
                col = float3(1.0, 0.62, 0.25) * (1.0 - h1) * 2.0;
            }
        } else {
            float z = h1 * 2.0 - 1.0, th = h2 * TAU, sr = sqrt(max(1.0 - z * z, 0.0));
            float3 d = float3(cos(th) * sr, z, sin(th) * sr);
            float sp = 7.6 * (0.90 + 0.10 * h3), drag = 2.1, grav = 0.55, life = 2.1, tail = 0.0;
            float3 hue = shellHue(k);
            if (kind < 2.5) { sp *= 0.35 + 0.65 * pow(h3, 0.33); }                                            // peony
            else if (kind < 3.5) { d = normalize(float3(cos(th), 0.10 * z, sin(th))); d.xy = rot2(0.5) * d.xy; if (h3 > 0.6) { sp *= 0.45; hue = hue.zxy; } }   // ring
            else if (kind < 4.5) { float n = 60.0; float g = floor(fi / PER * n) + 1.0; z = 1.0 - 2.0 * g / (n + 1.0); th = g * 2.399963; sr = sqrt(1.0 - z * z);
                                   d = float3(cos(th) * sr, z, sin(th) * sr); sp = 8.2; tail = h3 * 0.28; hue = mix(hue, float3(1.0, 0.65, 0.25), 0.4); }      // palm, with trails
            else if (kind < 5.5) { sp *= 0.8; grav = 0.95; life = 3.4; tail = h3 * 0.55; drag = 2.6; float n = 160.0; float g = floor(fi / PER * n) + 1.0;
                                   z = 1.0 - 2.0 * g / (n + 1.0); th = g * 2.399963; sr = sqrt(1.0 - z * z); d = float3(cos(th) * sr, z, sin(th) * sr); hue = float3(1.0, 0.62, 0.22); }   // willow
            else { sp *= h3 > 0.5 ? 1.0 : 0.5; hue = h3 > 0.5 ? hue : hue.yzx; }                              // double peony
            float t = max(age - tail, 0.0), e = (1.0 - exp(-drag * t)) / drag;
            pos = c + d * sp * e + float3(0.12 * t, -grav * t * t * 0.5 - 0.12 * t, 0.0);
            pos += (float3(hash11(fi * 0.71), hash11(fi * 0.91), hash11(fi * 0.37)) - 0.5) * 0.035;
            float f = clamp(1.0 - age / life, 0.0, 1.0);
            float crackle = 1.0 + 5.0 * step(0.93, hash11(fi * 0.13 + floor(age * 24.0) * 0.77)) * smoothstep(0.45, 0.9, age / life);
            col = mix(hue, float3(1.4, 1.2, 1.0), exp(-age * 7.0)) * f * f * crackle * (kind > 3.5 && kind < 5.5 ? 1.0 - 1.4 * tail : 1.0);
            col *= 1.0 + 6.0 * exp(-age * 9.0);
        }
    }
    float lum = 1.0;
    if (mirror) {
        if (pos.y < 0.0) col = float3(0.0);
        pos.y = -pos.y;
        pos.x += 0.10 * sin(pos.y * 9.0 + u.time * 2.5 + pos.x * 2.0) * (0.3 + 0.12 * abs(pos.y));
        pos.y += 0.10 * (h2 - 0.5) * abs(pos.y);
        lum = 0.30;
    } else if (pos.y < 0.0) col = float3(0.0);
    float z;
    float3 v = nightCam(pos, u, z);
    PV o;
    if (z < 0.3 || col.x + col.y + col.z < 0.002) { o.pos = float4(0.0, 0.0, -2.0, 1.0); o.size = 1.0; o.col = float3(0.0); return o; }
    float px = u.res.y / 1080.0;
    float size = clamp(34.0 * px / z, 1.3, 7.0);
    o.pos = float4(shake(float2(v.x * 1.12 / z * u.res.y / u.res.x, v.y * 1.12 / z), u), 0.5, 1.0);
    o.size = size;
    o.col = col * lum * 3.4 * px * px / (size * size) * (kind > 3.5 && kind < 5.5 ? 1.5 : 1.0);
    return o;
}
fragment float4 fs_night(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    // horizon of the same camera
    float pit = 0.33 + 0.03 * sin(u.time * 0.19) + u.mouse.y * 0.3, yaw = 0.10 * sin(u.time * 0.13) + u.mouse.x * 0.5;
    float3 rd = normalize(float3(uv, 1.12));
    rd.yz = rot2(-pit) * rd.yz; rd.xz = rot2(-yaw) * rd.xz;
    float3 d = rd;
    float water = 0.0;
    if (d.y < 0.0) {
        water = 1.0;
        float2 p = d.xz / max(-d.y, 0.004);
        d.y = -d.y + 0.012 * (vnoise2(p * float2(1.5, 3.0) + u.time * float2(0.4, 0.9)) - 0.3);
        d.x += 0.05 * (vnoise2(p * float2(2.0, 2.5) - u.time * 0.7) - 0.5);
        d = normalize(d);
    }
    float3 c = mix(float3(0.016, 0.016, 0.040), float3(0.002, 0.003, 0.012), smoothstep(0.0, 0.5, d.y));
    float3 g = d * 170.0, id = floor(g);
    if (hash31(id) > 0.994 && water < 0.5) c += 0.5 * smoothstep(0.5, 0.0, length(fract(g) - 0.5));
    // smoke lit by the last few bursts
    float spb = 30.0 / max(u.bpm, 1.0);                                      // half beats
    float sm = 0.35 + 1.3 * fbm3(d * 7.0 + float3(u.time * 0.10, -u.time * 0.07, u.time * 0.05));   // one drifting cloud, lit by all of them
    for (int i = 0; i < 7; i++) {
        float k = floor(u.beat * 2.0) - float(i);
        if (k < 2.0) break;
        float age = (u.beat * 2.0 - k) * spb;
        float3 b = normalize(shellPos(k) - float3(0.0, 1.1, -8.0));
        float r = length(d - b);
        c += shellHue(k) * sm * (exp(-r * 5.0) * 0.16 + exp(-r * 1.6) * 0.035) * exp(-age * 2.0) * 1.2;
    }
    // town along the shore
    float x = d.x / max(d.z, 0.05) * 26.0, el = d.y / max(length(d.xz), 0.05);
    float bl = floor(x), hh = 0.012 + 0.040 * pow(hash11(bl * 1.3 + 3.0), 3.0) + 0.010 * vnoise2(float2(x * 0.15, 2.0));
    if (d.z > 0.0 && el < hh) {
        float2 w = float2(fract(x) * 5.0, el * 330.0), wi = floor(w);
        float lit = step(0.62, hash21(wi + bl * 17.0)) * step(0.25, fract(w.x)) * step(0.35, fract(w.y));
        c = float3(0.004, 0.004, 0.009) + mix(float3(1.0, 0.6, 0.25), float3(0.7, 0.85, 1.0), step(0.8, hash21(wi * 3.0 + bl))) * lit * 0.45;
    }
    if (water > 0.5) c = c * 0.42 + float3(0.001, 0.002, 0.006);
    return float4(c, 1.0);
}
