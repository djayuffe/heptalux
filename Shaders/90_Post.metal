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

// The SDR curve plus what it throws away: above mid grey the light keeps rising at a steady slope and
// rolls off only at the brightest white the display can show right now. peak = 1 gives the SDR curve.
static float3 hdrFit(float3 x, float peak) {
    float room = max(peak - 1.0, 1e-3);
    return acesFit(x) + room * (1.0 - exp(-0.95 * max(x - 0.6, float3(0.0)) / room)) * smoothstep(1.0, 1.05, peak);
}
// Scene colours are read as Display P3 on an HDR screen: greys stay put, saturated light reaches the edge
// of the panel's gamut. Extended sRGB carries that as components below zero.
static float3 wideGamut(float3 c) {
    return float3(1.22494 * c.x - 0.22494 * c.y, -0.04206 * c.x + 1.04206 * c.y, -0.01964 * c.x - 0.07864 * c.y + 1.09828 * c.z);
}
fragment float4 fs_post(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant uchar* title [[buffer(1)]],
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
    col.x = hdr.sample(smp, 0.5 + c * (1.0 - ca)).x;
    col.y = hdr.sample(smp, uv).y;
    col.z = hdr.sample(smp, 0.5 + c * (1.0 + ca)).z;
    float3 bl = bloom.sample(smp, uv).xyz;
    col += bl * (0.16 + 0.05 * u.kick);
    col *= 1.0 - 0.75 * r2;
    col *= mask * (1.0 + u.trans * 5.0);
    col += float3(0.8, 0.9, 1.2) * u.trans * mask * 0.6;
    float peak = max(u.edr, 1.0);
    col = pow(max(hdrFit(max(col, float3(0.0)) * 1.15, peak), float3(0.0)), float3(1.0 / 2.2));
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
