// 40. TAILS OF TOMORROW - comets whose tails lie ahead of them. Each tail is the comet's own future, computed anew every frame
// around three moving suns. The comets know the suns' plans, but not the music: every beat pushes them, and at that
// moment all three thousand futures are wrong and change at once.
constant int TAILN = 128;
struct Comet { float4 pos, vel; };                                           // w: age, hue
static float3 tailSun(int j, float t) {
    float a = t * 0.31 + float(j) * TAU / 3.0;
    return float3(1.55 * cos(a), 0.55 * sin(t * 0.43 + float(j) * 2.1), 1.55 * sin(a)) * (1.0 + 0.18 * sin(t * 0.27 + float(j)));
}
static float3 tailPull(float3 x, float3 a, float3 b, float3 c) {
    float3 p = a - x, q = b - x, r = c - x;
    return x * -0.16 + p * (0.55 * pow(dot(p, p) + 0.012, -1.5)) + q * (0.55 * pow(dot(q, q) + 0.012, -1.5)) + r * (0.55 * pow(dot(r, r) + 0.012, -1.5));
}
static Comet tailBorn(float id, float n) {
    float a = hash11(id * 1.7 + n) * TAU, z = (hash11(id * 2.3 + n * 3.1 + 5.0) - 0.5), r = 2.0 + 1.9 * hash11(id * 3.1 + n * 1.3 + 9.0);
    Comet c;
    c.pos = float4(r * cos(a), z * 1.6, r * sin(a), 0.0);
    c.vel = float4(float3(-sin(a), (hash11(id + n + 77.0) - 0.5) * 0.7, cos(a)) * sqrt(1.6 / r) * (0.75 + 0.4 * hash11(id * 5.1 + n)), hash11(id * 7.7));
    return c;
}
kernel void tail_move(constant U& u [[buffer(0)]], device Comet* co [[buffer(1)]], uint i [[thread_position_in_grid]]) {
    Comet c = co[i];
    if (u.frame < 1.0) c = tailBorn(float(i), 0.0);
    float dt = 1.0 / 120.0, now = floor(u.beat), before = floor(u.beat - dt * u.bpm / 60.0);
    float3 x = c.pos.xyz, v = c.vel.xyz, a = tailSun(0, u.time), b = tailSun(1, u.time), s = tailSun(2, u.time);
    if (now > before && now > 7.5) {                                         // the beat nobody foresaw
        float k = gmod(now, 4.0), r = length(x) + 0.2;
        float3 d = k < 0.5 ? x / r * 0.42 : k < 1.5 ? float3(0.0, x.z > 0.0 ? 0.40 : -0.40, 0.0) : k < 2.5 ? -x / r * 0.42 : float3(-x.z, 0.0, x.x) / r * -0.35;
        v += d;
    }
    v += tailPull(x, a, b, s) * dt;
    x += v * dt;
    float near = min(length(x - a), min(length(x - b), length(x - s)));
    c.pos = float4(x, c.pos.w + dt); c.vel.xyz = v;
    if (near < 0.10 || dot(x, x) > 36.0 || c.pos.w > 4.0 + 6.0 * hash11(float(i) * 9.1)) c = tailBorn(float(i), floor(u.time * 7.0) + 1.0);
    co[i] = c;
}
kernel void tail_foresee(constant U& u [[buffer(0)]], const device Comet* co [[buffer(1)]], device float4* path [[buffer(2)]], uint i [[thread_position_in_grid]]) {
    Comet c = co[i];
    float3 x = c.pos.xyz, v = c.vel.xyz;
    float dt = 0.020, alive = smoothstep(0.0, 0.5, c.pos.w) * smoothstep(0.0, 0.7, 4.0 + 6.0 * hash11(float(i) * 9.1) - c.pos.w);
    for (int k = 0; k < TAILN; k++) {
        path[int(i) * TAILN + k] = float4(x, alive);
        if (alive <= 0.0 && k > 0) continue;
        float t = u.time + float(k) * dt;
        float3 a = tailSun(0, t), b = tailSun(1, t), s = tailSun(2, t);
        v += tailPull(x, a, b, s) * dt;
        x += v * dt;
        if (min(length(x - a), min(length(x - b), length(x - s))) < 0.10) alive = 0.0;       // this one ends in a sun
    }
}
struct TailEye { float3 ro, r, up, f; };
static TailEye tailEye(constant U& u) {
    float bar = u.beat / 4.0, a = 0.3 + u.st * 0.10 + u.mouse.x * 3.0, e = 0.42 + 0.30 * sin(u.st * 0.17) + u.mouse.y, d = 7.4 - 2.6 * smoothstep(3.0, 8.0, bar) + 1.8 * smoothstep(11.0, 13.0, bar) - 1.2 * smoothstep(15.0, 19.0, bar);
    TailEye o;
    o.ro = d * float3(cos(e) * cos(a), sin(e), cos(e) * sin(a));
    o.f = -normalize(o.ro);
    o.r = normalize(cross(o.f, float3(0.0, 1.0, 0.0)));
    o.up = cross(o.r, o.f);
    return o;
}
vertex PV vs_tails(uint vid [[vertex_id]], constant U& u [[buffer(0)]], const device float4* path [[buffer(3)]], const device Comet* co [[buffer(6)]]) {
    int body = int(vid) / ((TAILN - 1) * 2), rest = int(vid) - body * (TAILN - 1) * 2, k = rest / 2 + rest % 2, seg = rest / 2;
    TailEye e = tailEye(u);
    float4 p = path[body * TAILN + k];
    float3 w = p.xyz - e.ro;
    float z = dot(w, e.f), far = float(k) / float(TAILN), hue = co[body].vel.w;
    bool ok = z > 0.15 && path[body * TAILN + seg].w > 0.0 && path[body * TAILN + seg + 1].w > 0.0;
    PV o;
    o.pos = ok ? float4(dot(w, e.r) * 1.7 / z * u.res.y / u.res.x, dot(w, e.up) * 1.7 / z, 0.5, 1.0) : float4(0.0, 0.0, -1.0, 1.0);
    if (ok) o.pos.xy = shake(o.pos.xy, u);
    o.size = 1.0;
    float sure = pow(1.0 - far, 1.6), shock = u.beat > 7.5 ? u.kick : 0.0;
    float3 warm = mix(float3(1.0, 0.50, 0.10), float3(1.0, 0.28, 0.05), hue), cold = mix(float3(0.75, 0.03, 0.06), float3(0.40, 0.02, 0.22), hue) + float3(0.0, 0.35, 0.8) * shock * 0.7;
    o.col = (mix(cold, warm, sure) * (0.010 + 0.060 * sure) * (1.0 + 3.0 * shock * far) + (k < 2 ? float3(1.0, 0.9, 0.7) * 1.4 : float3(0.0))) * p.w * min(3.0 / z, 2.0) * u.res.y / 1080.0;
    return o;
}
fragment float4 fs_tails(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    TailEye e = tailEye(u);
    float2 q = centred(in.uv, u.res);
    float3 rd = normalize(q.x * e.r + q.y * e.up + 1.7 * e.f), col = float3(0.004, 0.005, 0.012) + float3(0.006, 0.007, 0.012) * fbm3(rd * 3.0);
    for (int j = 0; j < 3; j++) {
        float3 w = tailSun(j, u.time) - e.ro;
        float b = dot(w, rd), d2 = max(dot(w, w) - b * b, 0.0);
        if (b > 0.0) col += float3(1.0, 0.62, 0.28) * (0.0030 / (d2 + 0.0012) * smoothstep(0.3, 0.0, d2) + 0.010 / (d2 + 0.06)) * (0.8 + 0.6 * u.bass);
    }
    return float4(col, 1.0);
}
