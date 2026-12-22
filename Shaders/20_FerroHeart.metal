// 2. FERRO HEART - ferrofluid in the field of three orbiting dipoles. Where the field normal to the
// surface passes the critical value the surface breaks into spikes: the Rosensweig instability, solved
// on the sphere as a Swift-Hohenberg equation driven by the real dipole field.
static float3 magnet(int i, float t) {
    float f = float(i);
    return normalize(float3(sin(t * (0.7 + 0.13 * f) + f * 2.1), sin(t * (0.53 + 0.11 * f) + f * 4.0) * 0.8, cos(t * (0.61 - 0.07 * f) + f * 1.3)));
}

constant float FERRO_K = 33.0;                                               // critical wave number, 1 / radius
constant float FERRO_E = 0.034;
// Field normal to the unit sphere, 1 = right under a magnet at rest.
static float ferroField(float3 n, constant U& u) {
    float s = 0.0;
    for (int i = 0; i < 3; i++) {
        float3 m = magnet(i, u.time), R = n - m * 3.3;
        float q = dot(R, R);
        s += (3.0 * dot(m, R) * dot(R, n) / q - dot(m, n)) / (q * sqrt(q));
    }
    return s / 0.1644 * (0.80 + 0.55 * u.kick + 0.15 * u.bass);
}
kernel void ferro_a(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                    uint2 g [[thread_position_in_grid]]) {
    float3 n = octaDir(g, float(dst.get_width())), gr;
    if (u.frame < 0.5) { dst.write(float4(0.0), g); return; }
    float h = src.read(g).x;
    dst.write(float4(h, h + orbLaplace(src, n, FERRO_E, 0, gr) / (FERRO_K * FERRO_K), 0.0, 1.0), g);
}
kernel void ferro_b(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                    uint2 g [[thread_position_in_grid]]) {
    float3 n = octaDir(g, float(dst.get_width())), gr;
    float2 c = src.read(g).xy;
    float h = c.x, b = ferroField(n, u);
    float over = clamp(0.9 * (b * b / 0.035 - 1.0), -0.9, 0.55);                // how far beyond the critical field
    float op = c.y + orbLaplace(src, n, FERRO_E, 1, gr) / (FERRO_K * FERRO_K);  // (1 + L)^2 h
    h += 0.05 * (over * h - op + 1.0 * h * h - h * h * h);
    h += orbQuiet(src, n, FERRO_E);
    h += 0.004 * (hash31(n * 311.0 + fract(u.time) * 7.0) - 0.5);             // thermal noise seeds the spikes
    dst.write(float4(clamp(h, -2.5, 2.5), 0.0, 0.0, 1.0), g);
}
static float ferroHeight(texture2d<float> h, float3 n, constant U& u) {
    float b = ferroField(n, u), s = max(orbTap(h, n).x, 0.0) / 1.45;
    return 0.10 * min(b * b, 1.6) + s * s * sqrt(s) * (0.30 + 0.26 * min(abs(b), 1.5)) + 0.02 * s;    // Maxwell stress lifts the whole flank
}
// height and its tangent gradient, so the mirror finish gets exact smooth normals
kernel void ferro_show(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                       uint2 g [[thread_position_in_grid]]) {
    float3 n = octaDir(g, float(dst.get_width())), a, b, gr = float3(0.0);
    orbFrame(n, a, b);
    for (int i = 0; i < 4; i++) {
        float3 d = (i < 2 ? a : b) * ((i & 1) == 0 ? 1.0 : -1.0);
        gr += d * ferroHeight(src, normalize(n + d * 0.009), u);
    }
    dst.write(float4(gr / 0.018, ferroHeight(src, n, u)), g);
}
static float ferroMap(float3 p, constant U& u, texture2d<float> liq) {
    float r = length(p);
    float d = r - 1.15;
    if (d < 0.75) d = (r - 1.0 - orbTap(liq, p / max(r, 1e-4)).w) * 0.27;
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
// The gradient of ferroMap, term by term.
static float3 ferroNormal(float3 p, constant U& u, texture2d<float> liq) {
    float r = length(p);
    float3 n = p / max(r, 1e-4);
    float4 q = orbTap(liq, n);
    float d = r - 1.15 < 0.75 ? (r - 1.0 - q.w) * 0.27 : r - 1.15;
    float3 g = (n - q.xyz / r) * 0.27;
    for (int i = 0; i < 3; i++) {
        float3 w = p - magnet(i, u.time) * (1.95 + 0.35 * sin(u.time * 1.3 + float(i) * 2.0));
        float l = length(w), b = l - 0.17 - 0.05 * u.kick;
        float h = clamp(0.5 + 0.5 * (b - d) / 0.28, 0.0, 1.0);
        d = mix(b, d, h) - 0.28 * h * (1.0 - h);
        g = mix(w / max(l, 1e-4), g, h);
    }
    return normalize(g);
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

static float3 ferroShade(float3 p, float3 rd, constant U& u, texture2d<float> liq) {
    float3 n = ferroNormal(p, u, liq);
    float3 r = reflect(rd, n);
    float ndv = clamp(-dot(n, rd), 0.0, 1.0);
    float fr = 0.10 + 0.90 * pow(1.0 - ndv, 4.0);
    // thin oil film: interference shifts with view angle and thickness
    float film = 1.6 + 0.9 * fbm3(p * 2.2 + float3(0.0, u.time * 0.25, 0.0)) + 0.8 * (length(p) - 1.0);
    float3 ir = 0.5 + 0.5 * cos(TAU * film * ndv * float3(1.0, 1.22, 1.45) + 0.6);
    float ao = clamp(ferroMap(p + n * 0.12, u, liq) / 0.06, 0.15, 1.0);
    float3 c = ferroEnv(r, u) * mix(float3(0.35), ir * 1.25, 0.75) * (0.60 + fr) * ao;
    return c + ir * ir * pow(1.0 - ndv, 3.0) * 0.30;
}

static float ferroMarch(float3 ro, float3 rd, int steps, constant U& u, texture2d<float> liq) {
    float b = dot(ro, rd), c = dot(ro, ro) - 2.7 * 2.7;
    float h = b * b - c;
    if (h < 0.0) return -1.0;
    h = sqrt(h);
    float t = max(-b - h, 0.0), far = -b + h;
    for (int i = 0; i < steps && t < far; i++) {
        float d = ferroMap(ro + rd * t, u, liq);
        if (d < 0.0008 * (1.0 + t)) return t;
        t += d;
    }
    return -1.0;
}

fragment float4 fs_ferro(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float> liq [[texture(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.22 + u.mouse.x * 2.0;
    float3 ro = float3(sin(a) * 4.9, 0.75 + 0.5 * sin(u.time * 0.3) + u.mouse.y * 1.5, cos(a) * 4.9);
    float3 rd = camRay(uv, ro, float3(0.0, -0.25, 0.0), 0.0, 1.9);
    float t = ferroMarch(ro, rd, 150, u, liq);
    if (t > 0.0) return float4(ferroShade(ro + rd * t, rd, u, liq), 1.0);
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
        float t2 = ferroMarch(p, r, 80, u, liq);
        float3 c = t2 > 0.0 ? ferroShade(p + r * t2, r, u, liq) : ferroEnv(r, u);
        float occ = 1.0 - 0.7 * exp(-d * d * 0.35);
        col = mix(col, c * fr * occ, exp(-tf * tf * 0.0016));
    }
    return float4(col, 1.0);
}
