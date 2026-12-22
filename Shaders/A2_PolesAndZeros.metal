// 17. POLES AND ZEROS - the phase portrait of a rational function whose four zeros and four
// poles dance. Hue is the argument, relief is the logarithm of the modulus.
fragment float4 fs_poles(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 p = centred(in.uv, u.res) * (1.35 + 0.25 * sin(u.time * 0.19)) + u.mouse * 0.6;
    p = rot2(u.time * 0.06) * p;
    // a gentle conformal bend first: z + k z^3
    p += 0.10 * sin(u.time * 0.23) * cmul(p, cmul(p, p));
    float arg = 0.0, lg = 0.0, near = 9.0, npole = 9.0;
    float2 dv = float2(0.0);                                                 // w'/w
    for (int i = 0; i < 4; i++) {
        float f = float(i), a = f * TAU / 4.0;
        float r1 = 0.75 + 0.35 * sin(u.time * 0.41 + f * 1.9), r2 = 0.85 + 0.40 * cos(u.time * 0.37 + f * 2.6);
        float2 z0 = r1 * float2(cos(a + u.time * 0.31), sin(a + u.time * 0.31) * 0.8);
        float2 z1 = r2 * float2(cos(a + 0.8 - u.time * 0.27) * 1.35, sin(a + 0.8 - u.time * 0.27) * 0.75);
        float2 d0 = p - z0, d1 = p - z1;
        float l0 = dot(d0, d0) + 1e-6, l1 = dot(d1, d1) + 1e-6;
        arg += atan2(d0.y, d0.x) - atan2(d1.y, d1.x);
        lg += 0.5 * log(l0 / l1);
        dv += float2(d0.x, -d0.y) / l0 - float2(d1.x, -d1.y) / l1;
        near = min(near, l0); npole = min(npole, l1);
    }
    float px = 2.7 / u.res.y, g = length(dv);
    float m = lg / log(2.0) * 1.5 - u.beat * 0.25;                          // rings pour from poles into zeros
    float h = arg / TAU + u.time * 0.03;
    float3 c = neon(h) * neon(h);
    float fm = fract(m), fa = fract(arg / TAU * 12.0);
    float wm = g * px * 2.2 + 1e-4, wa = g * px * 12.0 / TAU + 1e-4;
    float level = smoothstep(0.0, wm * 1.5, fm) * smoothstep(1.0, 1.0 - wm, fm);
    float ray = smoothstep(wa * 1.6, 0.0, min(fa, 1.0 - fa));
    float ring = smoothstep(wm * 1.8, 0.0, min(fm, 1.0 - fm));
    // relief light: each band is a ramp, each sector a rib
    float2 gd = float2(dv.x, -dv.y) / max(g, 1e-4);
    float2 l = float2(cos(u.time * 0.5), sin(u.time * 0.5));
    float lit = 0.5 + 0.5 * dot(gd, l), lit2 = 0.5 + 0.5 * dot(float2(-gd.y, gd.x), l) * sin(fa * TAU);
    float4 ev = ago(hist, abs(lg) * 0.22);
    float3 col = c * (0.05 + 0.50 * fm * fm) * (0.35 + 0.65 * lit) * level;
    col *= 0.55 + 0.75 * lit2;
    col += pow(lit * fm, 14.0) * 0.8;
    col += (c + 0.12) * ring * (0.18 + 1.8 * ev.x);
    col += (c + 0.20) * ray * (0.05 + 0.9 * ev.y + 0.35 * u.arp);
    float fade = smoothstep(1.2, 0.35, wm);                                 // rings finer than a pixel melt away
    col = mix(c * 0.22, col, fade);
    col += float3(0.8, 0.9, 1.4) * 0.0022 / (npole + 0.0016) * (0.4 + 2.2 * u.kick);
    col += float3(1.4, 0.7, 0.2) * 0.0012 / (near + 0.0012) * (0.4 + 1.8 * u.snare);
    return float4(col, 1.0);
}
