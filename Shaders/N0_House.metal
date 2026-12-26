// Shared toolkit for the ten house scenes (52-61). A scene is a small struct with a map(p) method;
// everything constant over the frame is worked out once in it, before the march.
template <typename S> static float hzMarch(thread const S& s, float3 ro, float3 rd, float t, float far, int n, float k) {
    float d = 0.0;
    for (int i = 0; i < n; i++) {
        if (t > far) return -1.0;
        d = s.map(ro + rd * t);
        // Return the tested position, never an untested step beyond the last sample.
        if (d < 0.0008 * t || i == n - 1) break;
        t += d * k;
    }
    return t > far || d > max(min(0.03 * t, 0.05), 0.0012 * t) ? -1.0 : t;
}
template <typename S> static float3 hzNormal(thread const S& s, float3 p, float e) {
    float2 k = float2(1.0, -1.0);
    float3 n = k.xyy * s.map(p + e * k.xyy) + k.yyx * s.map(p + e * k.yyx) + k.yxy * s.map(p + e * k.yxy) + k.xxx * s.map(p + e * k.xxx);
    return n / max(length(n), 1e-6);
}
template <typename S> static float hzShadow(thread const S& s, float3 p, float3 l, float t, float far, int n, float soft) {
    float r = 1.0;
    for (int i = 0; i < n && t < far; i++) {
        float d = s.map(p + l * t);
        r = min(r, soft * d / t);
        if (r < 0.01) break;
        t += clamp(d, 0.03, 0.8);
    }
    r = clamp(r, 0.0, 1.0);
    return r * r * (3.0 - 2.0 * r);
}
template <typename S> static float hzOcc(thread const S& s, float3 p, float3 n, float e) {
    float a = 0.0, w = 1.0;
    for (int i = 1; i <= 3; i++) { float h = e * float(i); a += w * max(h - s.map(p + n * h), 0.0) / h; w *= 0.6; }
    return clamp(1.0 - 0.55 * a, 0.0, 1.0);
}
// Photo studio: a big soft box overhead, a strip on each side, a dark horizon.
static float3 hzStudio(float3 r) {
    float up = r.y;
    float3 c = mix(float3(0.09, 0.09, 0.09), float3(0.52, 0.52, 0.51), smoothstep(-0.4, 0.9, up));
    c += float3(2.6, 2.5, 2.3) * smoothstep(0.62, 0.70, up) * smoothstep(0.62, 0.52, abs(r.x));
    c += float3(1.1, 1.1, 1.1) * smoothstep(0.80, 0.86, r.x) * smoothstep(0.55, 0.45, abs(up - 0.1));
    c += float3(0.9, 0.88, 0.84) * smoothstep(0.84, 0.90, -r.x) * smoothstep(0.45, 0.35, abs(up - 0.1));
    return c;
}
static float3 hzLit(float3 base, float gloss, float metal, float3 n, float3 rd, float3 l, float sh, float ao, float3 key, float3 sky) {
    float nl = max(dot(n, l), 0.0), fr = 0.04 + 0.96 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0);
    float3 dif = base * (key * nl * sh + sky * (0.55 + 0.45 * n.y) * ao + sky * 0.18 * base * (1.0 - n.y) * ao);
    float3 env = hzStudio(reflect(rd, n)) * (0.35 + 0.65 * ao), f0 = mix(float3(fr), base + (1.0 - base) * fr, metal);
    float sp = pow(max(dot(n, normalize(l - rd)), 0.0), 90.0) * sh;
    return dif * (1.0 - metal) + gloss * 0.45 * (env * f0 + key * sp * mix(float3(0.5), base * 2.0, metal));
}
static float hzEase(float x) { x = clamp(x, 0.0, 1.0); return 1.0 - exp(-7.0 * x) * cos(11.0 * x); }   // arrives, overshoots, settles
static float hzBox(float3 p, float3 b, float r) { p = abs(p) - b + r; return length(max(p, 0.0)) + min(max(p.x, max(p.y, p.z)), 0.0) - r; }
static float hzSeg(float2 p, float2 a, float2 b) { float2 d = b - a; p -= a; return length(p - d * clamp(dot(p, d) / max(dot(d, d), 1e-6), 0.0, 1.0)); }
static float4 hzOut(float3 c) { return float4(max(c, float3(0.0)) * 0.58, 1.0); }                           // paint must stay below the shoulder of the film curve
constant float3 HZ_ORANGE = float3(0.68, 0.050, 0.016);
constant float3 HZ_BLUE = float3(0.012, 0.040, 0.36);
constant float3 HZ_OCHRE = float3(0.56, 0.31, 0.045);
constant float3 HZ_INK = float3(0.022, 0.024, 0.030);
constant float3 HZ_WHITE = float3(0.80, 0.775, 0.72);
constant float3 HZ_YELLOW = float3(0.46, 0.43, 0.375);
constant float3 HZ_TEAL = float3(0.085, 0.090, 0.095);
