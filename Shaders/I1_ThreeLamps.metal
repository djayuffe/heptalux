// 38. THREE LAMPS - the first two bars are ordinary: three coloured lamps add up to white. Then a rule is switched on that has
// no solution: red gives way to blue, blue to green, green to red. Where one lamp reaches there is its colour, where two reach
// one of them wins, but where all three reach nobody can. There the light argues for ever, in spirals that are cut out by the
// shadows and have to follow them.
constant float LAMPW = 6.5;                                                   // half width of the lit floor
static float lampObj(float3 p, float t) {
    float a = atan2(p.z, p.x), k = TAU / 5.0, c = floor(a / k + 0.5) * k, cs = cos(c), sn = sin(c);
    float3 q = float3(cs * p.x + sn * p.z - 2.25, p.y, cs * p.z - sn * p.x);
    float d = max(length(q.xz) - 0.20 - 0.06 * step(abs(q.y - 1.45), 0.10), q.y - 1.6);        // five columns
    float3 w = p - float3(0.0, 0.95 + 0.12 * sin(t * 1.1), 0.0);
    w.xz = rot2(t * 0.35) * w.xz;
    return min(d, max(length(max(abs(w) - 0.50, 0.0)) - 0.05, 0.62 - length(w)));     // a cube with round windows
}
static float3 lampAt(int i, float t) {
    float a = t * 0.16 + float(i) * TAU / 3.0;
    return float3(4.6 * cos(a), 2.5 + 0.7 * sin(t * 0.37 + float(i) * 2.0), 4.6 * sin(a));
}
static float3 lampHue(int i) { return i == 0 ? float3(1.0, 0.16, 0.03) : i == 1 ? float3(0.03, 0.80, 0.34) : float3(0.10, 0.16, 1.0); }
static float lampSeen(float3 x, float3 l, float t) {
    float3 d = l - x;
    float far = length(d), s = 0.03, o = 1.0;
    d /= far;
    for (int i = 0; i < 26 && s < far; i++) {
        float h = lampObj(x + d * s, t);
        if (h < 0.004) return 0.0;
        o = min(o, 90.0 * h / s);
        s += clamp(h, 0.04, 0.8);
    }
    return o;
}
kernel void lamp_reach(constant U& u [[buffer(0)]], texture2d<float, access::write> dst [[texture(0)]], uint2 g [[thread_position_in_grid]]) {
    float2 c = (float2(g) + 0.5) / float2(float(dst.get_width()), float(dst.get_height())) * 2.0 - 1.0;
    float3 x = float3(c.x * LAMPW, 0.0, c.y * LAMPW);
    dst.write(float4(lampSeen(x, lampAt(0, u.time), u.time), lampSeen(x, lampAt(1, u.time), u.time), lampSeen(x, lampAt(2, u.time), u.time), 1.0), g);
}
constexpr sampler lsmp(filter::linear, address::clamp_to_edge);
kernel void lamp_argue(constant U& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], texture2d<float> reach [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    float2 e = 1.0 / float2(float(src.get_width()), float(src.get_height())), c = (float2(g) + 0.5) * e;
    float3 a = src.sample(lsmp, c).xyz, m = clamp((reach.sample(lsmp, c).xyz - 0.10) / 0.40, 0.0, 1.0);
    float3 n = src.sample(lsmp, c + float2(e.x, 0.0)).xyz + src.sample(lsmp, c - float2(e.x, 0.0)).xyz + src.sample(lsmp, c + float2(0.0, e.y)).xyz + src.sample(lsmp, c - float2(0.0, e.y)).xyz;
    if (u.frame < 1.0) a = float3(0.0);
    if (u.beat < 8.0) {
        a += (m - a) * 0.08;                                                  // the world as we know it
    } else {
        float s = a.x + a.y + a.z;
        a += (n * 0.25 - a) * 0.80 + (0.10 + 0.08 * u.kick) * a * (m - s + 1.3 * (float3(a.z, a.x, a.y) - float3(a.y, a.z, a.x)));
        a += m * (u.beat < 9.5 ? 0.05 : 0.0012) * step(u.beat < 9.5 ? 0.90 : 0.985, hash31(float3(floor(float2(g) / 14.0), floor(u.frame / 9.0) + 0.5))) * float3(hash21(float2(g / 14u) + 1.0), hash21(float2(g / 14u) + 2.0), hash21(float2(g / 14u) + 3.0)) + m * 0.00004;
        a = clamp(a, 0.0, 1.2) * (0.90 + 0.10 * m);                          // no lamp, no light
    }
    dst.write(float4(a, 1.0), g);
}
static float3 lampGround(float3 x, float3 n, float t, texture2d<float> floorTex) {      // light arriving at a point
    float3 a = floorTex.sample(lsmp, x.xz / LAMPW * 0.5 + 0.5).xyz, o = float3(0.0);
    for (int i = 0; i < 3; i++) {
        float3 d = lampAt(i, t) - x;
        float r2 = dot(d, d);
        o += lampHue(i) * (i == 0 ? a.x : i == 1 ? a.y : a.z) * max(dot(n, d) / sqrt(r2), 0.0) * 19.0 / (r2 + 4.0);
    }
    return o;
}
fragment float4 fs_lamps(VOut in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> argue [[texture(2)]]) {
    float bar = u.beat / 4.0, a = 0.6 + 0.10 * u.st + u.mouse.x * 2.0, e = 0.62 + 0.30 * sin(bar * 0.33) + 0.35 * smoothstep(6.0, 8.0, bar) * smoothstep(13.0, 11.0, bar) + u.mouse.y * 0.6;
    float dist = 9.4 - 3.0 * smoothstep(3.0, 7.0, bar) + 2.0 * smoothstep(12.0, 15.0, bar);
    float3 ro = dist * float3(cos(e) * cos(a), sin(e), cos(e) * sin(a)), rd = camRay(centred(in.uv, u.res), ro, float3(0.0, 0.35, 0.0), 0.0, 1.6), col = float3(0.0), through = float3(1.0);
    for (int bounce = 0; bounce < 2; bounce++) {
        float t = 0.0, tf = rd.y < 0.0 ? -ro.y / rd.y : 1e9;
        bool hit = false;
        for (int i = 0; i < 70 && t < min(tf, 26.0); i++) { float h = lampObj(ro + rd * t, u.time); if (h < 0.002 * (1.0 + t)) { hit = true; break; } t += h * 0.8; }
        float end = hit ? t : tf;
        for (int i = 0; i < 3; i++) {                                         // the lamps themselves and the haze around them
            float3 l = lampAt(i, u.time), w = l - ro;
            float b = max(dot(w, rd), 0.0), d2 = dot(w, w) - b * b;
            if (b < end) col += through * lampHue(i) * (0.0040 / (d2 + 0.0020) + 0.020 / (d2 + 0.25)) * (1.0 + 0.8 * u.kick);
        }
        if (!hit && tf > 25.0) break;
        float3 x = ro + rd * end, n = float3(0.0, 1.0, 0.0);
        if (hit) {
            float h = 0.002;
            n = normalize(float3(lampObj(x + float3(h, 0.0, 0.0), u.time) - lampObj(x - float3(h, 0.0, 0.0), u.time), lampObj(x + float3(0.0, h, 0.0), u.time) - lampObj(x - float3(0.0, h, 0.0), u.time), lampObj(x + float3(0.0, 0.0, h), u.time) - lampObj(x - float3(0.0, 0.0, h), u.time)));
        }
        float edge = smoothstep(LAMPW, LAMPW * 0.82, length(x.xz)), fr = 0.04 + 0.5 * pow(1.0 - max(-dot(n, rd), 0.0), 5.0);
        float3 lit;
        if (hit) {                                                            // on the bodies the floor's quarrel climbs up, wherever a lamp can see the place
            lit = float3(0.0);
            float3 v = argue.sample(lsmp, (x.xz + n.xz * (0.25 + x.y * 0.6)) / LAMPW * 0.5 + 0.5).xyz;
            for (int i = 0; i < 3; i++) {
                float3 d = lampAt(i, u.time) - x;
                float r2 = dot(d, d), c = dot(n, d) / sqrt(r2);
                if (c > 0.0) lit += lampHue(i) * (0.12 + (i == 0 ? v.x : i == 1 ? v.y : v.z)) * c * 19.0 / (r2 + 4.0) * lampSeen(x + n * 0.02, d + x, u.time);
            }
            lit = lit * 0.75 + float3(0.006, 0.008, 0.014);
        } else lit = lampGround(x, n, u.time, argue) * 0.60 * edge;
        col += through * lit;
        if (hit) break;
        through *= fr * edge;
        ro = x + n * 0.003; rd = reflect(rd, n);
    }
    return float4(col, 1.0);
}
