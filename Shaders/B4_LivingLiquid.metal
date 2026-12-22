// 27. LIVING LIQUID - an active nematic: a liquid crystal whose rods push on the fluid they float
// in. It tears itself into turbulence, and pairs of half-turn defects are born, race and annihilate.
// Three solver steps per 120 Hz tick. Beris-Edwards dynamics for the order tensor Q, coupled to an incompressible flow.
static float2 nemTap(texture2d<float> t, float2 uv) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    return t.sample(smp, uv).xy;
}
kernel void nematic_force(constant U& u [[buffer(0)]], texture2d<float> vel [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                          texture2d<float> Q [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    float2 sz = float2(float(dst.get_width()), float(dst.get_height())), px = 1.0 / sz, uv = (float2(g) + 0.5) * px;
    if (u.frame < 0.5) { dst.write(float4(0.0), g); return; }
    float2 X = float2(px.x, 0.0), Y = float2(0.0, px.y);
    float2 dx = (nemTap(Q, uv + X * 1.5) - nemTap(Q, uv - X * 1.5)) * sz.y / 3.0, dy = (nemTap(Q, uv + Y * 1.5) - nemTap(Q, uv - Y * 1.5)) * sz.y / 3.0;
    float2 f = -float2(dx.x + dy.y, dx.y - dy.x);                             // - div Q: extensile rods push outwards
    float2 v = float2(0.0), m = float2(0.0);
    for (int i = 0; i < 4; i++) {                                             // viscosity: a tent that removes grid-scale ripples, plus a wider one
        float2 o = px * float2((i & 1) == 0 ? -1.0 : 1.0, i < 2 ? -1.0 : 1.0);
        v += 0.25 * nemTap(vel, uv + o * 0.5);
        m += 0.25 * nemTap(vel, uv + o * 2.5);
    }
    v = mix(v, m, 0.35);
    float act = 0.0062 * (0.70 + 1.5 * u.kick + 0.6 * u.bass);
    v += INK_DT * (act * f - 0.5 * v) + u.mouse * exp(-dot(uv - 0.5, uv - 0.5) * 60.0) * INK_DT * 4.0;
    float2 e = smoothstep(float2(0.0), float2(0.03), uv) * smoothstep(float2(0.0), float2(0.03), 1.0 - uv);
    dst.write(float4(clamp(v, float2(-2.0), float2(2.0)) * e.x * e.y, 0.0, 1.0), g);
}
kernel void nematic_order(constant U& u [[buffer(0)]], texture2d<float> Q [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                          texture2d<float> vel [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    float2 sz = float2(float(dst.get_width()), float(dst.get_height())), px = 1.0 / sz, uv = (float2(g) + 0.5) * px;
    if (u.frame < 0.5) {
        float a = 0.5 * PI + 1.1 * (fbm3(float3(uv * 7.0, 1.0)) - 0.5) + 0.25 * sin(uv.x * 40.0);
        dst.write(float4(cos(2.0 * a), sin(2.0 * a), 0.0, 1.0), g);
        return;
    }
    float2 X = float2(px.x, 0.0), Y = float2(0.0, px.y), v = nemTap(vel, uv);
    float2 b = uv - v * INK_DT * float2(sz.y / sz.x, 1.0), q = nemTap(Q, b);
    float2 vx = (nemTap(vel, uv + X) - nemTap(vel, uv - X)) * sz.y * 0.5, vy = (nemTap(vel, uv + Y) - nemTap(vel, uv - Y)) * sz.y * 0.5;
    float w = 0.5 * (vx.y - vy.x);                                            // half the vorticity turns the rods
    float2 E = float2(0.5 * (vx.x - vy.y), 0.5 * (vx.y + vy.x));              // strain aligns them
    float2 lap = nemTap(Q, b + X) + nemTap(Q, b - X) + nemTap(Q, b + Y) + nemTap(Q, b - Y) - 4.0 * q;
    float2 dq = float2(-2.0 * w * q.y, 2.0 * w * q.x) + 0.8 * E + 6.0 * q * (1.0 - dot(q, q));
    q += INK_DT * dq + 0.17 * lap;                                            // elasticity
    float l = length(q);
    if (l > 1.2) q *= 1.2 / l;
    dst.write(float4(q, 0.0, 1.0), g);
}
fragment float4 fs_liquid(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float> Q [[texture(0)]], texture2d<float> vel [[texture(1)]]) {
    float2 uv = 0.5 + (in.uv - 0.5) * (0.66 + 0.08 * sin(u.time * 0.13)) + 0.03 * float2(sin(u.time * 0.09), cos(u.time * 0.11));
    float2 asp = float2(9.0 / 16.0, 1.0);
    float2 q = nemTap(Q, uv);
    float S = length(q), th = 0.5 * atan2(q.y, q.x);
    float2 dir = float2(cos(th), sin(th));
    // line integral convolution: smear noise along the rods, both ways
    float sum = 0.0, wt = 0.0;
    for (int k = 0; k < 2; k++) {
        float2 p = uv, d = k == 0 ? dir : -dir;
        for (int i = 0; i < 11; i++) {
            float w = 1.0 - float(i) / 11.0;
            sum += w * vnoise2(p * float2(1.7778, 1.0) * 250.0); wt += w;
            p += d * asp * 0.0030;
            float2 s = nemTap(Q, p);
            float a = 0.5 * atan2(s.y, s.x);
            float2 e = float2(cos(a), sin(a));
            d = dot(e, d) < 0.0 ? -e : e;
        }
    }
    float lic = clamp((sum / wt - 0.5) * 3.4 + 0.5, 0.0, 1.0);
    // satin: threads shine where they run across the light
    float la = u.time * 0.35;
    float2 l1 = float2(cos(la), sin(la)), l2 = float2(cos(la * 0.7 + 2.0), sin(la * 0.7 + 2.0));
    float c1 = dot(dir, l1), c2 = dot(dir, l2);
    float s1 = pow(max(1.0 - c1 * c1, 0.0), 7.0), s2 = pow(max(1.0 - c2 * c2, 0.0), 14.0);
    float3 h = neon(th / PI + 0.03 * u.time + 0.06 * u.chord), base = mix(h * h, float3(0.55, 0.30, 0.75), 0.25);
    float3 c = base * (0.05 + 0.32 * lic) + base * s1 * (0.10 + 0.75 * lic) + float3(1.0, 0.92, 0.85) * s2 * lic * lic * 0.75;
    c *= smoothstep(0.05, 0.75, S);
    // topological charge from the winding of Q: +1/2 comets hot, -1/2 trefoils cold
    float2 px = float2(1.0 / float(Q.get_width()), 1.0 / float(Q.get_height())) * 1.5;
    float2 qx = nemTap(Q, uv + float2(px.x, 0.0)) - nemTap(Q, uv - float2(px.x, 0.0)), qy = nemTap(Q, uv + float2(0.0, px.y)) - nemTap(Q, uv - float2(0.0, px.y));
    float D = qx.x * qy.y - qx.y * qy.x;
    float r = length((uv - 0.5) / asp), beat = ago(hist, r * 0.7).x;
    c += (float3(1.6, 0.55, 0.10) * smoothstep(0.05, 0.6, D) + float3(0.10, 0.55, 1.7) * smoothstep(0.05, 0.6, -D)) * (0.5 + 2.6 * beat);
    c += base * length(nemTap(vel, uv)) * 0.35 * lic;
    return float4(c, 1.0);
}
