// HDR post chain: progressive bloom, then lens, tonemap, CRT cut, titles.
kernel void bloom_down(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                       uint2 g [[thread_position_in_grid]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 o = float2(1.0 / float(src.get_width()), 1.0 / float(src.get_height()));
    float2 uv = (float2(g) + 0.5) / float2(float(dst.get_width()), float(dst.get_height()));
    float3 c = src.sample(smp, uv).xyz * 0.2;
    for (int i = 0; i < 4; i++) {
        float2 s = float2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0);
        float3 a = src.sample(smp, uv + s * o).xyz;
        float3 b = src.sample(smp, uv + s * o * float2(2.0, 0.6)).xyz;
        c += min(a, float3(40.0)) * 0.12 + min(b, float3(40.0)) * 0.08;
    }
    dst.write(float4(c, 1.0), g);
}
kernel void bloom_up(constant U& u [[buffer(0)]], texture2d<float> small [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                     texture2d<float> same [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 o = float2(1.0 / float(small.get_width()), 1.0 / float(small.get_height()));
    float2 uv = (float2(g) + 0.5) / float2(float(dst.get_width()), float(dst.get_height()));
    float3 c = float3(0.0);
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        float w = (x == 0 ? 2.0 : 1.0) * (y == 0 ? 2.0 : 1.0) / 16.0;
        c += small.sample(smp, uv + float2(float(x), float(y)) * o).xyz * w;
    }
    dst.write(float4(same.sample(smp, uv).xyz * 0.55 + c * 0.85, 1.0), g);
}

static float3 acesFit(float3 x) {
    return clamp(x * (2.51 * x + 0.03) / (x * (2.43 * x + 0.59) + 0.14), float3(0.0), float3(1.0));
}

// Light meter: a histogram of the quarter-size picture in quarter stops, from 2^-6 up.
kernel void meter_count(texture2d<float, access::read> src [[texture(0)]], device atomic_uint* bins [[buffer(1)]], uint2 g [[thread_position_in_grid]]) {
    float3 c = src.read(g).xyz;
    float v = max(max(c.x, max(c.y, c.z)), 0.0156);
    atomic_fetch_add_explicit(&bins[uint(clamp(log2(v) * 4.0 + 24.0, 0.0, 63.0))], 1u, memory_order_relaxed);
}
// The level only half a percent of the picture exceeds, eased over time. u.frame = share of the way to go.
kernel void meter_read(constant U& u [[buffer(0)]], device uint* bins [[buffer(1)]], device float* level [[buffer(2)]], uint id [[thread_position_in_grid]]) {
    float all = 0.0, seen = 0.0, at = 0.0;
    for (int i = 0; i < 64; i++) all += float(bins[i]);
    for (int i = 63; i >= 0; i--) {
        float n = float(bins[i]), want = all * 0.005 - seen;
        if (n >= want && n > 0.0) { at = float(i) + 1.0 - want / n; break; }
        seen += n;
    }
    for (int i = 0; i < 64; i++) bins[i] = 0u;
    if (all < 1.0) return;
    at = (at - 24.0) * 0.25;
    float old = level[id];
    level[id] = old <= 0.0 || u.st < 0.1 ? exp2(at) : exp2(mix(log2(old), at, u.frame));
}
// The SDR curve plus what it throws away: above mid grey the light keeps rising and rolls off only at the
// brightest white the display can show right now. The slope is set so that the picture's own highlights
// (the metered level) use about 80 % of that headroom. peak = 1 gives the SDR curve.
static float3 hdrFit(float3 x, float peak, float bright) {
    float room = max(peak - 1.0, 1e-3), knee = clamp(0.5 * bright, 0.15, 0.45), b = max(bright - knee, 0.05);
    float slope = clamp(1.6 * room * (b + knee) / (b * b), 0.95, 3.6);
    float3 over = max(x - knee, float3(0.0));
    over = over * over / (over + knee);                                      // eases in, no kink in the midtones
    return acesFit(x) + room * (1.0 - exp(-slope * over / room)) * smoothstep(1.0, 1.05, peak);
}
// Scene colours are read as Display P3 on an HDR screen: greys stay put, saturated light reaches the edge
// of the panel's gamut. Extended sRGB carries that as components below zero.
static float3 wideGamut(float3 c) {
    return float3(1.22494 * c.x - 0.22494 * c.y, -0.04206 * c.x + 1.04206 * c.y, -0.01964 * c.x - 0.07864 * c.y + 1.09828 * c.z);
}
fragment float4 fs_post(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant uchar* title [[buffer(1)]], constant float* meter [[buffer(2)]],
                        texture2d<float> hdr [[texture(0)]], texture2d<float> bloom [[texture(1)]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 uv = in.uv;
    // scene cuts: the picture collapses to a line like a CRT switching off
    float open = max(1.0 - u.trans, 0.004);
    float cy = (uv.y - 0.5) / open;
    float mask = smoothstep(0.5, 0.497, abs(cy));
    uv.y = cy + 0.5;
    uv = 0.5 + (uv - 0.5) * (1.0 - 0.014 * u.kick);                     // picture punches with the kick
    float2 c = uv - 0.5;
    float r2 = dot(c, c);
    float ca = (0.004 + 0.012 * u.snare + 0.03 * u.trans) * r2 * 2.0;
    float3 col;
    // four neighbours, one render pixel away: restores the crispness that scaling and sampling took
    float2 px = 1.0 / float2(float(hdr.get_width()), float(hdr.get_height()));
    float3 n0 = hdr.sample(smp, uv + float2(px.x, 0.0)).xyz, n1 = hdr.sample(smp, uv - float2(px.x, 0.0)).xyz;
    float3 n2 = hdr.sample(smp, uv + float2(0.0, px.y)).xyz, n3 = hdr.sample(smp, uv - float2(0.0, px.y)).xyz;
    col.x = hdr.sample(smp, 0.5 + c * (1.0 - ca)).x;
    col.y = hdr.sample(smp, uv).y;
    col.z = hdr.sample(smp, 0.5 + c * (1.0 + ca)).z;
    float3 lo = min(col, min(min(n0, n1), min(n2, n3))), hi = max(col, max(max(n0, n1), max(n2, n3)));
    float3 amount = sqrt(clamp(lo / max(hi, float3(1e-3)), float3(0.0), float3(1.0))) * 0.55;   // adaptive: strong in soft detail, none across hard edges
    col = clamp(col + (col - 0.25 * (n0 + n1 + n2 + n3)) * amount, lo * 0.85, hi * 1.12);
    float3 bl = bloom.sample(smp, uv).xyz;
    col += bl * (0.16 + 0.05 * u.kick);
    col *= 1.0 - 0.75 * r2;
    col *= mask * (1.0 + u.trans * 5.0);
    col += float3(0.8, 0.9, 1.2) * u.trans * mask * 0.6;
    float peak = max(u.edr, 1.0);
    col = pow(max(hdrFit(max(col, float3(0.0)) * 1.15, peak, meter[0] * 1.15), float3(0.0)), float3(1.0 / 2.2));
    // title card, chunky pixels, typed in then wiped
    float cell = 3.0;
    float2 tp = (float2(in.uv.x, in.uv.y) * u.res / (u.res.y / 540.0) - float2(32.0, 486.0)) / cell;
    if (u.st < 6.0 && tp.x >= 0.0 && tp.y >= -1.0 && tp.y < 8.0) {
        float i = floor(tp.x / 6.0);
        float n = 0.0;
        while (n < 31.0 && title[int(n)] != 0) n += 1.0;
        float shown = min(u.st * 18.0 - 8.0, n), gone = (u.st - 4.6) * 26.0;
        if (i < shown && i >= gone) {
            col *= 0.30;                                                // plate, so it reads on any scene
            float on = glyphBit(uint(title[int(i)]), float2(gmod(tp.x, 6.0), tp.y));
            float3 tc = mix(float3(1.0), neon(tp.y * 0.06 + u.time * 0.3), 0.55);
            col = mix(col, tc, on * 0.95);
        }
        if (i == floor(max(shown, 0.0)) && shown < n && gmod(tp.x, 6.0) < 5.0) col = float3(1.0);
    }
    col += (hash21(in.uv * u.res + fract(u.time * 7.13) * 311.0) - 0.5) * 0.028;
    if (u.edr < 0.5) return float4(clamp(col, float3(0.0), float3(1.0)), 1.0);
    col = pow(max(col, float3(0.0)), float3(2.2));                          // extended linear, 1 = SDR white
    return float4(mix(col, wideGamut(col), smoothstep(1.0, 1.25, peak)), 1.0);
}
