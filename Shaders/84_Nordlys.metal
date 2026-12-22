// 11. NORDLYS - aurora over a winter fjord. The curtains brighten with the whistle.
static float fjordHeight(float2 p, int oct) {
    float a = 1.0, s = 0.0, n = 0.0;
    float2 q = p * 0.22;
    for (int i = 0; i < oct; i++) {
        float r = 1.0 - abs(vnoise2(q + 3.7) * 2.0 - 1.0);     // ridges
        s += a * r * r; n += a;
        q = rot2(0.7) * q * 2.07; a *= 0.46;
    }
    float shore = smoothstep(3.5, 11.0, p.y) ;
    float gap = 1.0 - 0.75 * exp(-(p.x - 1.5) * (p.x - 1.5) * 0.05);        // valley the fjord runs into
    return (s / n * 5.4 - 1.5) * shore * gap - 0.25 * (1.0 - shore);
}
static float curtain(float2 w, float t, float fine) {
    float n = vnoise2(float2(w.x * 0.42 + t * 0.021, w.y * 0.85 - t * 0.017));
    float line = exp(-abs(n - 0.5) * 26.0);
    if (line < 0.02) return 0.0;
    return line * (0.72 - 0.27 * fine + 0.55 * fine * vnoise2(float2(w.x * 7.0 + t * 0.5, w.y * 2.0 - t * 0.3)));
}
static float3 auroraSky(float3 rd, constant U& u, float jit) {
    float3 c = mix(float3(0.010, 0.020, 0.045), float3(0.002, 0.004, 0.016), smoothstep(0.0, 0.6, rd.y));
    float3 g = rd * 150.0, id = floor(g);
    float h = hash31(id);
    if (h > 0.992) {
        float s = smoothstep(0.5, 0.0, length(fract(g) - 0.5));
        c += s * s * (0.6 + 0.4 * sin(u.time * 3.0 + h * 900.0)) * mix(float3(0.7, 0.85, 1.2), float3(1.2, 0.95, 0.7), hash31(id + 3.0));
    }
    if (rd.y > 0.02) {
        float3 a = float3(0.0);
        const int N = 26;
        float fine = smoothstep(0.06, 0.35, rd.y);                              // far rays would only alias
        // the slow warp barely changes with height, so one evaluation serves the whole column
        float2 m = rd.xz * 3.6 / (rd.y + 0.10);
        float2 warp = 1.5 * float2(vnoise2(m * 0.35 + u.time * 0.05), vnoise2(m * 0.35 + float2(9.0, -u.time * 0.04)));
        for (int i = 0; i < N; i++) {
            float f = (float(i) + jit) / float(N);
            float hgt = 2.2 + f * 3.4;
            float2 p = rd.xz * hgt / (rd.y + 0.10);
            float dn = curtain(p + warp + float2(u.time * 0.10, 0.0), u.time, fine);
            float3 k = mix(float3(0.10, 1.00, 0.42), float3(0.42, 0.22, 1.0), smoothstep(0.10, 0.60, f));
            k = mix(k, float3(1.0, 0.12, 0.40), smoothstep(0.55, 1.0, f));
            a += k * dn * exp(-f * 2.6) * smoothstep(0.0, 0.05, f);
        }
        c += a * (4.2 / float(N)) * smoothstep(0.02, 0.26, rd.y) * (0.75 + 0.9 * u.lead + 0.35 * u.kick);
    }
    return c;
}
static void fjordCam(constant U& u, thread float3& ro, thread float3& ta) {
    ro = float3(1.2 * sin(u.time * 0.06), 0.42, -3.0 + 0.10 * u.st);
    ta = ro + float3(0.25 * sin(u.time * 0.07) + u.mouse.x, 0.30 + 0.3 * u.mouse.y, 1.0);
}
// 9 000 flakes in a box that travels with the camera; wind gusts, tumbling, lens blur.
vertex PV vs_snow(uint id [[vertex_id]], constant U& u [[buffer(0)]]) {
    float f = float(id);
    float3 ro, ta;
    fjordCam(u, ro, ta);
    const float3 box = float3(9.0, 5.0, 8.0);
    float h1 = hash11(f * 0.173 + 1.0), h2 = hash11(f * 0.319 + 5.0), h3 = hash11(f * 0.237 + 9.0);
    float fall = 0.45 + 0.35 * h1;
    float3 p = float3(h1, h2, h3) * box * 7.0 + float3(u.time * 0.35 + 0.8 * sin(u.time * 0.23), -u.time * fall, -0.1 * u.time);
    p += 0.10 * float3(sin(u.time * (1.0 + h2) + f), 0.0, cos(u.time * (1.2 + h3) + f * 1.7));
    float3 q = (p - ro) / box;
    p = ro + (q - floor(q) - float3(0.5, 0.5, 0.0)) * box;
    float3 fw = normalize(ta - ro), rt = normalize(cross(float3(0, 1, 0), fw)), up = cross(fw, rt), d = p - ro;
    float z = dot(d, fw);
    PV o;
    if (z < 0.15 || p.y < 0.0) { o.pos = float4(0.0, 0.0, -2.0, 1.0); o.size = 1.0; o.col = float3(0.0); return o; }
    float px = u.res.y / 1080.0, foc = 3.5;
    float size = clamp((9.0 / z * (0.6 + 0.8 * h2) + 13.0 * abs(z - foc) / (z * foc)) * px, 1.3, 46.0);
    float real = 9.0 / z * px;
    o.pos = float4(shake(float2(dot(d, rt) * u.res.y / u.res.x, dot(d, up)) * 1.05 / z, u), 0.5, 1.0);
    o.size = size;
    o.col = (float3(0.26, 0.34, 0.44) + float3(0.05, 0.38, 0.20) * u.lead) * min(real * real / (size * size), 1.0) * smoothstep(0.15, 0.6, z) * smoothstep(8.0, 5.0, z) * 0.9;
    return o;
}
fragment float4 fs_nordlys(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float3 ro, ta;
    fjordCam(u, ro, ta);
    float3 rd = camRay(uv, ro, ta, 0.0, 1.05);
    float jit = hash21(in.uv * u.res + fract(u.time) * 17.0);
    float3 org = ro, d = rd;
    float mirror = 1.0;
    float3 lake = float3(0.0);
    float depth = 0.0;
    // water first: everything it shows is the same scene along the reflected ray
    if (rd.y < 0.0) {
        float tw = -ro.y / rd.y;
        float3 p = ro + rd * tw;
        if (p.z < 60.0) {
            float hw = fjordHeight(p.xz, 3);
            if (hw < 0.0) {
                float amp = 0.030 / (1.0 + tw * 0.25);
                float r1 = vnoise2(float2(p.x * 5.0 + u.time * 0.4, p.z * 9.0 - u.time * 0.5)) - 0.5, r2 = vnoise2(float2(p.x * 6.0 + 7.0 - u.time * 0.3, p.z * 4.0 + u.time * 0.4)) - 0.5;
                float2 q = p.xz - float2(ro.x, ro.z + 3.0);
                float dr = length(q);
                float drop = (ago(hist, dr * 0.30).x - ago(hist, dr * 0.30 + 0.05).x) * 0.10 / (1.0 + dr);   // each low beat is a drop
                float3 n = normalize(float3(r1 * amp * 2.0 + q.x / max(dr, 0.1) * drop, 1.0, r2 * amp * 2.0 + q.y / max(dr, 0.1) * drop));
                d = reflect(rd, n); d.y = abs(d.y) + 0.002; d = normalize(d);
                org = p + float3(0.0, 0.01, 0.0);
                mirror = 0.30 + 0.65 * pow(1.0 - max(-rd.y, 0.0), 3.0);
                lake = float3(0.002, 0.007, 0.012);
                depth = tw;
            }
        }
    }
    // land only exists between the shore and the fog, below 4.2: skip straight to that box
    bool hit = false;
    float t = d.z > 0.0 ? max((3.4 - org.z) / d.z, 0.05) : 100.0;
    float far = d.y > 0.0 ? min((4.2 - org.y) / d.y, 45.0) : 45.0;
    float step0 = 0.0;
    for (int i = 0; i < 56 && t < far; i++) {
        float3 p = org + d * t;
        float h = p.y - fjordHeight(p.xz, t < 14.0 ? 4 : 3);
        if (h < 0.004 * t) { hit = true; break; }
        step0 = h * 0.52 + 0.004 * t;
        t += step0;
    }
    if (hit) {                                                              // settle on the detailed surface
        float a = max(t - step0, 0.0), b = t;
        for (int i = 0; i < 5; i++) {
            float m = 0.5 * (a + b);
            float3 p = org + d * m;
            if (p.y < fjordHeight(p.xz, 5)) b = m; else a = m;
        }
        t = b;
    }
    float3 col;
    if (hit) {
        float3 p = org + d * t;
        float e = 0.012 + 0.004 * t;
        float h0 = fjordHeight(p.xz, 5);
        float3 n = normalize(float3(h0 - fjordHeight(p.xz + float2(e, 0.0), 5), e, h0 - fjordHeight(p.xz + float2(0.0, e), 5)));
        float snow = smoothstep(0.35, 0.62, n.y + 0.10 * vnoise(p * 3.0));
        float3 base = mix(float3(0.020, 0.024, 0.032), float3(0.62, 0.72, 0.85), snow);
        float3 green = float3(0.10, 0.75, 0.42) * (0.20 + 0.40 * u.lead + 0.15 * u.kick);
        float moon = max(dot(n, normalize(float3(-0.6, 0.45, -0.35))), 0.0);
        col = base * (float3(0.22, 0.30, 0.48) * moon * 0.75 + green * max(n.y, 0.0) * 0.40 + 0.012);
        col = mix(float3(0.010, 0.026, 0.045), col, exp(-(t + depth) * 0.045));
    } else col = auroraSky(d, u, jit);
    col = col * mirror + lake;
    return float4(col * 1.15, 1.0);
}
