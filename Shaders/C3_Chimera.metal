// 30. CHIMERA - 147 456 mirrors on small motors. All are built alike and all follow the same rule: turn with
// the average of your neighbourhood, a little late. Part of the wall falls into step and part never does.
// That order and chaos can share one uniform crowd was only discovered in 2002.
static float4 chimTap(texture2d<float> t, float2 uv) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    return t.sample(smp, uv);
}
static float4 chimBlur(texture2d<float> src, uint2 g, float2 dir) {
    float2 sz = float2(float(src.get_width()), float(src.get_height())), uv = (float2(g) + 0.5) / sz;
    float4 s = float4(0.0);
    float w = 0.0;
    for (int i = -9; i <= 9; i++) {
        float x = float(i) * 2.2, k = exp(-x * x / 162.0);
        s += k * chimTap(src, uv + dir * x / sz); w += k;
    }
    return s / w;
}
kernel void chimera_x(texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) { dst.write(chimBlur(src, g, float2(1.0, 0.0)), g); }
kernel void chimera_y(texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) { dst.write(chimBlur(src, g, float2(0.0, 1.0)), g); }
// state: cos, sin of the angle, local order 0..1
kernel void chimera_step(constant U& u [[buffer(0)]], texture2d<float, access::read> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                         texture2d<float, access::read> mean [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    float2 p = float2(g);
    if (u.frame < 0.5) {                                                    // whirls of both senses, then noise
        float a = 0.0;
        for (int i = 0; i < 9; i++) {
            float f = float(i);
            float2 c = float2((gmod(f, 3.0) + 0.25 + 0.5 * hash11(f + 5.0)) / 3.0 * 512.0, (floor(f / 3.0) + 0.25 + 0.5 * hash11(f * 2.0 + 9.0)) / 3.0 * 288.0);
            a += ((i & 1) == 0 ? 1.0 : -1.0) * atan2(p.y - c.y, p.x - c.x);
        }
        a += 1.2 * (hash21(p + 0.5) - 0.5);
        dst.write(float4(cos(a), sin(a), 0.0, 1.0), g);
        return;
    }
    float2 c = src.read(g).xy, z = mean.read(g).xy;
    float lag = 1.05 + 0.20 * sin(u.beat * 0.13) + 0.05 * u.lead, cl = cos(lag), sl = sin(lag);
    float2 zl = float2(z.x * cl + z.y * sl, z.y * cl - z.x * sl);               // the mean, seen late
    // no two motors are quite alike: those in step do not notice, the others never settle
    float da = 0.13 * (0.75 + 0.32 * (hash21(p + 7.5) - 0.5) + (c.x * zl.y - c.y * zl.x) * 1.6);
    float2 n = float2(c.x * cos(da) - c.y * sin(da), c.y * cos(da) + c.x * sin(da));
    dst.write(float4(n / max(length(n), 1e-4), length(z), 1.0), g);
}
static float3 chimRoom(float3 r, constant U& u) {
    float3 a = neon(0.52 + 0.09 * u.chord), b = neon(0.92 + 0.09 * u.chord);
    float3 c = float3(0.012, 0.014, 0.030);
    float2 d1 = r.xy - float2(0.52, 0.30), d2 = r.xy - float2(-0.55, 0.12), d3 = r.xy - float2(0.02, -0.55);
    c += a * 3.2 * exp(-dot(d1, d1) * 11.0) + b * 2.4 * exp(-dot(d2, d2) * 13.0);
    c += float3(1.0, 0.80, 0.50) * (1.2 + 3.5 * u.kick) * exp(-dot(d3, d3) * 26.0);
    return c;
}
fragment float4 fs_chimera(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float, access::read> wall [[texture(0)]]) {
    float a = 0.42 * sin(u.time * 0.17) + u.mouse.x, tilt = 0.30 * cos(u.time * 0.13) + u.mouse.y;
    float dist = 1.75 + 0.95 * cos(u.time * 0.19);
    float3 ta = float3(0.62 * sin(u.time * 0.09), 0.26 * sin(u.time * 0.12), 0.0);
    float3 ro = ta + dist * float3(sin(a) * cos(tilt), sin(tilt), -cos(a) * cos(tilt)), rd = camRay(centred(in.uv, u.res), ro, ta, 0.10 * sin(u.time * 0.11), 1.9);
    float t = -ro.z / max(rd.z, 1e-3);
    float3 p = ro + rd * t;
    float2 q = float2(p.x, -p.y) * 144.0 + float2(256.0, 144.0);                 // one mirror = 1/144
    float2 id = floor(q), f = fract(q) - 0.5;
    float3 col = float3(0.004, 0.005, 0.010);
    if (id.x < 0.0 || id.y < 0.0 || id.x > 511.0 || id.y > 287.0) return float4(col, 1.0);
    float4 s = wall.read(uint2(id));
    float foot = t * 144.0 / (1.9 * u.res.y);                                // mirrors per pixel
    float3 n = normalize(float3(s.x * 0.42, s.y * 0.42, -1.0));              // every disc is tilted; the motor turns the tilt round
    float3 l = chimRoom(reflect(rd, n), u);
    float r = length(f), disc = smoothstep(0.47 + foot, 0.47 - foot, r);
    float bevel = smoothstep(0.33, 0.45, r) * disc;
    float3 mirror = l + bevel * chimRoom(normalize(reflect(rd, normalize(n + float3(f.x, -f.y, 0.0) * 1.6))), u) * 0.7;
    float calm = smoothstep(0.35, 0.85, s.z);
    mirror *= mix(float3(1.25, 0.75, 1.05), float3(1.0), calm);
    float ring = ago(hist, length(id - float2(256.0, 144.0)) * 0.0042).y;
    mirror += (1.0 - calm) * float3(0.95, 0.14, 0.42) * (0.05 + 0.5 * ring * ring) * smoothstep(0.2, 1.0, s.x);   // the undecided glow
    col = mix(col, mirror, disc * 0.96) * smoothstep(5.0, 1.5, t);
    return float4(col, 1.0);
}
