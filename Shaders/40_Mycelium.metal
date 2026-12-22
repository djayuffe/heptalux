// 4. MYCELIUM - a million slime-mould agents in three rival species,
// lit as wet embossed metal.
struct Agent { float2 pos; float ang; float kind; };

static float3 mycoTaste(float kind) {
    return kind < 0.5 ? float3(1.0, -0.55, -0.35) : (kind < 1.5 ? float3(-0.35, 1.0, -0.55) : float3(-0.55, -0.35, 1.0));
}
static uint2 mycoWrap(float2 p, float2 sz) { return uint2(p - sz * floor(p / sz)) % uint2(sz); }

kernel void myco_agents(constant U& u [[buffer(0)]], device Agent* ag [[buffer(1)]], device atomic_uint* dep [[buffer(2)]],
                        texture2d<float, access::read> trail [[texture(0)]], uint id [[thread_position_in_grid]]) {
    float2 sz = float2(float(trail.get_width()), float(trail.get_height()));
    Agent a = ag[id];
    float fid = float(id);
    if (u.frame < 0.5) {
        // seed: three spiral arms aimed at the middle
        float h = hash11(fid * 0.731), h2 = hash11(fid * 0.377 + 5.0);
        a.kind = floor(fid - 3.0 * floor(fid / 3.0));
        float r = sqrt(h) * sz.x * 0.62;
        float th = a.kind * TAU / 3.0 + h2 * 2.3 + h * 5.0;
        a.pos = sz * 0.5 + r * float2(cos(th), sin(th));
        a.ang = th + PI * 0.65;
    }
    float swing = 0.5 + 0.5 * sin(u.time * 0.23 + a.kind * 2.0 + u.chord * 1.3);
    float sa = mix(0.35, 0.80, swing), sd = mix(5.0, 11.0, swing), ta = 0.55;
    float3 w = mycoTaste(a.kind);
    float2 f0 = float2(cos(a.ang), sin(a.ang));
    float2 f1 = float2(cos(a.ang + sa), sin(a.ang + sa));
    float2 f2 = float2(cos(a.ang - sa), sin(a.ang - sa));
    // tasting saturates, so crowded veins stop recruiting and the net stays fine
    float3 cap = float3(0.55);
    float c = dot(min(trail.read(mycoWrap(a.pos + f0 * sd, sz)).xyz, cap), w);
    float l = dot(min(trail.read(mycoWrap(a.pos + f1 * sd, sz)).xyz, cap), w);
    float r = dot(min(trail.read(mycoWrap(a.pos + f2 * sd, sz)).xyz, cap), w);
    a.ang += (hash11(gmod(fid * 1.37 + u.frame * 3.11, 9973.0)) - 0.5) * 0.35;
    float rnd = hash21(float2(gmod(fid, 4099.0) + u.frame * 0.618, floor(fid / 4099.0) + gmod(u.frame, 977.0)));
    if (c >= l && c >= r) { }
    else if (c < l && c < r) a.ang += (rnd < 0.5 ? -ta : ta);
    else a.ang += (l > r ? ta : -ta) * (0.5 + rnd);
    // the beat sends a shock ring out from the centre
    float2 q = a.pos - sz * 0.5;
    float qr = length(q) + 1.0;
    float ring = fract(u.beat * 0.25) * sz.x * 0.75;
    float hit = exp(-abs(qr - ring) * 0.05) * 1.6;
    a.pos += float2(cos(a.ang), sin(a.ang)) * (1.05 + 0.7 * u.kick) + q / qr * hit;
    a.pos -= sz * floor(a.pos / sz);
    ag[id] = a;
    uint2 g = mycoWrap(a.pos, sz);
    atomic_fetch_add_explicit(&dep[(g.y * uint(sz.x) + g.x) * 3u + uint(a.kind)], 1u, memory_order_relaxed);
}

kernel void myco_diffuse(constant U& u [[buffer(0)]], device atomic_uint* dep [[buffer(2)]],
                         texture2d<float, access::read> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]],
                         uint2 g [[thread_position_in_grid]]) {
    int2 sz = int2(int(src.get_width()), int(src.get_height()));
    float3 s = float3(0.0);
    if (u.frame > 0.5) {
        for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
            int2 q = (int2(g) + int2(x, y) + sz) % sz;
            float wt = (x == 0 ? 2.0 : 1.0) * (y == 0 ? 2.0 : 1.0) / 16.0;
            s += src.read(uint2(q)).xyz * wt;
        }
    }
    uint b = (g.y * uint(sz.x) + g.x) * 3u;
    float3 d = float3(float(atomic_exchange_explicit(&dep[b], 0u, memory_order_relaxed)),
                      float(atomic_exchange_explicit(&dep[b + 1u], 0u, memory_order_relaxed)),
                      float(atomic_exchange_explicit(&dep[b + 2u], 0u, memory_order_relaxed)));
    s = min(s * 0.90 + d * 0.10, float3(6.0));
    dst.write(float4(s, 1.0), g);
}

static float mycoHeight(float3 t) { float s = t.x + t.y + t.z; return s / (s + 0.55); }

fragment float4 fs_myco(VOut in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> trail [[texture(0)]]) {
    constexpr sampler smp(filter::linear, address::repeat);
    float2 p = centred(in.uv, u.res);
    // slow drifting close-up
    float zoom = 0.62 + 0.22 * sin(u.time * 0.19) - 0.03 * u.kick;
    p = rot2(0.25 * sin(u.time * 0.11)) * p * zoom;
    float2 asp = float2(9.0 / 16.0, 1.0);
    float2 uv = 0.5 + 0.5 * p * asp + 0.10 * float2(sin(u.time * 0.13), cos(u.time * 0.17)) + u.mouse * 0.2;
    float2 px = float2(1.0 / float(trail.get_width()), 1.0 / float(trail.get_height()));
    float3 t = trail.sample(smp, uv).xyz;
    float h = mycoHeight(t);
    float hx = mycoHeight(trail.sample(smp, uv + float2(px.x, 0.0)).xyz) - mycoHeight(trail.sample(smp, uv - float2(px.x, 0.0)).xyz);
    float hy = mycoHeight(trail.sample(smp, uv + float2(0.0, px.y)).xyz) - mycoHeight(trail.sample(smp, uv - float2(0.0, px.y)).xyz);
    float3 n = normalize(float3(-hx * 2.2, -hy * 2.2, 0.55));
    float3 wsum = t * t / max(dot(t, t), 1e-5);
    float3 base = wsum.x * float3(1.0, 0.52, 0.10) + wsum.y * float3(0.04, 0.72, 0.68) + wsum.z * float3(0.92, 0.08, 0.42);
    float la = u.time * 0.5;
    float3 l1 = normalize(float3(cos(la), sin(la), 0.75)), l2 = normalize(float3(-cos(la * 0.7), sin(la * 0.9), 0.5));
    float3 v = float3(0, 0, 1);
    float s1 = pow(max(dot(n, normalize(l1 + v)), 0.0), 60.0), s2 = pow(max(dot(n, normalize(l2 + v)), 0.0), 24.0);
    float dif = max(dot(n, l1), 0.0);
    float3 c = base * h * (0.10 + 0.75 * dif * dif);
    c += h * (s1 * mix(base, float3(1.0), 0.5) * 2.2 + s2 * base * 0.9);
    c += base * base * pow(h, 5.0) * (0.4 + 1.8 * u.kick + 1.4 * u.bass);              // hot cores
    c += float3(0.010, 0.006, 0.025) * (1.0 - h);
    return float4(c, 1.0);
}
