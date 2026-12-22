// 19. LASER HALL - forty-two beams in drifting fog and a mirror ball. No ray marching:
// every beam is the closest approach of two lines.
static void hallBeam(int i, constant U& u, thread float3& o, thread float3& d, thread float3& c) {
    int fan = i / 14;
    float k = (float(i % 14) - 6.5) / 6.5, f = float(fan);
    o = float3((f - 1.0) * 3.6, fan == 1 ? 3.1 : 2.6, 5.0);
    float mode = gmod(floor(u.bar * 0.5) + f, 4.0), t = u.time * 1.1 + f * 2.0;
    float spread = 0.55 + 0.35 * sin(t * 0.7);
    float yaw = k * spread, pitch = -0.42 + 0.22 * sin(t);
    if (mode > 0.5 && mode < 1.5) pitch += 0.40 * sin(k * 5.0 + t * 2.0);     // wave
    if (mode > 1.5 && mode < 2.5) { yaw = 0.45 * cos(k * PI + t * 1.5); pitch = -0.40 + 0.40 * sin(k * PI + t * 1.5); }   // cone
    if (mode > 2.5) yaw += 0.25 * sin(u.beat * PI * 0.5) * sign(k);           // scissors
    d = normalize(float3(sin(yaw + (1.0 - f) * 0.35), pitch, -cos(yaw)));
    float hue = 0.33 * f + 0.10 * u.chord + 0.06 * k;
    float gate = 0.35 + 0.9 * (fan == 1 ? u.snare : u.kick) + 0.5 * u.arp * step(0.5, fract(float(i) * 0.5 + floor(u.beat * 4.0) * 0.5));
    c = neon(hue) * neon(hue) * gate + 0.04 * gate;
}
static float3 hallFog(float3 ro, float3 rd, float tmax, constant U& u) {
    float3 s = float3(0.0);
    for (int i = 0; i < 42; i++) {
        float3 o, d, c;
        hallBeam(i, u, o, d, c);
        float3 w = ro - o;
        float b = dot(rd, d), den = max(1.0 - b * b, 1e-4), dw = dot(d, w), rw = dot(rd, w);
        float t = (b * dw - rw) / den, q = (dw - b * rw) / den;               // along view, along beam
        q = max(q, 0.0); t = clamp(dot(o + d * q - ro, rd), 0.0, tmax);
        float3 a = ro + rd * t;
        q = max(dot(a - o, d), 0.0);
        float dist = length(a - o - d * q), wd = 0.010 + 0.0035 * q;
        float fog = 0.35 + 1.0 * vnoise(a * 1.6 + float3(u.time * 0.25, -u.time * 0.12, 0.0));
        s += c * fog * (wd / (dist * dist + wd * wd) * 0.0040 + exp(-dist * 2.2) * 0.010) * exp(-t * 0.05) / sqrt(den);
    }
    return s;
}
static float3 hallFloor(float3 p, constant U& u) {                            // where the beams land
    float3 s = float3(0.0);
    for (int i = 0; i < 42; i++) {
        float3 o, d, c;
        hallBeam(i, u, o, d, c);
        if (d.y > -0.02) continue;
        float3 h = o + d * ((-1.3 - o.y) / d.y);
        float r = dot(h.xz - p.xz, h.xz - p.xz);
        s += c * (0.010 / (r * 6.0 + 0.004) + 0.02 / (r + 0.25));
    }
    return s;
}
fragment float4 fs_laser(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = 0.30 * sin(u.time * 0.23) + u.mouse.x;
    float3 ro = float3(sin(a) * 6.0, 0.1 + 0.35 * sin(u.time * 0.31) + u.mouse.y, 1.0 - cos(a) * 6.4);
    float3 rd = camRay(uv, ro, float3(0.0, 0.75, 1.5), 0.08 * sin(u.time * 0.4), 1.2);
    float3 col = float3(0.004, 0.004, 0.010);
    float tm = 14.0;
    // mirror ball
    float3 bc = float3(0.0, 2.05, 1.2);
    float3 w = ro - bc;
    float b = dot(w, rd), disc = b * b - dot(w, w) + 0.62 * 0.62;
    if (disc > 0.0) {
        tm = -b - sqrt(disc);
        float3 n = (ro + rd * tm - bc) / 0.62;
        n.xz = rot2(u.time * 0.5) * n.xz;
        float la = asin(clamp(n.y, -1.0, 1.0)), rows = 18.0, row = floor(la / PI * rows) + 0.5;
        float cs = max(floor(36.0 * cos(row * PI / rows)), 3.0);
        float lo = atan2(n.z, n.x), cl = floor(lo / TAU * cs) + 0.5;
        float2 f = float2(fract(lo / TAU * cs), fract(la / PI * rows)) - 0.5;
        float ry = row * PI / rows, rx = cl * TAU / cs;
        float3 m = float3(cos(ry) * cos(rx), sin(ry), cos(ry) * sin(rx));
        m += 0.05 * (float3(hash11(row * 7.0 + cl), hash11(cl * 3.0 + row), hash11(row + cl * 5.0)) - 0.5);
        m.xz = rot2(-u.time * 0.5) * m.xz;
        float3 r = reflect(rd, normalize(m));
        float gap = smoothstep(0.48, 0.42, max(abs(f.x), abs(f.y)));
        col = gap * (hallFog(ro + rd * tm, r, 10.0, u) * 1.6 + 0.03 + 0.8 * pow(max(r.y, 0.0), 20.0) * (0.3 + u.hat));
    } else if (rd.y < 0.0) {
        float t = (-1.3 - ro.y) / rd.y;
        if (t < 14.0) {
            tm = t;
            float3 p = ro + rd * t;
            float2 g = abs(fract(p.xz * 0.8) - 0.5);
            float wet = 0.35 + 0.65 * smoothstep(0.35, 0.65, vnoise2(p.xz * 0.9));
            float3 r = float3(rd.x, -rd.y, rd.z);
            r.x += 0.03 * (vnoise2(p.xz * 9.0) - 0.5);
            col = hallFloor(p, u) * 0.13 + hallFog(p, normalize(r), 12.0, u) * wet * 0.42 * (0.3 + pow(1.0 - abs(rd.y), 3.0));
            col *= 0.6 + 0.4 * smoothstep(0.5, 0.485, max(g.x, g.y));
            col *= exp(-t * 0.06);
        }
    }
    col += hallFog(ro, rd, tm, u);
    // glitter from the ball sweeps the room
    float3 gd = rd; gd.xz = rot2(u.time * 0.35) * gd.xz;
    float2 gl = float2(atan2(gd.z, gd.x) * 9.0, gd.y * 11.0), id = floor(gl);
    float h = hash21(id);
    if (h > 0.62 && disc <= 0.0) col += neon(h * 7.0) * smoothstep(0.16, 0.05, length(fract(gl) - 0.5)) * (0.05 + 0.40 * ago(hist, h * 0.3).y);
    return float4(col, 1.0);
}
