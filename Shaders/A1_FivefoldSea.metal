// 16. FIVEFOLD SEA - an ocean of quasicrystal: plane waves summed over five, seven or nine
// directions, so the swell has perfect order and never repeats.
static float3 seaWave(float2 p, constant U& u) {                             // height, gradient
    float3 s = float3(0.0);
    float fold = 5.0 + 2.0 * gmod(floor(u.bar * 0.25), 3.0);
    for (int i = 0; i < 9; i++) {
        float f = float(i);
        if (f >= fold) break;
        float a = f * PI / fold + 0.05 * u.time;
        float2 d = float2(cos(a), sin(a)) * 2.1;
        float ph = dot(p, d) + u.time * (0.9 + 0.13 * f);
        s += float3(cos(ph), -sin(ph) * d);
    }
    return s / fold;
}
fragment float4 fs_sea(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float2 fly = float2(1.6 * sin(u.time * 0.11), u.time * 1.4);
    float3 ro = float3(fly.x, 2.3 + 0.7 * sin(u.time * 0.17) + u.mouse.y, fly.y);
    float3 ta = ro + float3(0.5 * sin(u.time * 0.13) + u.mouse.x * 1.5, -0.62 - 0.12 * sin(u.time * 0.21), 1.0);
    float3 rd = camRay(uv, ro, ta, 0.25 * sin(u.time * 0.15), 1.25);
    float3 hA = neon(0.02 + 0.09 * u.chord), hB = neon(0.52 + 0.09 * u.chord);
    float3 sky = mix(float3(0.10, 0.03, 0.10), float3(0.004, 0.006, 0.03), smoothstep(-0.05, 0.45, rd.y)) + hA * hA * 0.16 * exp(-abs(rd.y) * 9.0);
    if (rd.y > -0.02) return float4(sky, 1.0);
    const float AMP = 0.85;
    float t = max((ro.y - AMP) / -rd.y, 0.0), end = (ro.y + AMP * 0.5) / -rd.y;
    float3 w = float3(0.0);
    for (int i = 0; i < 60 && t < end; i++) {
        float3 p = ro + rd * t;
        w = seaWave(p.xz, u);
        float d = p.y - w.x * AMP;
        if (d < 0.002 * t) break;
        t += d * 0.55;
    }
    float3 p = ro + rd * t;
    float r = length(p.xz - fly);
    float4 ev = ago(hist, r * 0.13);
    float3 n = normalize(float3(-w.y * AMP, 1.0, -w.z * AMP));
    float3 q = reflect(rd, n);
    float fr = 0.12 + 0.88 * pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 4.0);
    float3 gold = mix(float3(0.9, 0.42, 0.10), float3(1.0, 0.80, 0.45), smoothstep(-0.2, 0.9, w.x));
    float bars = smoothstep(0.25, 0.9, sin(q.y * 9.0 + q.x * 2.0 + u.time * 0.5));
    float3 c = float3(0.010, 0.014, 0.04) + gold * bars * (0.10 + fr) * 1.1 + hB * hB * max(dot(n, normalize(float3(0.4, 0.7, -0.5))), 0.0) * 0.045;
    c += float3(1.5, 1.3, 1.1) * pow(max(dot(q, normalize(float3(0.3, 0.45, 0.8))), 0.0), 60.0);
    // contour lines: width from the analytic gradient, so they stay hairline everywhere
    float k = w.x * 6.0 - u.time * 0.8, gr = length(w.yz) * 6.0 * t / u.res.y * 2.0 + 0.004;
    float line = smoothstep(gr * 1.6, 0.0, abs(fract(k) - 0.5));
    c += mix(hB, hA, smoothstep(-0.3, 0.8, w.x)) * line * (0.07 + 1.1 * ev.x + 0.45 * ev.z) * exp(-t * 0.09);
    c += hA * smoothstep(0.55, 1.0, w.x) * (0.25 + 2.2 * ev.x);                // the rare full crests light up
    return float4(mix(sky, c, exp(-t * t * 0.0016)), 1.0);
}
