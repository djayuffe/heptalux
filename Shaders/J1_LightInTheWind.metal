// 39. LIGHT IN THE WIND - here light is carried by the air like sound: it moves at speed 1 relative to a wind that blows at
// up to more than that. A ray then follows dx/dt = k/|k| + W, dk/dt = -(grad W)^T k (Zermelo's problem, a Randers geometry),
// so nothing is where it looks, and there and back are different ways. Two drains turn slowly in a hall of columns; when
// their pull passes the speed of light nothing from inside gets out against the wind.
static float2 windAt(float2 p, float t, float g) {                             // two whirls with a drain, seen from above
    float2 a = p - float2(5.2 * sin(t * 0.13), 4.0 * cos(t * 0.17)), b = p + float2(5.0 * cos(t * 0.11), 4.4 * sin(t * 0.15));
    float2 A = a / (dot(a, a) + 1.7), B = b / (dot(b, b) + 1.3);
    return g * (float2(-A.y, A.x) * 2.0 - A * 1.2 + float2(B.y, -B.x) * 1.8 - B * 1.0);
}
constant float WINDP = 3.6;                                                    // from column to column
static float windTall(float2 c) { return 1.3 + 2.0 * hash21(c + 3.0); }
static float windHall(float3 p, thread float& what) {
    float2 c = floor(p.xz / WINDP), q = p.xz - (c + 0.5) * WINDP;
    float r = length(q), h = windTall(c), col = max(r - 0.20 - 0.10 * smoothstep(0.25, 0.0, p.y), p.y - h), lamp = length(float3(q.x, p.y - h - 0.20, q.y)) - 0.30;
    what = lamp < col ? 2.0 : 1.0;
    float d = min(col, lamp);
    if (p.y < d) { what = 0.0; d = p.y; }
    return d;
}
fragment float4 fs_wind(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float bar = u.beat / 4.0, t = u.time;
    float g = 0.45 * smoothstep(1.5, 4.0, bar) + 0.40 * smoothstep(6.0, 8.0, bar) + 1.1 * smoothstep(11.5, 12.5, bar) * smoothstep(18.5, 16.0, bar);
    g *= 1.0 + 0.08 * u.kick;
    float turn = u.st * 0.09 + 0.4, high = 5.0 + 0.8 * sin(u.st * 0.19) + 4.0 * smoothstep(10.0, 13.0, bar) * smoothstep(19.5, 17.5, bar);
    float3 ro = float3(11.0 * sin(turn), high, 11.0 * cos(turn)), ta = float3(u.mouse.x * 6.0, 0.4 + u.mouse.y * 4.0, 0.0);
    float3 k = camRay(centred(in.uv, u.res), ro, ta, 0.05 * sin(u.st * 0.3), 1.35), x = ro, glow = float3(0.0);
    float s = 0.0, what = -1.0;
    bool hit = false;
    for (int i = 0; i < 92; i++) {
        float w, d = windHall(x, w);
        if (d < 0.0025 * (1.0 + s * 0.4)) { hit = true; what = w; break; }
        if ((x.y > 4.0 && k.y > 0.0) || s > 40.0) break;
        // followed backwards from the eye, light meets the wind reversed
        float2 W = -windAt(x.xz, t, g), wx = (-windAt(x.xz + float2(0.02, 0.0), t, g) - W) / 0.02, wz = (-windAt(x.xz + float2(0.0, 0.02), t, g) - W) / 0.02;
        float sp = length(W), h = clamp(d * 0.80, 0.012, 0.50 + 0.03 * s) / (1.0 + sp);
        float3 dir = normalize(k);
        x += (dir + float3(W.x, 0.0, W.y)) * h;
        k -= float3(dot(wx, k.xz), 0.0, dot(wz, k.xz)) * h;
        s += h;
        glow += float3(0.16, 0.42, 1.0) * h * 0.022 * sp * sp * exp(-x.y * 0.8) * (0.5 + 0.8 * u.bass) * smoothstep(3.0, 1.2, sp);
    }
    float3 sky = mix(float3(0.030, 0.022, 0.050), float3(0.002, 0.003, 0.010), clamp(normalize(k).y * 2.2, 0.0, 1.0)), col = sky;
    if (hit) {
        float w, e = 0.003;
        float3 n = what < 0.5 ? float3(0.0, 1.0, 0.0) : normalize(float3(windHall(x + float3(e, 0.0, 0.0), w) - windHall(x - float3(e, 0.0, 0.0), w), windHall(x + float3(0.0, e, 0.0), w) - windHall(x - float3(0.0, e, 0.0), w), windHall(x + float3(0.0, 0.0, e), w) - windHall(x - float3(0.0, 0.0, e), w)));
        float2 c = floor(x.xz / WINDP);
        float3 lit = float3(0.0), alb = float3(0.75, 0.72, 0.68);
        if (what < 0.5) {
            float2 f = abs(fract(x.xz / 0.9) - 0.5), chk = floor(x.xz / 0.9);
            alb = mix(float3(0.020, 0.024, 0.040), float3(0.85, 0.80, 0.72), gmod(chk.x + chk.y, 2.0)) * smoothstep(0.5, 0.48, max(f.x, f.y));
        } else alb *= 0.45 + 0.55 * step(0.0, sin(x.y * 11.0));
        for (int j = 0; j < (what > 1.5 ? 1 : 5); j++) {                      // its own lamp and the four next to it
            float2 o = c + (j == 0 ? float2(0.0) : j == 1 ? float2(1.0, 0.0) : j == 2 ? float2(-1.0, 0.0) : j == 3 ? float2(0.0, 1.0) : float2(0.0, -1.0));
            float id = hash21(o + 5.0), h = windTall(o), beat = ago(hist, length(o) * 0.12).x;
            float3 hue = id < 0.55 ? float3(1.0, 0.34, 0.06) : id < 0.8 ? float3(1.0, 0.09, 0.22) : float3(0.08, 0.55, 1.0);
            hue *= 0.45 + 1.9 * beat * step(0.3, fract(id * 7.0));
            if (what > 1.5) { col = hue * (2.0 + 2.5 * max(-dot(n, normalize(k)), 0.0)); break; }
            float3 l = float3((o.x + 0.5) * WINDP - x.x, h + 0.20 - x.y, (o.y + 0.5) * WINDP - x.z);
            float r2 = dot(l, l);
            lit += hue * max(dot(n, l) / sqrt(r2), 0.0) * 5.5 / (0.6 + r2);
        }
        if (what < 1.5) col = alb * (lit + float3(0.010, 0.014, 0.030));
        col = mix(sky, col, exp(-max(s - 8.0, 0.0) * 0.050));
    } else if (x.y < 3.9 && s < 39.5) col = float3(0.0);                                   // never got anywhere: the light would have had to come up the wind
    return float4(col + glow, 1.0);
}
