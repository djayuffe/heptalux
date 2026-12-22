// 24. LAST RASTER - the sign-off. A sine scroller in solid cubes over a mirror floor,
// with raster bars that move in whole scanlines, as they should.
static float3 rasterSky(float3 rd, constant U& u, constant float4* hist) {
    const int ramps[24] = { 9, 2, 8, 10, 7, 1, 7, 10,   6, 11, 4, 14, 3, 1, 3, 14,   0, 9, 5, 13, 1, 13, 5, 9 };
    float y = floor((rd.y / max(length(rd.xz), 1e-3)) * 110.0);                 // one "scanline"
    float3 c = float3(0.0);
    for (int i = 0; i < 6; i++) {
        float f = float(i);
        float pos = floor(34.0 + 27.0 * sin(u.time * 1.25 + f * 0.42) + 4.0 * ago(hist, f * 0.05).x);
        float k = y - pos + 4.0;
        if (k >= 0.0 && k < 8.0) c = C64[ramps[(i % 3) * 8 + int(k)]] * 0.62;
    }
    if (c.x + c.y + c.z < 0.001) {                                              // stars scroll in three planes
        float2 s = float2(atan2(rd.x, rd.z) * 60.0, y * 0.5);
        for (int i = 1; i <= 3; i++) {
            float2 q = float2(s.x * 1.4 + u.time * 5.0 * float(i), s.y + float(i) * 13.0);
            float h = hash21(floor(q));
            if (h > 0.985) c += float3(0.16, 0.18, 0.24) * float(i) * smoothstep(0.5, 0.2, abs(fract(q.x) - 0.5));
        }
        c += float3(0.012, 0.008, 0.045) * exp(-abs(rd.y) * 3.0);
    }
    return c;
}
struct Cube { float d; float stp; float3 id; };

static Cube cubeMap(float3 p, constant U& u, constant uchar* text, constant float4* hist) {
    const float S = 0.37;
    float sx = p.x / S + u.st * 12.0 - 26.0;
    float col = floor(sx);
    float off = 0.90 * sin(col * 0.075 - u.time * 2.1) + 0.18 * sin(col * 0.16 + u.time * 1.3);
    float sy = 3.5 - (p.y - off) / S, row = floor(sy);
    float ch = floor(col / 6.0);
    float on = 0.0;
    if (ch >= 0.0) on = glyphBit(uint(text[uint(gmod(ch, max(u.textLen, 1.0)))]), float2(gmod(col, 6.0) + 0.5, row + 0.5));
    float2 f = float2(sx - col, sy - row) - 0.5;
    float ev = ago(hist, abs(p.x) * 0.055).x;                                   // kick runs out from the middle
    float hz = 0.18 + 0.42 * ev;
    float wall = (0.5 - max(abs(f.x), abs(f.y))) * S;
    float3 q = float3(abs(f) * S - 0.44 * S, abs(p.z) - hz);
    float box = length(max(q, float3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0) - 0.012;
    float slab = abs(p.z) - 0.70;                                               // nothing exists outside it
    Cube o;
    o.d = on > 0.5 ? max(box, slab) : max(wall + 0.03, slab);
    o.stp = slab > 0.05 ? slab : min(o.d, wall + 0.03);
    if (on < 0.5) o.d = max(o.d, 0.02);
    o.id = float3(col, row, ev);
    return o;
}
static float3 rasterTrace(float3 ro, float3 rd, constant U& u, constant uchar* text, constant float4* hist, thread bool& hit) {
    hit = false;
    if (abs(rd.z) < 1e-4) return float3(0.0);
    float t = max((-sign(rd.z) * 0.70 - ro.z) / rd.z, 0.0), end = (sign(rd.z) * 0.70 - ro.z) / rd.z;
    for (int i = 0; i < 90 && t < end; i++) {
        float3 p = ro + rd * t;
        if (abs(p.y) > 3.6) { if (p.y * rd.y > 0.0) break; t += 0.05; continue; }
        Cube c = cubeMap(p, u, text, hist);
        if (c.d < 0.002) {
            hit = true;
            float2 e = float2(0.003, -0.003);
            float3 n = normalize(e.xyy * cubeMap(p + e.xyy, u, text, hist).d + e.yyx * cubeMap(p + e.yyx, u, text, hist).d +
                                 e.yxy * cubeMap(p + e.yxy, u, text, hist).d + e.xxx * cubeMap(p + e.xxx, u, text, hist).d);
            const int ramp[8] = {6, 14, 3, 1, 7, 10, 2, 4};
            float3 base = C64[ramp[int(gmod(c.id.y + floor(c.id.x * 0.25 - u.time * 6.0), 8.0))]] + 0.02;
            float3 l = normalize(float3(-0.4, 0.7, -0.6));
            float3 r = reflect(rd, n);
            float lit = max(dot(n, l), 0.0), ts = 0.03;                 // cubes shade each other
            for (int k = 0; k < 28 && lit > 0.0; k++) {
                float3 sp = p + n * 0.01 + l * ts;
                if (abs(sp.z) > 0.70) break;
                Cube o = cubeMap(sp, u, text, hist);
                if (o.d < 0.002) { lit = 0.0; break; }
                ts += max(o.stp, 0.01);
            }
            float3 s = base * (0.16 + 0.95 * lit) + pow(max(dot(r, l), 0.0), 40.0) * 0.6;
            s += rasterSky(normalize(float3(r.x, abs(r.y), r.z)), u, hist) * (0.10 + 0.5 * pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 4.0));
            return s + base * c.id.z * 1.2;
        }
        t += max(c.stp, 0.004);
    }
    return float3(0.0);
}
fragment float4 fs_last(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant uchar* text [[buffer(1)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = 0.42 * sin(u.time * 0.31) + u.mouse.x;
    float3 ro = float3(sin(a) * 8.4, 0.7 + 0.8 * sin(u.time * 0.23) + u.mouse.y * 2.0, -cos(a) * 8.4);
    float3 rd = camRay(uv, ro, float3(0.0, 0.05, 0.0), 0.07 * sin(u.time * 0.4), 1.7);
    bool hit;
    float3 col = rasterTrace(ro, rd, u, text, hist, hit);
    if (!hit) {
        if (rd.y < 0.0) {
            float t = (-2.7 - ro.y) / rd.y;
            float3 p = ro + rd * t;
            float w = 0.018 * sin(p.z * 5.0 + u.time * 2.0) + 0.012 * sin(p.x * 3.0 - u.time * 1.4);
            float3 r = normalize(float3(rd.x + w, -rd.y + w * 0.5, rd.z));
            bool h2;
            float3 c = rasterTrace(p, r, u, text, hist, h2);
            if (!h2) c = rasterSky(r, u, hist);
            float fr = 0.25 + 0.65 * pow(1.0 - abs(rd.y), 3.0);
            float2 gr = abs(fract(p.xz * 0.5 + float2(u.st * 1.2, 0.0)) - 0.5);
            float line = smoothstep(0.018 + t * 0.0012, 0.0, 0.5 - max(gr.x, gr.y));
            float ring = ago(hist, length(p.xz) * 0.09).x;
            col = c * fr + float3(0.10, 0.09, 0.40) * line * exp(-t * 0.06) * (0.35 + 2.4 * ring);
        } else col = rasterSky(rd, u, hist);
    }
    return float4(col, 1.0);
}
