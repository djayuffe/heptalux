// 9. INK STORM - a real incompressible fluid (advect, curl, pressure solve), stirred by
// the drums and shaded as wet, iridescent ink. Velocity is in screen heights per second.
constant float INK_DT = 0.0083333;

static float4 inkTap(texture2d<float> t, float2 uv) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    return t.sample(smp, uv);
}
static float2 inkNozzle(int i, constant U& u) {
    float a = float(i) * TAU / 5.0 + u.time * 0.55;
    float r = 0.30 + 0.09 * sin(u.time * 0.8 + float(i) * 2.0);
    return float2(cos(a) * r * 1.35, sin(a) * r);
}
kernel void ink_velocity(constant U& u [[buffer(0)]], texture2d<float> vel [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                         uint2 g [[thread_position_in_grid]]) {
    float2 sz = float2(float(dst.get_width()), float(dst.get_height()));
    if (u.frame < 0.5) { dst.write(float4(0.0), g); return; }
    float asp = sz.x / sz.y;
    float2 uv = (float2(g) + 0.5) / sz, px = 1.0 / sz;
    float2 v = inkTap(vel, uv).xy;
    v = inkTap(vel, uv - v * INK_DT * float2(1.0 / asp, 1.0)).xy * 0.9992;
    // vorticity confinement
    float cl[5];
    for (int i = 0; i < 5; i++) {
        float2 o = i == 0 ? float2(0.0) : i == 1 ? float2(px.x, 0.0) : i == 2 ? float2(-px.x, 0.0) : i == 3 ? float2(0.0, px.y) : float2(0.0, -px.y);
        float2 c = uv + o * 1.5;
        cl[i] = inkTap(vel, c + float2(px.x, 0.0)).y - inkTap(vel, c - float2(px.x, 0.0)).y
              - inkTap(vel, c + float2(0.0, px.y)).x + inkTap(vel, c - float2(0.0, px.y)).x;
    }
    float2 eta = float2(abs(cl[1]) - abs(cl[2]), abs(cl[3]) - abs(cl[4]));
    eta /= length(eta) + 1e-4;
    v += 5.0 * INK_DT * float2(eta.y, -eta.x) * clamp(cl[0], -2.0, 2.0);
    // nozzles fire on the kick, the whole pool twists on the snare
    float2 p = float2((uv.x - 0.5) * asp, uv.y - 0.5);
    for (int i = 0; i < 5; i++) {
        float2 c = inkNozzle(i, u), d = p - c;
        float2 dir = normalize(float2(-c.y, c.x) - c * (0.8 + 0.5 * sin(u.time * 0.6 + float(i))));
        v += dir * exp(-dot(d, d) * 700.0) * INK_DT * (3.0 + 34.0 * u.kick);
    }
    float r2 = dot(p, p);
    float side = gmod(floor(u.beat * 0.5), 2.0) < 0.5 ? 1.0 : -1.0;
    v += float2(-p.y, p.x) * exp(-r2 * 9.0) * side * u.snare * INK_DT * 14.0;
    v += u.mouse * exp(-r2 * 20.0) * INK_DT * 3.0;
    float2 edge = smoothstep(float2(0.0), float2(0.02), uv) * smoothstep(float2(0.0), float2(0.02), 1.0 - uv);
    v *= edge.x * edge.y;
    dst.write(float4(clamp(v.x, -3.0, 3.0), clamp(v.y, -3.0, 3.0), 0.0, 1.0), g);
}
kernel void ink_divergence(texture2d<float> vel [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) {
    float2 px = float2(1.0 / float(dst.get_width()), 1.0 / float(dst.get_height()));
    float2 uv = (float2(g) + 0.5) * px;
    float d = inkTap(vel, uv + float2(px.x, 0.0)).x - inkTap(vel, uv - float2(px.x, 0.0)).x
            + inkTap(vel, uv + float2(0.0, px.y)).y - inkTap(vel, uv - float2(0.0, px.y)).y;
    dst.write(float4(d * 0.5, 0.0, 0.0, 1.0), g);
}
kernel void ink_jacobi(texture2d<float> prs [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], texture2d<float> div [[texture(2)]],
                       uint2 g [[thread_position_in_grid]]) {
    float2 px = float2(1.0 / float(dst.get_width()), 1.0 / float(dst.get_height()));
    float2 uv = (float2(g) + 0.5) * px;
    float s = inkTap(prs, uv + float2(px.x, 0.0)).x + inkTap(prs, uv - float2(px.x, 0.0)).x
            + inkTap(prs, uv + float2(0.0, px.y)).x + inkTap(prs, uv - float2(0.0, px.y)).x;
    dst.write(float4((s - inkTap(div, uv).x) * 0.25, 0.0, 0.0, 1.0), g);
}
kernel void ink_project(texture2d<float> vel [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], texture2d<float> prs [[texture(2)]],
                        uint2 g [[thread_position_in_grid]]) {
    float2 px = float2(1.0 / float(dst.get_width()), 1.0 / float(dst.get_height()));
    float2 uv = (float2(g) + 0.5) * px;
    float2 gr = float2(inkTap(prs, uv + float2(px.x, 0.0)).x - inkTap(prs, uv - float2(px.x, 0.0)).x,
                       inkTap(prs, uv + float2(0.0, px.y)).x - inkTap(prs, uv - float2(0.0, px.y)).x);
    dst.write(float4(inkTap(vel, uv).xy - gr * 0.5, 0.0, 1.0), g);
}
// Catmull-Rom in nine bilinear taps, clamped: keeps filaments sharp where bilinear advection smears them.
static float3 inkSharp(texture2d<float> t, float2 uv) {
    float2 sz = float2(float(t.get_width()), float(t.get_height()));
    float2 x = uv * sz, c = floor(x - 0.5) + 0.5, f = x - c;
    float2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f)), w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
    float2 w2 = f * (0.5 + f * (2.0 - 1.5 * f)), w3 = f * f * (-0.5 + 0.5 * f), w12 = w1 + w2;
    float2 p0 = (c - 1.0) / sz, p3 = (c + 2.0) / sz, p12 = (c + w2 / w12) / sz;
    float3 m = inkTap(t, p12).xyz;
    float3 a = inkTap(t, float2(p12.x, p0.y)).xyz, b = inkTap(t, float2(p0.x, p12.y)).xyz;
    float3 d = inkTap(t, float2(p3.x, p12.y)).xyz, e = inkTap(t, float2(p12.x, p3.y)).xyz;
    float3 s = m * w12.x * w12.y + a * w12.x * w0.y + b * w0.x * w12.y + d * w3.x * w12.y + e * w12.x * w3.y;
    s += inkTap(t, p0).xyz * w0.x * w0.y + inkTap(t, float2(p3.x, p0.y)).xyz * w3.x * w0.y;
    s += inkTap(t, float2(p0.x, p3.y)).xyz * w0.x * w3.y + inkTap(t, p3).xyz * w3.x * w3.y;
    float3 lo = min(m, min(min(a, b), min(d, e))), hi = max(m, max(max(a, b), max(d, e)));
    return clamp(s, lo, hi);
}
kernel void ink_dye(constant U& u [[buffer(0)]], texture2d<float> dye [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                    texture2d<float> vel [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    float2 sz = float2(float(dst.get_width()), float(dst.get_height()));
    if (u.frame < 0.5) { dst.write(float4(0.0), g); return; }
    float asp = sz.x / sz.y;
    float2 uv = (float2(g) + 0.5) / sz;
    float2 v = inkTap(vel, uv).xy;
    float2 mid = uv - 0.5 * v * INK_DT * float2(1.0 / asp, 1.0);
    v = inkTap(vel, mid).xy;
    float3 c = inkSharp(dye, uv - v * INK_DT * float2(1.0 / asp, 1.0)) * 0.9982;
    float2 p = float2((uv.x - 0.5) * asp, uv.y - 0.5);
    for (int i = 0; i < 5; i++) {
        float2 d = p - inkNozzle(i, u);
        float3 h = neon(float(i) * 0.2 + 0.08 * u.chord + u.time * 0.015);
        c += h * h * exp(-dot(d, d) * 1500.0) * INK_DT * (4.0 + 42.0 * u.kick);
    }
    dst.write(float4(min(c, float3(4.0)), 1.0), g);
}
fragment float4 fs_ink(VOut in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> dye [[texture(0)]], texture2d<float> vel [[texture(1)]]) {
    float2 uv = 0.5 + (in.uv - 0.5) * (0.90 - 0.02 * u.kick);
    float2 px = float2(1.3 / float(dye.get_width()), 1.3 / float(dye.get_height()));
    float3 c = inkTap(dye, uv).xyz;
    float3 w = float3(0.4, 0.4, 0.4);
    float hx = dot(inkTap(dye, uv + float2(px.x, 0.0)).xyz - inkTap(dye, uv - float2(px.x, 0.0)).xyz, w);
    float hy = dot(inkTap(dye, uv + float2(0.0, px.y)).xyz - inkTap(dye, uv - float2(0.0, px.y)).xyz, w);
    float3 n = normalize(float3(-hx, -hy, 0.10));
    float a = u.time * 0.4;
    float3 l = normalize(float3(cos(a), sin(a), 0.8));
    float dif = 0.35 + 0.75 * max(dot(n, l), 0.0);
    float spc = pow(max(dot(n, normalize(l + float3(0, 0, 1))), 0.0), 70.0);
    float thick = dot(c, w);
    float3 film = 0.5 + 0.5 * cos(TAU * (thick * 1.6 + n.x * 0.4) * float3(1.0, 1.2, 1.45) + float3(0.0, 1.0, 2.2));
    float3 deep = c * exp(-thick * 0.75) * 1.05;                        // thick ink saturates and darkens
    float3 col = deep * dif + spc * smoothstep(0.03, 0.4, thick) * (0.5 + film) * 0.9;
    col += film * (1.0 - n.z) * smoothstep(0.02, 0.3, thick) * 0.35;
    float sp = length(inkTap(vel, uv).xy);
    col += deep * sp * 0.6 + float3(0.006, 0.007, 0.016);
    return float4(col, 1.0);
}
