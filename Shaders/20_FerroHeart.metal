// 2. FERRO HEART - ferrofluid whose spikes sit on a spherical Fibonacci lattice
// (inverse mapping after Keinert et al. 2015) and follow three orbiting magnets.
static float fibNearest(float3 p, float n, thread float3& qOut) {
    const float PHI = 1.61803399, S5 = 2.23606798;
    float phi = min(atan2(p.y, p.x), PI), ct = p.z;
    float k = max(2.0, floor(log(n * PI * S5 * max(1.0 - ct * ct, 1e-6)) / log(PHI * PHI)));
    float Fk = pow(PHI, k) / S5;
    float2 F = float2(round(Fk), round(Fk * PHI));
    float2 ka = 2.0 * F / n;
    float2 kb = TAU * (fract((F + 1.0) * PHI) - (PHI - 1.0));
    float det = ka.y * kb.x - ka.x * kb.y;
    float2 rhs = float2(phi, ct - (1.0 - 1.0 / n));
    float2 c = floor(float2(ka.y * rhs.x + kb.y * rhs.y, -ka.x * rhs.x - kb.x * rhs.y) / det);
    float best = 8.0;
    for (int s = 0; s < 4; s++) {
        float2 o = float2(float(s & 1), float(s >> 1));
        float i = dot(F, o + c);
        float z = 1.0 - (2.0 * i + 1.0) / n;
        z = clamp(z, -1.0, 1.0) * 2.0 - z;
        i = floor(n * 0.5 - z * n * 0.5);
        float ph = TAU * fract(i * PHI);
        z = 1.0 - (2.0 * i + 1.0) / n;
        float st = sqrt(max(1.0 - z * z, 0.0));
        float3 q = float3(cos(ph) * st, sin(ph) * st, z);
        float d = dot(q - p, q - p);
        if (d < best) { best = d; qOut = q; }
    }
    return sqrt(best);
}

static float3 magnet(int i, float t) {
    float f = float(i);
    return normalize(float3(sin(t * (0.7 + 0.13 * f) + f * 2.1), sin(t * (0.53 + 0.11 * f) + f * 4.0) * 0.8, cos(t * (0.61 - 0.07 * f) + f * 1.3)));
}

static float ferroMap(float3 p, constant U& u) {
    float r = length(p);
    float d = r - 1.15;
    if (d < 0.95) {
        float3 n = p / max(r, 1e-4);
        float3 q = n;
        float a = fibNearest(n, 260.0, q);
        float field = 0.0;
        for (int i = 0; i < 3; i++) {
            float m = dot(q, magnet(i, u.time));
            field += smoothstep(0.25, 1.0, m);
        }
        float hgt = 0.07 + (0.58 + 0.36 * u.kick) * min(field, 1.25);
        float cone = max(1.0 - a / 0.135, 0.0);
        cone = cone * cone * (1.6 - 0.6 * cone);
        float swell = 0.10 * field + 0.05 * u.bass + 0.04 * sin(3.0 * n.y + u.time * 2.0);
        d = (r - 1.0 - swell - hgt * cone) * 0.42;
    }
    // droplets torn off the surface, blended back in
    for (int i = 0; i < 3; i++) {
        float f = float(i);
        float3 c = magnet(i, u.time) * (1.95 + 0.35 * sin(u.time * 1.3 + f * 2.0));
        float b = length(p - c) - 0.17 - 0.05 * u.kick;
        float h = clamp(0.5 + 0.5 * (b - d) / 0.28, 0.0, 1.0);
        d = mix(b, d, h) - 0.28 * h * (1.0 - h);
    }
    return d;
}

static float3 ferroNormal(float3 p, constant U& u) {
    float2 e = float2(0.0015, -0.0015);
    return normalize(e.xyy * ferroMap(p + e.xyy, u) + e.yyx * ferroMap(p + e.yyx, u) +
                     e.yxy * ferroMap(p + e.yxy, u) + e.xxx * ferroMap(p + e.xxx, u));
}

// Light stage: neon hoops and a segmented softbox, all analytic in direction.
static float3 ferroEnv(float3 d, constant U& u) {
    float3 c = mix(float3(0.006, 0.004, 0.014), float3(0.03, 0.012, 0.06), smoothstep(-0.3, 0.7, d.y));
    for (int i = 0; i < 3; i++) {
        float f = float(i);
        float3 ax = normalize(float3(sin(u.time * 0.31 + f * 2.1), 0.45 * cos(u.time * 0.27 + f), cos(u.time * 0.23 + f * 2.1)));
        float g = abs(dot(d, ax) - 0.12 * f);
        float3 h = neon(0.92 + f * 0.30 + u.time * 0.02);
        c += h * (0.0035 / (g * g + 0.0012)) * (0.40 + 0.35 * u.kick + 0.9 * u.snare * (i == 1 ? 1.0 : 0.2));
    }
    float az = atan2(d.x, d.z);
    float seg = smoothstep(0.46, 0.40, abs(fract(az * 14.0 / TAU + u.time * 0.05) - 0.5));
    c += float3(1.7, 1.55, 1.4) * smoothstep(0.62, 0.70, d.y) * smoothstep(0.93, 0.86, d.y) * seg;
    return c;
}

static float3 ferroShade(float3 p, float3 rd, constant U& u) {
    float3 n = ferroNormal(p, u);
    float3 r = reflect(rd, n);
    float ndv = clamp(-dot(n, rd), 0.0, 1.0);
    float fr = 0.10 + 0.90 * pow(1.0 - ndv, 4.0);
    // thin oil film: interference shifts with view angle and thickness
    float film = 1.6 + 0.9 * fbm3(p * 2.2 + float3(0.0, u.time * 0.25, 0.0)) + 0.8 * (length(p) - 1.0);
    float3 ir = 0.5 + 0.5 * cos(TAU * film * ndv * float3(1.0, 1.22, 1.45) + 0.6);
    float ao = clamp(ferroMap(p + n * 0.12, u) / 0.06, 0.15, 1.0);
    float3 c = ferroEnv(r, u) * mix(float3(0.35), ir * 1.25, 0.75) * (0.60 + fr) * ao;
    return c + ir * ir * pow(1.0 - ndv, 3.0) * 0.30;
}

static float ferroMarch(float3 ro, float3 rd, int steps, constant U& u) {
    float b = dot(ro, rd), c = dot(ro, ro) - 2.7 * 2.7;
    float h = b * b - c;
    if (h < 0.0) return -1.0;
    h = sqrt(h);
    float t = max(-b - h, 0.0), far = -b + h;
    for (int i = 0; i < steps && t < far; i++) {
        float d = ferroMap(ro + rd * t, u);
        if (d < 0.0008 * (1.0 + t)) return t;
        t += d;
    }
    return -1.0;
}

fragment float4 fs_ferro(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.22 + u.mouse.x * 2.0;
    float3 ro = float3(sin(a) * 4.9, 0.75 + 0.5 * sin(u.time * 0.3) + u.mouse.y * 1.5, cos(a) * 4.9);
    float3 rd = camRay(uv, ro, float3(0.0, -0.25, 0.0), 0.0, 1.9);
    float t = ferroMarch(ro, rd, 110, u);
    if (t > 0.0) return float4(ferroShade(ro + rd * t, rd, u), 1.0);
    float3 col = ferroEnv(rd, u);
    if (rd.y < -0.01) {
        // pool of the same liquid, ringed by the beat
        float tf = (-2.05 - ro.y) / rd.y;
        float3 p = ro + rd * tf;
        float d = length(p.xz);
        float w = sin(d * 7.0 - u.time * 7.0) * 0.012 * exp(-d * 0.18);
        w += (ago(hist, d * 0.16).x - ago(hist, d * 0.16 + 0.05).x) * 0.22 / (1.0 + 0.3 * d);   // one ring per kick
        float3 n = normalize(float3(-p.x / max(d, 0.1) * w, 1.0, -p.z / max(d, 0.1) * w));
        float3 r = reflect(rd, n);
        float fr = 0.25 + 0.75 * pow(1.0 - max(r.y, 0.0), 4.0);
        float t2 = ferroMarch(p, r, 60, u);
        float3 c = t2 > 0.0 ? ferroShade(p + r * t2, r, u) : ferroEnv(r, u);
        float occ = 1.0 - 0.7 * exp(-d * d * 0.35);
        col = mix(col, c * fr * occ, exp(-tf * tf * 0.0016));
    }
    return float4(col, 1.0);
}
