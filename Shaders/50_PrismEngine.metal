// 5. PRISM ENGINE - a morphing cut gem traced once per wavelength, so every
// facet splits the raster-bar room into real spectra.
// The gem is convex: 13 pairs of parallel planes. Rays are cut against them exactly, no marching.
constant float3 GEM_N[13] = {
    float3(0.0, 0.850651, 0.525731), float3(0.0, 0.850651, -0.525731), float3(0.525731, 0.0, 0.850651),
    float3(-0.525731, 0.0, 0.850651), float3(0.850651, 0.525731, 0.0), float3(0.850651, -0.525731, 0.0),
    float3(0.57735, 0.57735, 0.57735), float3(-0.57735, 0.57735, 0.57735), float3(0.57735, -0.57735, 0.57735), float3(0.57735, 0.57735, -0.57735),
    float3(1.0, 0.0, 0.0), float3(0.0, 1.0, 0.0), float3(0.0, 0.0, 1.0)
};
struct Gem { float2x2 a, b, ai, bi; float o1, o2, cube; };

static float3 gemTurn(float3 p, thread const Gem& g) { p.xz = g.a * p.xz; p.xy = g.b * p.xy; return p; }      // world -> gem
static float3 gemBack(float3 p, thread const Gem& g) { p.xy = g.bi * p.xy; p.xz = g.ai * p.xz; return p; }
static float gemOff(int i, thread const Gem& g) { return i < 6 ? g.o1 : (i < 10 ? g.o2 : g.cube); }

// All in gem space. Entry: distance or -1, outward normal in n. Exit from inside: distance, outward normal.
static float gemEnter(float3 p, float3 d, thread const Gem& g, thread float3& n) {
    float tn = -1e9, tf = 1e9;
    for (int i = 0; i < 13; i++) {
        float dn = dot(d, GEM_N[i]), pn = dot(p, GEM_N[i]), s = dn < 0.0 ? -1.0 : 1.0, k = 1.0 / max(abs(dn), 1e-6), o = gemOff(i, g);
        float a = (-o - pn * s) * k;
        if (a > tn) { tn = a; n = -s * GEM_N[i]; }
        tf = min(tf, (o - pn * s) * k);
    }
    return tn < tf && tn > 0.0 ? tn : -1.0;
}
static float gemLeave(float3 p, float3 d, thread const Gem& g, thread float3& n) {
    float tf = 1e9;
    for (int i = 0; i < 13; i++) {
        float dn = dot(d, GEM_N[i]), pn = dot(p, GEM_N[i]), s = dn < 0.0 ? -1.0 : 1.0;
        float b = (gemOff(i, g) - pn * s) / max(abs(dn), 1e-6);
        if (b < tf) { tf = b; n = s * GEM_N[i]; }
    }
    return max(tf, 0.0);
}
static float gemEdge(float3 p, thread const Gem& g) {                     // distance to the second nearest face
    float a = -9.0, b = -9.0;
    for (int i = 0; i < 13; i++) {
        float d = abs(dot(p, GEM_N[i])) - gemOff(i, g);
        if (d > a) { b = a; a = d; } else b = max(b, d);
    }
    return -b;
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

// ---- light that leaves the gem has to land somewhere: a floor, lit by one spotlight through
// GPU photon mapping. Gem shadow, caustics and spectra on it are all the same photons.
constant float FLOOR_Y = -1.72;
constant float MAP_R = 3.6;                                              // half size of the photon map
constant float SPOT_R = 1.9;
constant float3 LAMP = float3(0.49236, 0.64007, -0.59083);
constant float3 SPEC_AVG = float3(0.31273, 0.33333, 0.31627);                    // mean of specRGB over the spectrum

static Gem gemNow(constant U& u) {
    Gem g;
    g.a = rot2(u.time * 0.37); g.b = rot2(u.time * 0.29);
    g.ai = rot2(-u.time * 0.37); g.bi = rot2(-u.time * 0.29);
    float m = u.time * 0.42;
    g.o1 = 1.16 + 0.12 * sin(m) + 0.05 * u.kick;
    g.o2 = 1.16 + 0.16 * sin(m * 0.8 + 2.0);
    g.cube = 1.18 + 0.20 * sin(m * 0.63 + 4.0);
    return g;
}
kernel void prism_photons(constant U& u [[buffer(0)]], device atomic_uint* acc [[buffer(2)]], uint id [[thread_position_in_grid]]) {
    const uint RES = 512u;
    float2 s = float2(float(id & 1023u), float(id >> 10u));
    float n = gmod(u.frame, 1021.0);
    float r1 = hash21(s + n * 0.617), r2 = hash21(s.yx + n * 1.313 + 17.0), x = hash21(s + n * 0.271 + 53.0), r4 = hash21(s + n * 0.839 + 7.0);
    Gem g = gemNow(u);
    float3 t1 = normalize(cross(LAMP, float3(0, 1, 0))), t2 = cross(LAMP, t1);
    float rr = SPOT_R * sqrt(r1), th = r2 * TAU;
    float3 q = LAMP * 5.0 + (t1 * cos(th) + t2 * sin(th)) * rr, d = -LAMP;
    q = gemTurn(q, g); d = gemTurn(d, g);
    float3 nr;
    float t = gemEnter(q, d, g, nr);
    if (t > 0.0) {
        q += d * t;
        float ior = 1.42 + 0.20 * x, ci = clamp(-dot(nr, d), 0.0, 1.0);
        if (r4 < 0.05 + 0.95 * pow(1.0 - ci, 5.0)) d = reflect(d, nr);       // Fresnel by roulette
        else {
            d = refract(d, nr, 1.0 / ior);
            bool out = false;
            for (int k = 0; k < 8; k++) {
                q += d * gemLeave(q, d, g, nr);
                float3 o = refract(d, -nr, ior);
                float c2 = clamp(dot(d, nr), 0.0, 1.0);
                if (dot(o, o) > 0.01 && fract(r4 * 97.0 + float(k) * 0.618) > 0.05 + 0.95 * pow(1.0 - c2, 5.0)) { d = o; out = true; break; }
                d = reflect(d, nr);
                q -= nr * 1e-4;
            }
            if (!out) return;
        }
    }
    q = gemBack(q, g); d = gemBack(d, g);
    if (d.y > -0.02) return;
    float3 p = q + d * ((FLOOR_Y - q.y) / d.y);
    float2 c = (p.xz / MAP_R * 0.5 + 0.5) * float(RES);
    if (c.x < 0.0 || c.y < 0.0 || c.x >= float(RES) || c.y >= float(RES)) return;
    uint at = (uint(c.y) * RES + uint(c.x)) * 3u;
    float3 w = specRGB(x) / SPEC_AVG * 64.0;
    atomic_fetch_add_explicit(&acc[at], uint(w.x), memory_order_relaxed);
    atomic_fetch_add_explicit(&acc[at + 1u], uint(w.y), memory_order_relaxed);
    atomic_fetch_add_explicit(&acc[at + 2u], uint(w.z), memory_order_relaxed);
}
// Photon counts to irradiance (open floor = 1), averaged over about a tenth of a second.
kernel void prism_resolve(constant U& u [[buffer(0)]], device atomic_uint* acc [[buffer(2)]], texture2d<float, access::read> old [[texture(0)]],
                          texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) {
    uint at = (g.y * 512u + g.x) * 3u;
    float3 n = float3(float(atomic_exchange_explicit(&acc[at], 0u, memory_order_relaxed)), float(atomic_exchange_explicit(&acc[at + 1u], 0u, memory_order_relaxed)),
                      float(atomic_exchange_explicit(&acc[at + 2u], 0u, memory_order_relaxed)));
    float cell = 2.0 * MAP_R / 512.0;
    float expect = 1048576.0 * cell * cell * LAMP.y / (PI * SPOT_R * SPOT_R) * 64.0;
    n /= expect;
    if (u.frame > 0.5) n = mix(old.read(g).xyz, n, 0.16);
    dst.write(float4(min(n, float3(60.0)), 1.0), g);
}
static float3 floorLight(float2 p, texture2d<float> map) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 uv = p / MAP_R * 0.5 + 0.5, o = float2(0.8 / 512.0, 0.0);
    float edge = smoothstep(0.5, 0.47, max(abs(uv.x - 0.5), abs(uv.y - 0.5)));
    float3 s = map.sample(smp, uv).xyz * 0.36;
    s += (map.sample(smp, uv + o.xy).xyz + map.sample(smp, uv - o.xy).xyz + map.sample(smp, uv + o.yx).xyz + map.sample(smp, uv - o.yx).xyz) * 0.16;
    return s * edge;
}
// Radiance along any ray that has left the gem: the bar room above, the photon-lit floor below.
static float3 prismRoom(float3 ro, float3 rd, constant U& u, texture2d<float> map) {
    if (rd.y > -0.01) return float3(prismEnv(rd, u));
    float t = (FLOOR_Y - ro.y) / rd.y;
    float3 p = ro + rd * t;
    float fade = exp(-dot(p.xz, p.xz) * 0.018);
    float3 l = floorLight(p.xz, map) * (0.17 + 0.12 * u.kick);
    float gloss = 0.04 + 0.5 * pow(1.0 - min(-rd.y, 1.0), 5.0);
    return (l + 0.006) * fade + prismEnv(float3(rd.x, -rd.y, rd.z), u) * gloss * 0.6;
}

fragment float4 fs_prism(VOut in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> photons [[texture(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.18 + u.mouse.x * 2.0;
    float3 ro = float3(sin(a) * 4.3, max(0.75 + 0.55 * sin(u.time * 0.27) + u.mouse.y * 2.0, -1.4), cos(a) * 4.3);
    float3 rd = camRay(uv, ro, float3(0.0, -0.30, 0.0), 0.15 * sin(u.time * 0.2), 1.9);
    Gem g = gemNow(u);
    float3 back = rd.y > -0.01 ? float3(prismEnv(rd, u)) * float3(0.30, 0.34, 0.50) * 0.55 : prismRoom(ro, rd, u, photons);
    float b = dot(ro, rd);
    float3 gp = gemTurn(ro, g), gd = gemTurn(rd, g), gn = float3(0.0);
    float t = gemEnter(gp, gd, g, gn);
    if (t < 0.0) {
        float halo = exp(-max(length(ro + rd * max(-b, 0.0)) - 1.2, 0.0) * 3.5);
        return float4(back + halo * neon(atan2(uv.y, uv.x) / TAU + u.time * 0.05) * 0.10 * (0.6 + u.kick), 1.0);
    }
    float3 p = ro + rd * t, n = gemBack(gn, g);
    gp += gd * t;
    float fr = 0.05 + 0.95 * pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 5.0);
    float3 col = prismRoom(p, reflect(rd, n), u, photons) * fr * 1.2;
    const int NW = 11;
    float jit = hash21(in.uv * u.res + fract(u.time) * 61.0);
    for (int w = 0; w < NW; w++) {
        float x = (float(w) + 0.25 + 0.5 * jit) / float(NW);
        float ior = 1.42 + 0.20 * x;                                    // exaggerated flint glass
        float3 d = refract(gd, gn, 1.0 / ior), q = gp, m2 = gn, sp = specRGB(x), sn = sp / max(sp.x + sp.y + sp.z, 1e-3);
        float e = 0.0, amp = 1.0 - fr;
        for (int bounce = 0; bounce < 6; bounce++) {
            q += d * gemLeave(q, d, g, m2);
            float3 o = refract(d, -m2, ior);
            if (dot(o, o) > 0.01) {
                float ci = clamp(dot(d, m2), 0.0, 1.0);
                float f2 = 0.05 + 0.95 * pow(1.0 - ci, 5.0);
                e += amp * (1.0 - f2) * dot(prismRoom(gemBack(q, g), gemBack(o, g), u, photons), sn);
                amp *= f2;
            }
            if (amp < 0.03) break;
            d = reflect(d, m2);
            q -= m2 * 1e-4;
            amp *= 0.96;
        }
        col += sp / SPEC_AVG * e * 0.92 / float(NW);
    }
    // glowing cut lines
    float edge = smoothstep(0.012, 0.004, gemEdge(gp, g));
    col += edge * float3(0.35, 0.5, 0.9) * (0.25 + 0.8 * u.lead);
    return float4(col, 1.0);
}
