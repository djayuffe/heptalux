// 13. BIOLUME - a jelly animal cut from minimal surfaces. The shell drifts between gyroid,
// Schwarz P and diamond; light is born in its core on every beat and soaks out through the flesh.
static float bioField(float3 q, float m) {
    float3 s = sin(q), c = cos(q);
    float g = dot(s, c.yzx);                                                 // gyroid
    float p = (c.x + c.y + c.z) * 0.9;                                       // Schwarz P
    float d = (s.x * s.y * s.z + s.x * c.y * c.z + c.x * s.y * c.z + c.x * c.y * s.z) * 1.25;   // diamond
    float k = gmod(m, 3.0), f = smoothstep(0.35, 1.0, fract(k));
    return k < 1.0 ? mix(g, p, f) : (k < 2.0 ? mix(p, d, f) : mix(d, g, f));
}
static float bioMap(float3 p, constant U& u) {
    float r = length(p);
    if (r > 2.45) return r - 2.3;
    float pulse = 0.10 * sin(r * 3.0 - u.time * 2.2) + 0.09 * u.kick;
    float3 q = p;
    q.xz = rot2(p.y * 0.35 + u.time * 0.10) * q.xz;
    float f = bioField(q * 5.4 + float3(0.0, u.time * 0.5, 0.0), u.time * 0.085);
    float shell = (abs(f) - 0.30 - 0.12 * sin(u.time * 0.6 + p.y * 2.0)) / 9.6;
    float body = r - 1.75 - pulse - 0.12 * sin(p.x * 3.0 + u.time) * sin(p.y * 2.6 - u.time * 0.8);
    float k = 0.10, h = clamp(0.5 - 0.5 * (body - shell) / k, 0.0, 1.0);     // smooth intersection
    return mix(body, shell, h) + k * h * (1.0 - h);
}
// Light inside the animal: the diffusion equation on a 64^3 grid. Flesh scatters and absorbs, the
// canals between the walls let light pass. x = lamp in the core, y = sky light from outside.
constant float BIO_R = 2.3;
kernel void bio_medium(constant U& u [[buffer(0)]], texture3d<float, access::write> dst [[texture(0)]], uint3 g [[thread_position_in_grid]]) {
    float3 p = ((float3(g) + 0.5) / float(dst.get_width()) * 2.0 - 1.0) * BIO_R;
    float open = smoothstep(-0.045, 0.045, bioMap(p, u)), r = length(p);
    dst.write(float4(mix(0.16, 1.0, open), mix(0.020, 0.0008, open), exp(-r * r * 26.0), r), g);
}
kernel void bio_light(constant U& u [[buffer(0)]], texture3d<float, access::read> src [[texture(0)]], texture3d<float, access::write> dst [[texture(1)]],
                      texture3d<float, access::read> med [[texture(2)]], uint3 g [[thread_position_in_grid]]) {
    float4 m = med.read(g);
    if (m.w > 2.0) {                                                        // outside: dark for the lamp, lit by the sky
        float3 p = (float3(g) + 0.5) / float(dst.get_width()) * 2.0 - 1.0;
        dst.write(float4(0.0, 0.10 + 0.90 * max(dot(normalize(p), normalize(float3(0.4, 0.9, 0.2))), 0.0), 0.0, 1.0), g);
        return;
    }
    if (u.frame < 0.5) { dst.write(float4(0.0), g); return; }
    float2 s = float2(m.z, 0.0);
    float w = m.y;
    for (int i = 0; i < 6; i++) {                                           // |p| < 2.0 keeps every neighbour inside the grid
        uint3 n = g;
        if (i == 0) n.x -= 1u; if (i == 1) n.x += 1u; if (i == 2) n.y -= 1u; if (i == 3) n.y += 1u; if (i == 4) n.z -= 1u; if (i == 5) n.z += 1u;
        float d = med.read(n).x, k = 2.0 * d * m.x / (d + m.x);               // flux through the shared face
        s += k * src.read(n).xy; w += k;
    }
    dst.write(float4(s / w, 0.0, 1.0), g);
}
fragment float4 fs_biolume(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture3d<float> light [[texture(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.17 + u.mouse.x * 2.0;
    float3 ro = float3(sin(a) * 4.7, 0.9 * sin(u.time * 0.23) + u.mouse.y * 2.0, cos(a) * 4.7);
    float3 rd = camRay(uv, ro, float3(0.0), 0.15 * sin(u.time * 0.19), 1.75);
    float3 cA = neon(0.40 + 0.04 * u.chord), cB = neon(0.08 + 0.03 * u.chord);
    // deep water with drifting plankton
    float3 col = mix(float3(0.001, 0.004, 0.012), float3(0.004, 0.030, 0.050), smoothstep(-0.7, 0.9, rd.y));
    col += cA * 0.020 * pow(max(rd.y, 0.0), 2.0) * (0.6 + 0.4 * sin(atan2(rd.x, rd.z) * 14.0 + u.time * 0.5));
    for (int i = 0; i < 3; i++) {
        float s = 7.0 + 6.0 * float(i);
        float2 q = uv * s + float2(u.time * 0.12 * float(i + 1), -u.time * 0.20) + 0.4 * sin(uv.yx * 3.0 + u.time * 0.4);
        float2 id = floor(q);
        float h = hash21(id + float(i) * 51.0);
        if (h > 0.80) {
            float2 o = float2(hash11(h * 71.0), hash11(h * 37.0)) - 0.5;
            float tw = 0.3 + 0.7 * pow(0.5 + 0.5 * sin(u.time * 1.6 + h * 300.0), 4.0) + 1.5 * u.hat * step(0.95, h);
            col += mix(cA, cB, hash11(h * 13.0)) * smoothstep(0.12, 0.0, length(fract(q) - 0.5 - o * 0.6)) * tw * 0.35 / float(i + 1);
        }
    }
    float b = dot(ro, rd), c = dot(ro, ro) - 4.6, disc = b * b - c;
    float core = exp(-max(length(ro - rd * b) - 0.2, 0.0) * 1.5);
    float3 halo = (cA * cA * 0.06 + cB * 0.03) * core * (0.3 + 1.2 * u.kick);
    if (disc < 0.0) return float4(col + halo, 1.0);
    disc = sqrt(disc);
    float t = max(-b - disc, 0.0), end = -b + disc;
    bool hit = false;
    float3 glow = float3(0.0);
    for (int i = 0; i < 90 && t < end; i++) {
        float3 p = ro + rd * t;
        float d = bioMap(p, u);
        float r = length(p);
        float w = ago(hist, r * 0.32).x;                                     // the beat expands from the core
        glow += mix(cB, cA, smoothstep(0.3, 1.7, r)) * (0.05 + 1.1 * w) * exp(-r * 1.9) * smoothstep(2.0, 1.2, r) * max(d, 0.004) * 2.6;
        if (d < 0.0012) { hit = true; break; }
        t += d * 0.80;
    }
    if (hit) {
        float3 p = ro + rd * t;
        float2 e = float2(0.002, -0.002);
        float3 n = normalize(e.xyy * bioMap(p + e.xyy, u) + e.yyx * bioMap(p + e.yyx, u) + e.yxy * bioMap(p + e.yxy, u) + e.xxx * bioMap(p + e.xxx, u));
        float r = length(p);
        float3 sun = normalize(float3(0.4, 0.9, 0.2));
        constexpr sampler smp(filter::linear, address::clamp_to_edge);
        float2 fl = light.sample(smp, p / BIO_R * 0.5 + 0.5).xy;              // light that has soaked through to this point
        float w = ago(hist, r * 0.32).x, w2 = ago(hist, r * 0.32).z;
        float rim = pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 3.0);
        float3 film = 0.5 + 0.5 * cos(TAU * (rim * 1.2 + r * 0.7 + u.time * 0.08) + float3(0.0, 2.0, 4.0));
        float3 flesh = mix(cB, cA, smoothstep(0.5, 1.7, r));
        float3 s = flesh * flesh * (0.03 + 0.50 * fl.y);
        s += flesh * min(fl.x * 3.2, 1.6) * (0.12 + 1.7 * w + 0.5 * w2);
        s += film * rim * 0.55;
        s += pow(max(dot(n, normalize(sun - rd)), 0.0), 90.0) * 1.3;
        float spot = smoothstep(0.80, 0.95, sin(p.x * 17.0) * sin(p.y * 17.0 + 1.0) * sin(p.z * 17.0 + 2.0));
        s += spot * neon(0.45 + r * 0.2) * (0.3 + 2.0 * ago(hist, abs(p.y) * 0.25 + 0.05).w);
        col = s;
    }
    return float4(col + glow + halo * 0.5, 1.0);
}
