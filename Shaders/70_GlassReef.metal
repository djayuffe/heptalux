// 7. GLASS REEF - endless Apollonian fractal, lit only by the energy pulses
// that run through its folds.
static float reefMap(float3 p, float s, thread float4& trap) {
    float k = 1.0;
    trap = float4(1000.0);
    for (int i = 0; i < 8; i++) {
        p = -1.0 + 2.0 * fract(0.5 * p + 0.5);
        float r2 = dot(p, p);
        trap = min(trap, float4(abs(p), r2));
        float f = s / r2;
        p *= f; k *= f;
    }
    return 0.25 * abs(p.y) / k;
}
static float3 reefPath(float z) { return float3(0.42 * sin(z * 0.37), 0.32 * cos(z * 0.29) , z); }

fragment float4 fs_reef(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float z = u.time * 0.34 + 2.0;
    float3 ro = reefPath(z), ta = reefPath(z + 1.2) + float3(u.mouse.x, u.mouse.y, 0.0);
    float3 rd = camRay(uv, ro, ta, 0.5 * sin(u.time * 0.13), 1.15);
    float s = 1.30 + 0.10 * sin(u.time * 0.19);
    float t = 0.01 + 0.01 * hash21(in.uv * u.res);
    float4 tr = float4(0.0);
    float3 glow = float3(0.0);
    float d = 0.0;
    int i = 0;
    for (i = 0; i < 130; i++) {
        float3 p = ro + rd * t;
        d = reefMap(p, s, tr);
        // a torch bubble keeps the camera clear of the walls
        d = max(d, 0.09 - length(p - ro));
        float4 ev = ago(hist, t * 0.42 + tr.w * 0.10);          // light leaves the camera on every beat
        float wave = 0.10 + ev.x + 0.7 * ev.y + 0.6 * ev.z;
        float3 gc = neon(0.55 + p.z * 0.09 + tr.x * 0.5);
        glow += gc * gc * wave * 0.0011 / (d + 0.0035) * exp(-t * 0.45);
        if (d < 0.0006 * (1.0 + t * 2.0) || t > 9.0) break;
        t += d;
    }
    float3 fn = neon(0.50 + (ro.z + 2.0) * 0.07);
    float3 fog = fn * fn * 0.050 * (1.0 + 1.2 * u.kick) + float3(0.004, 0.005, 0.016);
    float3 col = fog;
    if (t < 9.0) {
        float3 p = ro + rd * t;
        float e = 0.0006 * (1.0 + t);
        float4 dummy;
        float2 h = float2(e, -e);
        float3 n = normalize(h.xyy * reefMap(p + h.xyy, s, dummy) + h.yyx * reefMap(p + h.yyx, s, dummy) +
                             h.yxy * reefMap(p + h.yxy, s, dummy) + h.xxx * reefMap(p + h.xxx, s, dummy));
        float3 lp = ro + float3(0.12, 0.18, 0.55);
        float3 ld = lp - p;
        float at = 1.0 / (0.18 + 0.45 * dot(ld, ld));
        ld = normalize(ld);
        float ao = pow(clamp(tr.w * 1.6, 0.0, 1.0), 1.3);
        float ndv = clamp(-dot(n, rd), 0.0, 1.0);
        float3 nb = neon(0.52 + p.z * 0.07 + tr.y * 0.55);
        float3 base = mix(nb * nb, float3(1.0, 0.36, 0.12), clamp(tr.y * 1.4 - 0.2, 0.0, 1.0));
        base = mix(base, float3(0.65, 0.12, 0.55), clamp(tr.z * tr.z * 2.0, 0.0, 1.0));
        float3 ir = 0.5 + 0.5 * cos(TAU * (ndv * 1.3 + tr.x) * float3(1.0, 1.15, 1.3));
        float dif = max(dot(n, ld), 0.0);
        float spc = pow(max(dot(n, normalize(ld - rd)), 0.0), 50.0);
        col = base * dif * at * ao * 1.9 + spc * at * ao * (0.4 + ir) * 0.8;
        col += ir * pow(1.0 - ndv, 3.0) * 0.60 * ao;
        col += base * (0.10 + 0.10 * n.y) * ao;
        col = col / (1.0 + 0.9 * max(col.x, max(col.y, col.z)));      // keep near walls from clipping
        col = mix(fog, col, exp(-t * t * 0.16));
    }
    glow = glow / (1.0 + 0.45 * max(glow.x, max(glow.y, glow.z)));       // soft ceiling
    col += glow * (0.35 + 0.65 * u.kick);
    return float4(col, 1.0);
}
