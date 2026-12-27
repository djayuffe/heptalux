// 3. HOPF LOOM - 1.5 million sparks threaded on the fibres of the Hopf fibration:
// great circles of a 4D sphere, turned in 4D and stereographically projected.
struct Spark { float3 pos; float3 col; };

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
