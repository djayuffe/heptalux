// 5. PRISM ENGINE - a morphing cut gem traced once per wavelength, so every
// facet splits the raster-bar room into real spectra.
constant float3 GDF_D[6] = {
    float3(0.0, 0.850651, 0.525731), float3(0.0, 0.850651, -0.525731), float3(0.525731, 0.0, 0.850651),
    float3(-0.525731, 0.0, 0.850651), float3(0.850651, 0.525731, 0.0), float3(0.850651, -0.525731, 0.0)
};
struct Gem { float2x2 a, b; float o1, o2, cube; };

static float3 gemTurn(float3 p, thread const Gem& g) { p.xz = g.a * p.xz; p.xy = g.b * p.xy; return p; }
static float gemMap(float3 q, thread const Gem& g) {
    float3 p = gemTurn(q, g);
    float d = -10.0;
    for (int i = 0; i < 6; i++) d = max(d, abs(dot(p, GDF_D[i])));       // dodecahedron
    float3 a = abs(p);
    float o = (a.x + a.y + a.z) * 0.57735;                              // octahedron
    float c = max(a.x, max(a.y, a.z));                                  // cube
    return max(max(d - g.o1, o - g.o2), c - g.cube);
}
static float3 gemNormal(float3 p, thread const Gem& g) {
    float2 e = float2(0.002, -0.002);
    return normalize(e.xyy * gemMap(p + e.xyy, g) + e.yyx * gemMap(p + e.yyx, g) +
                     e.yxy * gemMap(p + e.yxy, g) + e.xxx * gemMap(p + e.xxx, g));
}

// Colour-neutral bars, so any colour on screen comes from dispersion.
static float prismEnv(float3 d, constant U& u) {
    float y = asin(clamp(d.y, -1.0, 1.0)), x = atan2(d.x, d.z);
    float c = 0.004;
    for (int i = 0; i < 5; i++) {
        float f = float(i);
        float m = abs(y - 0.62 * sin(u.time * 0.6 + f * 0.55)) / 0.032;
        c += smoothstep(1.0, 0.2, m) * (0.8 + 1.2 * u.kick + 0.5 * u.arp) * (0.55 + 0.45 * cos(x * 2.0 + f + u.time * 0.4));
    }
    float v = abs(fract(x * 9.0 / TAU + u.time * 0.03) - 0.5);
    c += smoothstep(0.035, 0.012, v) * (0.8 + 1.4 * u.snare) * smoothstep(1.2, 0.3, abs(y));
    c += 5.0 * smoothstep(0.985, 0.995, dot(d, normalize(float3(0.5, 0.65, -0.6))));
    return c;
}
static float3 specRGB(float x) {                                        // x 0 = red .. 1 = violet
    float3 c = clamp(1.0 - abs(float3(x - 0.17, x - 0.48, x - 0.80)) * 3.0, float3(0.0), float3(1.0));
    c.x += 0.25 * smoothstep(0.85, 1.0, x);
    return c * c * (3.0 - 2.0 * c);
}

fragment float4 fs_prism(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.18 + u.mouse.x * 2.0;
    float3 ro = float3(sin(a) * 3.9, 0.6 * sin(u.time * 0.27) + u.mouse.y * 2.0, cos(a) * 3.9);
    float3 rd = camRay(uv, ro, float3(0.0), 0.15 * sin(u.time * 0.2), 1.9);
    Gem g;
    g.a = rot2(u.time * 0.37); g.b = rot2(u.time * 0.29);
    float m = u.time * 0.42;
    g.o1 = 1.16 + 0.12 * sin(m) + 0.05 * u.kick;
    g.o2 = 1.16 + 0.16 * sin(m * 0.8 + 2.0);
    g.cube = 1.18 + 0.20 * sin(m * 0.63 + 4.0);
    float3 back = float3(prismEnv(rd, u)) * float3(0.30, 0.34, 0.50) * 0.55;
    // bounding sphere, then march
    float b = dot(ro, rd), disc = b * b - dot(ro, ro) + 2.25;
    float t = -1.0;
    if (disc > 0.0) {
        t = -b - sqrt(disc);
        float end = -b + sqrt(disc);
        bool ok = false;
        for (int i = 0; i < 70 && t < end; i++) {
            float d = gemMap(ro + rd * t, g);
            if (d < 0.0007) { ok = true; break; }
            t += d;
        }
        if (!ok) t = -1.0;
    }
    if (t < 0.0) {
        float halo = exp(-max(length(ro + rd * max(-b, 0.0)) - 1.2, 0.0) * 3.5);
        return float4(back + halo * neon(atan2(uv.y, uv.x) / TAU + u.time * 0.05) * 0.10 * (0.6 + u.kick), 1.0);
    }
    float3 p = ro + rd * t, n = gemNormal(p, g);
    float fr = 0.05 + 0.95 * pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 5.0);
    float3 col = float3(prismEnv(reflect(rd, n), u)) * fr * 1.2;
    const int NW = 11;
    float jit = hash21(in.uv * u.res + fract(u.time) * 61.0);
    for (int w = 0; w < NW; w++) {
        float x = (float(w) + 0.25 + 0.5 * jit) / float(NW);
        float ior = 1.42 + 0.20 * x;                                    // exaggerated flint glass
        float3 d = refract(rd, n, 1.0 / ior), q = p - n * 0.004;
        float e = 0.0, amp = 1.0 - fr;
        for (int bounce = 0; bounce < 5; bounce++) {
            float s = 0.0;
            for (int i = 0; i < 26; i++) {
                float h = -gemMap(q + d * s, g);
                if (h < 0.0008) break;
                s += h;
            }
            q += d * s;
            float3 m2 = -gemNormal(q, g);
            float3 o = refract(d, m2, ior);
            if (dot(o, o) > 0.01) {
                float ci = clamp(-dot(d, m2), 0.0, 1.0);
                float f2 = 0.05 + 0.95 * pow(1.0 - ci, 5.0);
                e += amp * (1.0 - f2) * prismEnv(o, u);
                amp *= f2;
            }
            if (amp < 0.03) break;
            d = reflect(d, m2);
            q += m2 * 0.004;
            amp *= 0.96;
        }
        col += specRGB(x) * e * 2.9 / float(NW);
    }
    // glowing cut lines
    float3 n2 = gemNormal(p + 0.018 * normalize(cross(n, float3(0.3, 1.0, 0.2))), g);
    float3 n3 = gemNormal(p - 0.018 * normalize(cross(n, float3(0.3, 1.0, 0.2))), g);
    float edge = smoothstep(0.02, 0.2, 2.0 - dot(n, n2) - dot(n, n3));
    col += edge * float3(0.35, 0.5, 0.9) * (0.25 + 0.8 * u.lead);
    return float4(col, 1.0);
}
