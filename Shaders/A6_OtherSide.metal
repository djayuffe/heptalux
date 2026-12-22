// 21. OTHER SIDE - a flight through an Ellis wormhole. Light is integrated on the curved
// throat; rays that make it through see a different universe.
static float3 skyHere(float3 d, constant U& u) {
    float n = fbm3(d * 2.2 + 1.0), m = fbm3(d * 4.5 + 9.0);
    float3 c = float3(0.02, 0.05, 0.16) * smoothstep(0.25, 0.8, n) * 2.2 + float3(0.22, 0.03, 0.16) * smoothstep(0.42, 0.85, m) * 1.4;
    for (int i = 0; i < 2; i++) {
        float3 g = d * (60.0 + 70.0 * float(i)), id = floor(g);
        float h = hash31(id + float(i) * 9.0);
        if (h > 0.982) { float s = smoothstep(0.5, 0.0, length(fract(g) - 0.5)); c += s * s * (neon(h * 77.0) + 1.0) * 1.1; }
    }
    float3 pd = normalize(float3(0.75, 0.25, 0.55));                         // ringed planet
    float b = dot(d, pd);
    if (b > 0.0) {
        float3 q = (d / b - pd) * 5.2;
        float3 x = normalize(cross(pd, float3(0, 1, 0))), y = cross(x, pd);
        float2 s = rot2(0.45) * float2(dot(q, x), dot(q, y));
        float r = length(s), rg = length(float2(s.x, s.y * 3.6));
        if (r < 1.0) { float z = sqrt(1.0 - r * r); c = mix(float3(0.9, 0.55, 0.3), float3(0.5, 0.25, 0.3), 0.5 + 0.5 * sin(s.y * 13.0 + vnoise2(s * 4.0) * 3.0)) * max(dot(float3(s, z), normalize(float3(-0.7, 0.4, 0.5))), 0.02) * 1.3; }
        if (rg > 1.35 && rg < 2.3 && !(r < 1.0 && s.y > 0.0)) c = mix(c, float3(1.0, 0.8, 0.6) * (0.3 + 0.7 * vnoise2(float2(rg * 26.0, 1.0))), 0.6);
    }
    return c;
}
static float3 skyThere(float3 d, constant U& u, constant float4* hist) {      // a city of light on the inside of a sphere
    float la = asin(clamp(d.y, -1.0, 1.0)), lo = atan2(d.z, d.x);
    float2 p = float2(lo * 14.0 / PI * max(floor(cos(la) * 4.0) * 0.25, 0.25), la * 14.0 / PI) * 2.6;
    float2 id = floor(p), f = fract(p);
    float h = hash21(id);
    float2 q = f * (2.0 + floor(h * 3.0)), w = floor(q);
    float lamp = hash21(id * 7.0 + w), ev = ago(hist, length(d - float3(0.0, 0.0, -1.0)) * 0.6).x;
    float edge = smoothstep(0.03, 0.0, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
    float win = smoothstep(0.40, 0.30, max(abs(fract(q.x) - 0.5), abs(fract(q.y) - 0.5)));
    float3 warm = mix(float3(1.0, 0.55, 0.15), float3(0.2, 0.9, 0.8), step(0.72, hash21(id + 5.0)));
    float3 c = float3(0.022, 0.012, 0.014) + warm * win * step(0.45, lamp) * (0.10 + 0.55 * lamp * lamp + 1.0 * ev * step(0.7, lamp));
    c += float3(1.0, 0.6, 0.2) * edge * (0.12 + 0.9 * ev);
    float3 sd = normalize(float3(-0.3, 0.35, -0.9));
    c += float3(1.6, 1.1, 0.6) * (pow(max(dot(d, sd), 0.0), 700.0) * 6.0 + pow(max(dot(d, sd), 0.0), 9.0) * 0.30);
    return c;
}
fragment float4 fs_wormhole(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    const float B = 1.0;                                                     // throat radius
    float s = smoothstep(0.12, 0.88, u.phase);
    float l0 = mix(5.2, -4.6, s) + 0.10 * sin(u.time * 0.9);
    // camera sits on the +z axis of whichever side it is on, facing the way it travels
    float yaw = 0.35 * sin(u.time * 0.21) * (0.3 + abs(l0) * 0.14) + u.mouse.x, pit = 0.20 * sin(u.time * 0.17) + u.mouse.y * 0.8;
    float3 f = float3(sin(yaw) * cos(pit), sin(pit), -cos(yaw) * cos(pit));
    float roll = 0.3 * sin(u.time * 0.15) + s * 1.2;
    float3 r = normalize(cross(float3(sin(roll), cos(roll), 0.0), f)), up = cross(f, r);
    float3 rd = normalize(uv.x * r + uv.y * up + 1.15 * f);
    float3 er = float3(0, 0, 1);
    float vr = dot(rd, er);
    float3 tv = rd - er * vr;
    float tl = length(tv);
    float3 et = tl > 1e-5 ? tv / tl : float3(1, 0, 0);
    float R0 = sqrt(l0 * l0 + B * B), Lz = R0 * tl;
    float l = l0, v = vr, ph = 0.0, hug = 0.0;
    for (int i = 0; i < 130; i++) {
        float R2 = l * l + B * B;
        float dt = 0.045 + 0.050 * abs(l);
        float vh = v + 0.5 * dt * l * Lz * Lz / (R2 * R2);
        l += vh * dt;
        float N2 = l * l + B * B;
        v = vh + 0.5 * dt * l * Lz * Lz / (N2 * N2);
        ph += dt * 2.0 * Lz / (R2 + N2);
        hug += dt * exp(-l * l * 7.0);
        if (abs(l) > 26.0) break;
    }
    // the outward radial direction carries the exit bearing on either side
    float R = sqrt(l * l + B * B), sg = l > 0.0 ? 1.0 : -1.0;
    float3 e2 = er * cos(ph) + et * sin(ph), t2 = -er * sin(ph) + et * cos(ph);
    float3 d = normalize(e2 * v * sg + t2 * Lz / R);
    float3 col = l > 0.0 ? skyHere(d, u) : skyThere(d, u, hist);
    float3 rim = mix(float3(0.35, 0.55, 1.3), float3(1.3, 0.7, 0.25), s);
    col += rim * smoothstep(0.8, 4.5, hug) * (0.25 + 0.9 * u.kick + 0.6 * u.lead);
    col += rim * exp(-l0 * l0 * 3.0) * 0.12;
    return float4(col, 1.0);
}
