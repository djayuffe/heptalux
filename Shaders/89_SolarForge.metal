// 15. SOLAR FORGE - a boiling star. Loops of plasma stand on its surface, and every kick
// leaves as a shock front through the corona.
static float2 sunNoise(float3 p, float t) {                                  // height, cell rim
    float3 w = p * 2.3 + float3(0.0, 0.0, t * 0.10);
    float3 q = p + 0.28 * float3(vnoise(w), vnoise(w + 7.0), vnoise(w + 13.0));
    float a = 0.5, s = 0.0, e = 0.0;
    float3 x = q * 5.2;
    for (int i = 0; i < 5; i++) {
        float n = vnoise(x + t * 0.13 * float(i + 1));
        s += a * n; e += a * (1.0 - abs(2.0 * n - 1.0));
        x = x * 2.13 + 5.2; a *= 0.52;
    }
    return float2(s, e);
}
static float3 heat(float x) {
    return float3(1.0, 0.36, 0.06) * smoothstep(0.0, 0.45, x) * 0.9 + float3(1.0, 0.75, 0.28) * smoothstep(0.35, 0.85, x) * 1.4 + float3(0.9, 1.1, 1.5) * smoothstep(0.80, 1.25, x) * 2.4;
}
struct Loop { float3 c; float3 ax; float3 up; float r; };
static Loop sunLoop(int i, float t) {                                        // arcs rise, hang and sink
    float f = float(i), life = t * 0.10 + f * 0.37, gen = floor(life);
    float h1 = hash11(f * 7.3 + gen * 3.1), h2 = hash11(f * 3.7 + gen * 5.9 + 2.0), h3 = hash11(f * 9.1 + gen * 1.7 + 4.0);
    float th = h1 * TAU, z = h2 * 1.3 - 0.65, s = sqrt(1.0 - z * z);
    Loop o;
    o.up = float3(cos(th) * s, z, sin(th) * s);
    o.ax = normalize(cross(o.up, normalize(float3(h3 - 0.5, h1 - 0.5, h2 - 0.4))));
    float g = sin(PI * fract(life));
    o.r = (0.16 + 0.30 * h3) * g + 0.001;
    o.c = o.up * (1.0 - 0.15 * o.r);
    return o;
}
fragment float4 fs_solar(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.09 + u.mouse.x * 2.0;
    float dist = 3.5 - 0.7 * smoothstep(0.0, 1.0, u.phase);
    float3 ro = float3(sin(a) * dist, 0.5 * sin(u.time * 0.13) + u.mouse.y * 2.0, cos(a) * dist);
    float3 ta = 0.38 * normalize(cross(ro, float3(0.0, 1.0, 0.0)));
    float3 rd = camRay(uv, ro, ta, 0.25 + 0.1 * sin(u.time * 0.1), 1.65);
    float b = dot(ro, rd), disc = b * b - dot(ro, ro) + 1.0;
    float3 near = ro - rd * b;
    float dc = length(near);
    float3 col = float3(0.0);
    float tHit = 1e3;
    // stars
    float3 g = rd * 120.0, id = floor(g);
    float hs = hash31(id);
    if (hs > 0.992) { float s = smoothstep(0.5, 0.0, length(fract(g) - 0.5)); col += s * s * float3(0.7, 0.8, 1.1); }
    if (disc > 0.0) {
        tHit = -b - sqrt(disc);
        float3 n = ro + rd * tHit;
        float3 q = n;
        q.xz = rot2(u.time * 0.05) * q.xz;
        float2 s = sunNoise(q, u.time);
        float mu = clamp(-dot(n, rd), 0.0, 1.0);
        float quake = ago(hist, acos(clamp(dot(n, normalize(ro)), -1.0, 1.0)) * 0.32).x;    // beats cross the disc
        float x = (s.y - 0.34) * 1.75 + (s.x - 0.5) * 0.9 + 0.22 * quake + 0.12 * u.bass;
        float spot = smoothstep(0.30, 0.42, vnoise(q * 1.7 + 3.0));
        col = heat(x * mix(0.30, 1.0, spot)) * (0.10 + 0.42 * pow(mu, 0.6));
        col += float3(1.0, 0.25, 0.05) * pow(1.0 - mu, 4.0) * 1.3;
    } else {
        float h = dc - 1.0;
        float3 dir = near / dc;
        float ray = vnoise(dir * 5.0 + float3(0.0, u.time * 0.05, 0.0)) * 0.6 + vnoise(dir * 16.0 - u.time * 0.09) * 0.4;
        float wisp = fbm3(dir * 7.0 + float3(0.0, 0.0, 0.0) - dir * u.time * 0.25 + h * 2.0);
        float cor = exp(-h * 3.2) * (0.25 + 1.2 * ray * ray) + 0.10 / (1.0 + h * h * 5.0) * ray;
        col += float3(1.0, 0.42, 0.12) * cor * (0.55 + 0.9 * wisp);
        float4 ev = ago(hist, h * 0.75);
        ev = ev * ev * ev;                                                  // thin fronts
        col += (float3(1.0, 0.55, 0.22) * ev.x + float3(0.35, 0.55, 1.2) * ev.y * 0.7) * exp(-h * 1.5) * (0.05 + 1.5 * ray * wisp);
        col += float3(1.0, 0.6, 0.3) * exp(-h * 26.0) * 1.1;
    }
    // plasma loops: glow integrated along the ray's closest pass of each arc
    for (int i = 0; i < 7; i++) {
        Loop l = sunLoop(i, u.time);
        float tc = dot(l.c - ro, rd);
        if (length(ro + rd * tc - l.c) > l.r + 0.25) continue;
        float t0 = tc - l.r - 0.1, sum = 0.0, hot = 0.0;
        float dt = (2.0 * l.r + 0.2) / 14.0;
        for (int k = 0; k < 14; k++) {
            float t = t0 + dt * (float(k) + 0.5);
            if (t > tHit) break;
            float3 p = ro + rd * t - l.c;
            float ax = dot(p, l.ax);
            float3 pl = p - l.ax * ax;
            float rr = length(pl);
            float d = length(float2(rr - l.r, ax));
            float an = atan2(dot(pl, cross(l.ax, l.up)), dot(pl, l.up));
            float beads = 0.35 + 0.9 * pow(0.5 + 0.5 * sin(an * 9.0 + u.time * 4.0 * (float(i & 1) * 2.0 - 1.0)), 3.0);
            sum += beads * exp(-d * d * 1800.0) * dt;
            hot += exp(-d * d * 180.0) * dt;
        }
        col += float3(1.0, 0.62, 0.28) * sum * (22.0 + 26.0 * u.snare) + float3(1.0, 0.22, 0.06) * hot * 2.2;
    }
    return float4(col, 1.0);
}
