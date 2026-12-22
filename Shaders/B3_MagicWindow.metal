// 26. MAGIC WINDOW - nothing on the wall is drawn. A clear pane is ground, by solving a Poisson
// equation, so that plain parallel light refracted through its faint ripples lands as words.
constant int PW = 512;
constant int PH = 288;
constant float PANE_X = 1.6;                                                 // half size of the pane
constant float PANE_Y = 0.9;
constant float THROW = 2.2;                                                  // pane to wall
constant float GLASS = 1.5;
constant float2 WALL = float2(2.0, 1.125);                                   // half size of the light map
constant uchar WORDS[80] = {
    0,0,'L','I','G','H','T',0,0,0,   0,'W','R','I','T','E','S',0,0,0,   0,0,0,'T','H','I','S',0,0,0,   0,'N','O',' ','I','N','K',0,0,0,
    'N','O',' ','S','C','R','E','E','N',0,   0,0,'O','N','L','Y',0,0,0,0,   0,0,'G','L','A','S','S',0,0,0,   'H','E','P','T','A','L','U','X',0,0 };

static float paneWord(float2 p, float bar) {                                 // 1 on a letter; p in pane units
    int w = int(floor(bar)) & 7, first = -1, last = 0;
    for (int i = 0; i < 10; i++) if (WORDS[w * 10 + i] != 0) { if (first < 0) first = i; last = i; }
    float n = float(last - first + 1), s = min(2.75 / (n * 6.0 - 1.0), 0.092);
    float x = p.x / s + (n * 6.0 - 1.0) * 0.5, y = p.y / s + 3.5;
    if (x < 0.0 || x >= n * 6.0) return 0.0;
    return glyphBit(uint(WORDS[w * 10 + first + int(x / 6.0)]), float2(gmod(x, 6.0), y));
}
// Red-black successive over-relaxation, in place. Light conservation gives the right-hand side:
// brightness I needs the area element 1/I = 1 + THROW (n - 1) laplace(h).
kernel void window_solve(constant U& u [[buffer(0)]], device float* h [[buffer(1)]], uint2 g [[thread_position_in_grid]]) {
    int2 q = int2(g);
    int i = q.y * PW + q.x;
    if (u.frame < 0.5) { h[i] = 0.0; return; }
    if (((q.x + q.y + int(u.frame)) & 1) == 1 || q.x == 0 || q.y == 0 || q.x == PW - 1 || q.y == PH - 1) return;
    float cell = 2.0 * PANE_X / float(PW);
    float2 p = (float2(g) + 0.5) * cell - float2(PANE_X, PANE_Y);
    float on = 0.0;
    for (int k = 0; k < 4; k++) on += 0.25 * paneWord(p + cell * 0.8 * float2(k < 2 ? -0.5 : 0.5, (k & 1) == 0 ? -0.5 : 0.5), u.bar);
    float want = mix(0.70, 2.7, on);
    float f = (1.0 / want - 1.0) / (THROW * (GLASS - 1.0));
    float avg = 0.25 * (h[i - 1] + h[i + 1] + h[i - PW] + h[i + PW]);
    h[i] += 1.92 * (avg - 0.25 * cell * cell * f - h[i]);
}
kernel void window_show(const device float* h [[buffer(1)]], texture2d<float, access::write> dst [[texture(0)]], uint2 g [[thread_position_in_grid]]) {
    int2 q = clamp(int2(g), int2(1, 1), int2(PW - 2, PH - 2));
    int i = q.y * PW + q.x;
    float c = 4.0 * PANE_X / float(PW);
    dst.write(float4(h[i] * 100.0, (h[i + 1] - h[i - 1]) / c, (h[i + PW] - h[i - PW]) / c, 1.0), g);
}
// Two million photons a pass, each refracted by Snell's law at the ground face.
kernel void window_photons(constant U& u [[buffer(0)]], device atomic_uint* acc [[buffer(2)]], texture2d<float> pane [[texture(0)]], uint id [[thread_position_in_grid]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 c = float2(float(id & 2047u), float(id >> 11u));
    float n = gmod(u.frame, 1021.0);
    float r1 = hash21(c + n * 0.617), r2 = hash21(c.yx + n * 1.313 + 17.0), x = hash21(c + n * 0.271 + 53.0);
    float2 uv = (c + float2(r1, r2)) / float2(2048.0, 1024.0);
    float2 s = pane.sample(smp, uv).yz;
    float3 d = refract(float3(0, 0, 1), normalize(float3(s, -1.0)), GLASS + 0.05 * (x - 0.5));
    float2 p = (uv * 2.0 - 1.0) * float2(PANE_X, PANE_Y) + d.xy / d.z * THROW;
    float2 w = (p / WALL * 0.5 + 0.5) * float2(1024.0, 576.0);
    if (w.x < 0.0 || w.y < 0.0 || w.x >= 1024.0 || w.y >= 576.0) return;
    uint at = (uint(w.y) * 1024u + uint(w.x)) * 3u;
    float3 q = specRGB(x) / SPEC_AVG * 64.0;
    atomic_fetch_add_explicit(&acc[at], uint(q.x), memory_order_relaxed);
    atomic_fetch_add_explicit(&acc[at + 1u], uint(q.y), memory_order_relaxed);
    atomic_fetch_add_explicit(&acc[at + 2u], uint(q.z), memory_order_relaxed);
}
kernel void window_resolve(device atomic_uint* acc [[buffer(2)]], texture2d<float, access::read> old [[texture(0)]],
                           texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) {
    uint at = (g.y * 1024u + g.x) * 3u;
    float3 n = float3(float(atomic_exchange_explicit(&acc[at], 0u, memory_order_relaxed)), float(atomic_exchange_explicit(&acc[at + 1u], 0u, memory_order_relaxed)),
                      float(atomic_exchange_explicit(&acc[at + 2u], 0u, memory_order_relaxed)));
    float cell = 2.0 * WALL.x / 1024.0;
    n /= 2097152.0 * cell * cell / (4.0 * PANE_X * PANE_Y) * 64.0;
    n = mix(old.read(g).xyz, n, 0.18);
    dst.write(float4(min(n, float3(40.0)), 1.0), g);
}
static float3 wallLight(texture2d<float> map, float2 p, float blur) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 uv = p / WALL * 0.5 + 0.5, o = blur / float2(1024.0, 576.0);
    if (max(abs(uv.x - 0.5), abs(uv.y - 0.5)) > 0.5) return float3(0.0);
    float3 s = map.sample(smp, uv).xyz * 0.28;
    for (int i = 0; i < 4; i++) s += map.sample(smp, uv + o * float2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0)).xyz * 0.18;
    return s;
}
fragment float4 fs_window(VOut in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> map [[texture(0)]], texture2d<float> pane [[texture(1)]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 uv = centred(in.uv, u.res);
    float a = 0.50 * sin(u.time * 0.17 + 0.9) + u.mouse.x;
    float3 ro = float3(sin(a) * 4.9, 0.45 + 0.35 * sin(u.time * 0.23) + u.mouse.y, -cos(a) * 4.9);
    float3 rd = camRay(uv, ro, float3(0.0, 0.0, -0.45), 0.03 * sin(u.time * 0.4), 2.35);
    // map and pane rows run downwards, world y runs upwards
    float3 lamp = float3(1.0, 0.86, 0.66) * (0.50 + 0.55 * u.kick);
    float3 col = float3(0.0), tint = float3(1.0), d = rd;
    float tp = (-THROW - ro.z) / rd.z;
    float2 q = (ro + rd * tp).xy;
    float2 b = abs(q) - float2(PANE_X, PANE_Y);
    float frame = max(b.x, b.y);
    float3 surf = float3(0.0);
    bool solid = false;
    if (tp > 0.0 && frame < 0.07) {
        if (frame > 0.0) {                                                   // brushed frame
            solid = true;
            surf = float3(0.05, 0.055, 0.07) * (0.6 + 0.8 * smoothstep(0.0, 0.035, frame) * smoothstep(0.07, 0.035, frame)) + lamp * 0.05;
        } else {
            float3 h = pane.sample(smp, float2(q.x / PANE_X, -q.y / PANE_Y) * 0.5 + 0.5).xyz;
            float2 g = float2(h.y, -h.z);
            float3 n = normalize(float3(g * 5.0, -1.0));                      // slopes shown five times steeper in the glints only
            float fr = 0.04 + 0.96 * pow(1.0 - clamp(-dot(rd, n), 0.0, 1.0), 5.0);
            float3 r = reflect(rd, n);
            float bar = smoothstep(0.80, 0.95, sin(r.x * 7.0 + 1.0)) * smoothstep(-0.2, 0.3, r.y) + 0.7 * smoothstep(0.985, 0.998, dot(r, normalize(float3(-0.3, 0.5, -0.8))));
            surf = float3(0.75, 0.9, 1.0) * bar * (0.10 + fr) + neon(0.55 + 0.05 * u.chord) * 0.010;
            tint = float3(0.90, 0.95, 0.94);
            d = normalize(float3(rd.xy + g * (GLASS - 1.0), rd.z));           // what you see through it bends by the same law
        }
    }
    if (!solid) {
        float3 o = tp > 0.0 ? ro + rd * tp : ro;
        float t = -o.z / d.z;
        float3 p = o + d * t;
        float grain = 0.86 + 0.14 * vnoise2(p.xy * 60.0) + 0.05 * (vnoise2(p.xy * 9.0) - 0.5);
        float3 l = wallLight(map, float2(p.x, -p.y), 0.9);
        col = l * lamp * grain * 0.40;
        col += float3(0.010, 0.012, 0.020) * grain * exp(-dot(p.xy, p.xy) * 0.06);
        col += lamp * 0.035 * grain * exp(-dot(p.xy, p.xy) * 0.25);          // bounce
        // dusty air: between pane and wall the light is part way to becoming letters
        float3 air = float3(0.0);
        for (int i = 0; i < 14; i++) {
            float f = (float(i) + hash21(in.uv * u.res)) / 14.0;
            float3 s = o + d * t * f;
            if (s.z < -THROW || max(abs(s.x) - PANE_X, abs(s.y) - PANE_Y) > 0.0) continue;
            float k = 1.0 + s.z / THROW;
            air += mix(float3(1.0), wallLight(map, float2(s.x, -s.y), 2.0 + 14.0 * (1.0 - k)), k * k);
        }
        col += air / 14.0 * lamp * 0.030 * t;
        col *= tint;
    }
    return float4(col + surf, 1.0);
}
