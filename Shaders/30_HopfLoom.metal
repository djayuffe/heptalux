// 3. HOPF LOOM - 1.5 million sparks threaded on the fibres of the Hopf fibration:
// great circles of a 4D sphere, turned in 4D and stereographically projected.
struct Spark { float3 pos; float3 col; };

static Spark loomSpark(uint id, constant U& u) {
    const uint PER = 1024u;
    uint fib = id / PER;
    float s = (float(id % PER) + hash11(float(id) * 0.137)) / float(PER);
    float f = float(fib);
    float fam = floor(gmod(f, 6.0));                       // six families of base curves
    float along = floor(f / 6.0) / 244.0 * TAU;
    float t = u.time;
    // base curve on S2: rippling latitude bands
    float lobes = 3.0 + floor(gmod(floor(u.beat / 16.0), 4.0));
    float eta = 0.35 + fam * 0.46 + 0.26 * sin(along * lobes + t * 0.7 + fam) * (0.6 + 0.4 * sin(t * 0.31));
    float phi = along + t * 0.12 * (gmod(fam, 2.0) < 0.5 ? 1.0 : -1.0);
    float xi = s * TAU;
    float c = cos(eta * 0.5), k = sin(eta * 0.5);
    float4 q = float4(c * cos(xi + phi), c * sin(xi + phi), k * cos(xi), k * sin(xi));
    q.xw = rot2(t * 0.23) * q.xw;
    q.yz = rot2(t * 0.17 + 0.6) * q.yz;
    float3 p = q.xyz / (1.055 - q.w);
    // each spark shimmers off its thread, more on the kick
    float3 j = float3(hash11(float(id) + 0.3), hash11(float(id) + 7.7), hash11(float(id) + 3.1)) - 0.5;
    float loose = pow(hash11(float(id) * 0.77), 14.0);
    p += j * (0.005 + 0.9 * loose * (0.25 + u.kick)) * (0.5 + 0.5 * length(p));
    // light pulses race along the fibres
    float pulse = pow(0.5 + 0.5 * cos(xi * 2.0 - t * 3.0 + fam * 1.1 + along * 2.0), 14.0);
    float3 h = neon(fam * 0.105 + 0.55 + 0.10 * sin(along + t * 0.4));
    Spark o;
    o.pos = p;
    o.col = h * h * (0.32 + 3.4 * pulse * (0.55 + 0.9 * u.lead + 0.6 * u.arp)) + float3(0.9, 0.8, 1.0) * pulse * 0.5;
    return o;
}

struct PV { float4 pos [[position]]; float size [[point_size]]; float3 col; };

// Clip position + point size + energy-conserving colour; includes depth of field.
static PV loomProject(Spark s, constant U& u) {
    float a = u.time * 0.15 + u.mouse.x * 2.0;
    float el = 0.35 * sin(u.time * 0.19) + u.mouse.y;
    float3 ro = 5.6 * float3(sin(a) * cos(el), sin(el), cos(a) * cos(el));
    float3 f = normalize(-ro), r = normalize(cross(float3(0, 1, 0), f)), up = cross(f, r);
    float3 d = s.pos - ro;
    float z = dot(d, f);
    PV o;
    if (z < 0.25) { o.pos = float4(0.0, 0.0, -2.0, 1.0); o.size = 1.0; o.col = float3(0.0); return o; }
    float zoom = 2.15;
    float2 xy = float2(dot(d, r), dot(d, up)) * zoom / z;
    float px = u.res.y / 1080.0;
    float focus = 4.6;
    float size = clamp((1.5 + 14.0 * abs(z - focus) / z * 0.32) * px, 1.3, 22.0);
    o.pos = float4(shake(float2(xy.x * u.res.y / u.res.x, xy.y), u), 0.5, 1.0);
    o.size = size;
    o.col = s.col * 1.35 * px * px / (size * size) * min(8.0 / (z * z), 2.0) * smoothstep(0.0, 1.3, length(s.pos)) * smoothstep(0.25, 1.2, z);
    return o;
}
vertex PV vs_loom(uint id [[vertex_id]], constant U& u [[buffer(0)]]) { return loomProject(loomSpark(id, u), u); }
fragment float4 fs_loom(PV in [[stage_in]], float2 pc [[point_coord]]) {
    float d = length(pc - 0.5) * 2.0;
    return float4(in.col * smoothstep(1.0, 0.7, d) * 1.4, 1.0);
}
fragment float4 fs_loombg(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 p = centred(in.uv, u.res);
    float g = exp(-dot(p, p) * 0.9);
    float3 c = float3(0.012, 0.010, 0.035) * g + float3(0.02, 0.004, 0.03) * g * u.kick;
    return float4(c, 1.0);
}
