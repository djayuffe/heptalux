// HDR post chain: progressive bloom, then lens, tonemap, CRT cut, titles.
kernel void bloom_down(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                       uint2 g [[thread_position_in_grid]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 o = float2(1.0 / float(src.get_width()), 1.0 / float(src.get_height()));
    float2 uv = (float2(g) + 0.5) / float2(float(dst.get_width()), float(dst.get_height()));
    float3 c = min(src.sample(smp, uv).xyz, float3(40.0)) * 0.2;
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
// Merge local histograms to avoid thousands of contending device atomics
// on black backgrounds. Edge groups can have fewer than 64 threads.
kernel void meter_count(texture2d<float, access::read> src [[texture(0)]], device atomic_uint* bins [[buffer(1)]],
                        uint2 g [[thread_position_in_grid]], uint tid [[thread_index_in_threadgroup]],
                        uint2 size [[threads_per_threadgroup]]) {
    threadgroup atomic_uint localBins[64];
    uint stride = size.x * size.y;
    for (uint i = tid; i < 64; i += stride) atomic_store_explicit(&localBins[i], 0u, memory_order_relaxed);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    float3 c = src.read(g).xyz;
    float v = max(max(c.x, max(c.y, c.z)), 0.015625);
    uint bin = uint(clamp(log2(v) * 4.0 + 24.0, 0.0, 63.0));
    atomic_fetch_add_explicit(&localBins[bin], 1u, memory_order_relaxed);
    threadgroup_barrier(mem_flags::mem_threadgroup);
    for (uint i = tid; i < 64; i += stride) {
        uint n = atomic_load_explicit(&localBins[i], memory_order_relaxed);
        if (n) atomic_fetch_add_explicit(&bins[i], n, memory_order_relaxed);
    }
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
// Add highlights along the incident colour vector. A single shoulder on
// the brightest channel preserves saturated glints. Protect dim backgrounds
// with a floor on the white reference and reserve the final stops for spikes.
static float3 hdrFit(float3 x, float peak, float bright) {
    x = min(x, float3(65504.0));
    float3 base = acesFit(x);
    if (peak <= 1.0) return base;
    float white = max(bright, 0.85);
    float knee = clamp(0.32 * white, 0.30, 0.55);
    float v = max(x.x, max(x.y, x.z));
    float d = max(0.0, v - knee);
    float q = d / (white - knee);
    float gain = 1.0 - exp2(-3.25 * q * q / (0.26 + 0.74*q));
    return base + (peak - 1.0) * gain * (x / max(v, 1e-5));
}
// Scene colours are read as Display P3 on an HDR screen: greys stay put, saturated light reaches the edge
// of the panel's gamut. Extended sRGB carries that as components below zero.
static float3 wideGamut(float3 c) {
    return float3(1.22494 * c.x - 0.22494 * c.y, -0.04206 * c.x + 1.04206 * c.y, -0.01964 * c.x - 0.07864 * c.y + 1.09828 * c.z);
}
// Ink separation. 0: the colour is physics and stays; 1 red, 2 ochre, 3 blue: warm (for blue: cool) light prints as that
// one ink and all else as neutral; 4: neutral only; 5: the scene mixes its own inks. Brightness is never changed.
constant uchar INKS[194] = { 2, 1, 3, 1, 0, 1, 1, 2, 1, 3, 0, 1, 3, 1, 0, 3, 1, 4, 1, 2, 2, 0, 2, 3, 1, 0, 1, 4, 1, 1, 2, 2, 2, 0, 1, 2, 1, 0, 2, 2, 0, 2, 2, 1, 4, 1, 3, 1, 1, 3, 1, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 1, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5};
static float3 inkPrint(float3 c, int k) {
    float g = dot(c, float3(0.2627, 0.6780, 0.0593)), m = max(max(c.x, max(c.y, c.z)), 1e-5);
    if (k == 0) return mix(float3(g), c, 0.88);
    if (k == 5) return mix(float3(g), c, 0.96);
    float3 ink = k == 1 ? float3(0.80, 0.060, 0.022) : k == 2 ? float3(0.74, 0.40, 0.085) : float3(0.045, 0.110, 0.72);
    float share = k == 4 ? 0.0 : k == 3 ? clamp((c.z - c.x) / m * 1.5 - 0.15, 0.0, 1.0) : clamp((c.x - max(c.z * 0.9, c.y * (k == 1 ? 0.95 : 0.70))) / m * 1.9 - 0.10, 0.0, 1.0);
    share *= 1.0 - smoothstep(0.7, 3.0, g);                                       // the hottest light burns to paper
    float gi = dot(ink, float3(0.2627, 0.6780, 0.0593));
    return g * mix(float3(1.035, 1.0, 0.925), ink / max(gi, 0.12), share);
}
fragment float4 fs_post(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant uchar* title [[buffer(1)]], constant float* meter [[buffer(2)]],
                        constant float2& cut [[buffer(3)]], texture2d<float> hdr [[texture(0)]], texture2d<float> bloom [[texture(1)]],
                        texture2d<float> before [[texture(2)]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 uv = in.uv;
    float dry = (u.scene > 50.5 && u.scene < 131.5) || u.scene > 132.5 ? 1.0 : 0.0;           // scenes 52-132 are printed, not projected: no glow, no lens, no punch
    uv = 0.5 + (uv - 0.5) * (1.0 - 0.008 * u.kick * (1.0 - dry));
    float2 c = uv - 0.5;
    float r2 = dot(c, c);
    float ca = 0.004 * u.snare * (1.0 - dry) * r2 * 2.0;
    float3 col;
    // four neighbours, one render pixel away: restores the crispness that scaling and sampling took
    float2 px = 1.0 / float2(float(hdr.get_width()), float(hdr.get_height()));
    float3 n0 = hdr.sample(smp, uv + float2(px.x, 0.0)).xyz, n1 = hdr.sample(smp, uv - float2(px.x, 0.0)).xyz;
    float3 n2 = hdr.sample(smp, uv + float2(0.0, px.y)).xyz, n3 = hdr.sample(smp, uv - float2(0.0, px.y)).xyz;
    if (ca == 0.0) col = hdr.sample(smp, uv).xyz;
    else {
        col.x = hdr.sample(smp, 0.5 + c * (1.0 - ca)).x;
        col.y = hdr.sample(smp, uv).y;
        col.z = hdr.sample(smp, 0.5 + c * (1.0 + ca)).z;
    }
    float3 lo = min(col, min(min(n0, n1), min(n2, n3))), hi = max(col, max(max(n0, n1), max(n2, n3)));
    float3 amount = sqrt(clamp(lo / max(hi, float3(1e-3)), float3(0.0), float3(1.0))) * 0.55;   // adaptive: strong in soft detail, none across hard edges
    // Use one luma-weighted strength to keep coloured rims out of fine ink strokes.
    float strength = dot(amount, float3(.23,.69,.08));
    float3 detail = col - .25 * (n0 + n1 + n2 + n3);
    float3 span = hi - lo;
    col = clamp(col + strength * detail, max(lo - .045 * span, 0.0), hi + .045 * span);
    float3 bl = bloom.sample(smp, uv).xyz;
    col += bl * mix(0.085 + 0.02 * u.kick, 0.018, dry);
    col *= 1.0 - mix(0.55, 0.30, dry) * r2;
    col = inkPrint(max(col, float3(0.0)), int(INKS[clamp(int(u.scene + 0.5), 0, 193)]));
    float grey = dot(col, float3(0.2627, 0.6780, 0.0593));
    col *= pow(max(grey, 1e-4) / 0.20, mix(0.12, 0.22, dry));                // a harder paper: real blacks, real whites
    // Scene cuts: the new sheet is rolled on over the last frame of the old one. A ragged edge with one black line of ink
    // travels across in three quarters of a second, the other way every second cut.
    if (cut.x >= 0.0 && u.st < 0.75) {
        float run = u.st / 0.75;
        run = run * run * (3.0 - 2.0 * run) * 1.24 - 0.12;
        float along = (cut.y > 0.5 ? 1.0 - in.uv.x : in.uv.x) * 0.86 + in.uv.y * 0.14;
        float at = along + 0.11 * (vnoise2(in.uv * float2(7.0, 19.0)) - 0.5) + 0.035 * (vnoise2(in.uv * float2(90.0, 160.0)) - 0.5);
        if (at > run) {                                                     // not rolled yet: the old print
            float pdry = (cut.x > 50.5 && cut.x < 131.5) || cut.x > 132.5 ? 1.0 : 0.0;
            float2 q = in.uv - 0.5;
            col = before.sample(smp, in.uv).xyz * (1.0 - mix(0.55, 0.30, pdry) * dot(q, q));
            col = inkPrint(max(col, float3(0.0)), int(INKS[clamp(int(cut.x + 0.5), 0, 193)]));
            col *= pow(max(dot(col, float3(0.2627, 0.6780, 0.0593)), 1e-4) / 0.20, mix(0.12, 0.22, pdry));
            col *= 1.0 - 0.30 * smoothstep(0.09, 0.0, at - run);            // the roller's shadow runs ahead of it
        }
        col *= smoothstep(0.004, 0.012, abs(at - run));
    }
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
            col = float3(0.018);                                        // plate, so it reads on any scene
            float on = glyphBit(uint(title[int(i)]), float2(gmod(tp.x, 6.0), tp.y));
            float3 tc = float3(0.93, 0.91, 0.86);
            col = mix(col, tc, on * 0.95);
        }
        if (i == floor(max(shown, 0.0)) && shown < n && gmod(tp.x, 6.0) < 5.0) col = float3(1.0);
    }
    float noise = hash21(in.uv * u.res + fract(floor(u.time * 24.0) * 7.13) * 311.0) - 0.5;
    if (u.edr < 0.5) return float4(saturate(col + noise * mix(0.020, 0.042, dry) * smoothstep(float3(0.0),float3(.09),col)), 1.0);
    // Half-float EDR needs less dither. Roll it off at black, then bound
    // in display primaries before encoding P3 as extended linear sRGB.
    col += noise * 0.004 * smoothstep(float3(0.0), float3(0.08), col);
    col = min(float3(peak), pow(max(col, float3(0.0)), float3(2.2)));                          // extended linear, 1 = SDR white
    return float4(mix(col, wideGamut(col), smoothstep(1.0, 1.25, peak)), 1.0);
}
