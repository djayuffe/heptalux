// 12. BEAT TUNNEL - the last three seconds of the score as architecture. Every block in
// the wall listens to one instrument, delayed by its distance from the camera.
static float2 tunnelPath(float z) { return float2(1.1 * sin(z * 0.11), 0.8 * cos(z * 0.083)); }
constant float HALL_SEG = 26.0;
constant float HALL_ZS = 0.62;
constant float HALL_RAD = 2.35;
struct Hall { float d; float stp; float level; float ch; };

// rd: where the ray is heading. Blocks differ from cell to cell, so a step ends at the latest exactly on
// the next cell wall along the ray.
static Hall hallMap(float3 p, float3 rd, float camZ, constant float4* hist, thread float3& q, thread float3& sg) {
    p.xy -= tunnelPath(p.z);
    float r = length(p.xy), w = TAU / HALL_SEG;
    float a = (atan2(p.y, p.x) + p.z * 0.035) / w, ia = floor(a), iz = floor(p.z / HALL_ZS);
    float h = hash21(float2(gmod(ia, HALL_SEG), iz));
    float4 ev = ago(hist, max((iz * HALL_ZS - camZ) * 0.16, 0.0));
    float ch = floor(h * 4.0);
    float lv = ch < 0.5 ? ev.x : ch < 1.5 ? ev.y : ch < 2.5 ? ev.z : ev.w;
    float hgt = 0.10 + 0.25 * fract(h * 17.0) + 0.75 * lv;
    float arc = (a - ia - 0.5) * w * r, zz = p.z - (iz + 0.5) * HALL_ZS, rad = r - (HALL_RAD + 0.6 - hgt * 0.5);
    q = float3(abs(arc) - 0.235 * min(r / HALL_RAD, 1.0), abs(rad) - hgt * 0.5, abs(zz) - 0.265);
    sg = float3(sign(arc), sign(rad), sign(zz));
    float box = length(max(q, float3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0) - 0.022;
    float2 er = p.xy / max(r, 1e-4);
    float va = dot(rd.xy, float2(-er.y, er.x)) + rd.z * 0.035 * r;           // how fast the ray crosses the cell
    float wall = min((0.5 * w * r - arc * sign(va)) / max(abs(va), 1e-3), (0.5 * HALL_ZS - zz * sign(rd.z)) / max(abs(rd.z), 1e-3));
    Hall o;
    o.d = min(box, HALL_RAD + 0.62 - r);
    o.stp = min(o.d * 0.93, max(wall, 0.0) + 0.012);
    o.level = lv; o.ch = ch;
    if (box > HALL_RAD + 0.62 - r) { q = float3(-1.0, 1.0, -1.0); sg = float3(1.0, -1.0, 1.0); }
    return o;
}
// Gradient of the rounded box in (arc, radius, z), carried through the bend and the twist.
static float3 hallNormal(float3 p, float3 q, float3 sg) {
    float2 bend = float2(1.1 * 0.11 * cos(p.z * 0.11), -0.8 * 0.083 * sin(p.z * 0.083));
    p.xy -= tunnelPath(p.z);
    float r = length(p.xy);
    float3 k = max(q, float3(0.0)) * sg;
    if (dot(k, k) < 1e-12) k = float3(0.0, -1.0, 0.0);
    float2 er = p.xy / max(r, 1e-4), ea = float2(-er.y, er.x);
    return normalize(float3(er * k.y + ea * k.x, k.z + k.x * (0.035 * r - dot(bend, ea)) - k.y * dot(bend, er)));
}
// The hollow core holds nothing: walk to where the tallest block could begin.
static float hallCore(float3 ro, float3 rd, float t, float pad, int steps) {
    for (int i = 0; i < steps; i++) {
        float3 p = ro + rd * t;
        float gap = 1.82 - pad * t - length(p.xy - tunnelPath(p.z));
        if (gap < 0.015 || t > 27.0) break;
        t += gap * 0.985;
    }
    return t;
}
static float tunnelCam(float2 uv, constant U& u, thread float3& ro, thread float3& rd) {
    float z = u.st * 5.2;
    float3 ta = float3(tunnelPath(z + 3.0) + u.mouse * 1.2, z + 3.0);
    ro = float3(tunnelPath(z), z);
    rd = camRay(centred(uv, u.res), ro, ta, 0.6 * sin(u.time * 0.21), 0.95 - 0.10 * u.kick);
    return z;
}
kernel void hall_cone(constant U& u [[buffer(0)]], texture2d<float, access::write> dst [[texture(0)]], uint2 g [[thread_position_in_grid]]) {
    float3 ro, rd;
    tunnelCam((float2(g) + 0.5) / float2(float(dst.get_width()), float(dst.get_height())), u, ro, rd);
    dst.write(float4(0.0, 0.0, 0.0, hallCore(ro, rd, 0.05, CONE, 60)), g);
}
static float3 hallHue(float ch, constant U& u) { return neon(0.02 + ch * 0.24 + 0.05 * u.chord + u.time * 0.01); }

fragment float4 fs_tunnel(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float> pre [[texture(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float3 ro, rd, q, sg;
    float z = tunnelCam(in.uv, u, ro, rd);
    float3 col = float3(0.0), glow = float3(0.0);
    float thr = 1.0, dist = 0.0;
    float t = max(coneSkip(pre, in.uv).w * 0.97 - 0.05, 0.05) + 0.03 * hash21(in.uv * u.res + fract(u.time) * 9.0);
    float3 hues[4];
    for (int i = 0; i < 4; i++) { float3 h = hallHue(float(i), u); hues[i] = h * h; }
    for (int b = 0; b < 2; b++) {                                          // primary ray + one mirror bounce
        bool hit = false;
        Hall c;
        c.d = 0.0; c.stp = 0.0; c.level = 0.0; c.ch = 0.0;
        t = hallCore(ro, rd, t, 0.0, b == 0 ? 8 : 5);
        for (int i = 0; i < (b == 0 ? 72 : 26) && dist + t < 26.0; i++) {
            c = hallMap(ro + rd * t, rd, z, hist, q, sg);
            glow += thr * hues[int(c.ch) & 3] * c.level * c.level * 0.010 / (0.05 + c.d * c.d * 9.0) * exp(-(dist + t) * 0.07) * clamp(c.stp * 1.25, 0.02, 0.25);
            if (c.d < 0.0015 * (1.0 + t)) { hit = true; break; }
            t += c.stp;
        }
        if (!hit) break;
        float3 p = ro + rd * t;
        dist += t;
        float3 n = hallNormal(p, q, sg);
        float3 h = hallHue(c.ch, u);
        float3 mid = p; mid.xy -= tunnelPath(p.z);
        float face = max(dot(n, -normalize(float3(mid.x, mid.y, 0.0))), 0.0);
        float lamp = max(dot(n, -rd), 0.0) / (1.0 + dist * dist * 0.10);
        float3 s = float3(0.05, 0.06, 0.10) * lamp * (0.5 + 0.8 * hash21(float2(floor(p.z / 0.62), c.ch))) + h * h * face * (0.008 + 2.4 * c.level * c.level * c.level) + h * h * 0.22 * c.level * (1.0 - face);
        col += thr * s * exp(-dist * 0.075);
        thr *= 0.10 + 0.50 * pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 3.0);
        if (thr < 0.12) break;
        ro = p + n * 0.02; rd = reflect(rd, n); t = 0.02;
    }
    float2 vp = uv;                                                        // light at the end of it
    float core = exp(-dot(vp, vp) * 7.0);
    float3 ch = neon(0.05 * u.chord + 0.55);
    col += glow * 1.9 + core * (ch * 0.10 + 0.05) * (0.4 + 1.6 * u.kick);
    return float4(col, 1.0);
}
