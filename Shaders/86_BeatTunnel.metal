// 12. BEAT TUNNEL - the last three seconds of the score as architecture. Every block in
// the wall listens to one instrument, delayed by its distance from the camera.
static float2 tunnelPath(float z) { return float2(1.1 * sin(z * 0.11), 0.8 * cos(z * 0.083)); }
struct Hall { float d; float stp; float level; float ch; float cap; float3 n; };

static Hall hallMap(float3 p, float camZ, constant float4* hist) {
    const float SEG = 26.0, ZS = 0.62, RAD = 2.35;
    p.xy -= tunnelPath(p.z);
    float r = length(p.xy);
    Hall o;
    if (r < 1.70) {                                                          // the hollow core: nothing here but the way to the wall
        o.d = RAD + 0.6 - 1.10 - r; o.stp = (1.76 - r) * 0.97; o.level = 0.0; o.ch = 0.0; o.cap = 0.0; o.n = float3(0.0);
        return o;
    }
    float a = atan2(p.y, p.x) + p.z * 0.035;
    float ia = floor(a * SEG / TAU), iz = floor(p.z / ZS);
    ia = gmod(ia, SEG);
    float h = hash21(float2(ia, iz));
    float4 ev = ago(hist, max((iz * ZS - camZ) * 0.16, 0.0));
    float ch = floor(h * 4.0);
    float lv = ch < 0.5 ? ev.x : ch < 1.5 ? ev.y : ch < 2.5 ? ev.z : ev.w;
    float hgt = 0.10 + 0.25 * fract(h * 17.0) + 0.75 * lv;
    float arc = (fract(a * SEG / TAU) - 0.5) * TAU / SEG * r;
    float zz = (fract(p.z / ZS) - 0.5) * ZS;
    float3 q = float3(abs(arc) - 0.235 * min(r / RAD, 1.0), abs(r - (RAD + 0.6 - hgt * 0.5)) - (hgt * 0.5 + 0.0), abs(zz) - 0.265);
    float box = length(max(q, float3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0) - 0.022;
    o.d = min(box, RAD + 0.62 - r);
    // blocks differ from their neighbours, so never step far past a cell wall
    float bound = min(0.5 * TAU / SEG * r - abs(arc), 0.5 * ZS - abs(zz));
    o.stp = min(o.d * 0.9, max(bound, 0.0) + 0.035);
    o.level = lv; o.ch = ch;
    // exact normal: gradient of the rounded box in (arc, radius, z), carried through the bend and the twist
    float3 k = max(q, float3(0.0)) * float3(sign(arc), sign(r - (RAD + 0.6 - hgt * 0.5)), sign(zz));
    if (box > RAD + 0.62 - r || dot(k, k) < 1e-12) k = float3(0.0, -1.0, 0.0);
    float2 er = p.xy / max(r, 1e-4), ea = float2(-er.y, er.x), bend = float2(1.1 * 0.11 * cos(p.z * 0.11), -0.8 * 0.083 * sin(p.z * 0.083));
    o.n = normalize(float3(er * k.y + ea * k.x, k.z + k.x * (0.035 * r - dot(bend, ea)) - k.y * dot(bend, er)));
    o.cap = smoothstep(0.10, 0.0, r - (RAD + 0.6 - hgt)) ;
    return o;
}
static float3 hallHue(float ch, constant U& u) { return neon(0.02 + ch * 0.24 + 0.05 * u.chord + u.time * 0.01); }

fragment float4 fs_tunnel(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float z = u.st * 5.2;
    float3 ro = float3(0.0, 0.0, z), ta = float3(0.0, 0.0, z + 3.0);
    ro.xy = tunnelPath(ro.z); ta.xy = tunnelPath(ta.z) + u.mouse * 1.2;
    float3 rd = camRay(uv, ro, ta, 0.6 * sin(u.time * 0.21), 0.95 - 0.10 * u.kick);
    float3 col = float3(0.0), glow = float3(0.0);
    float thr = 1.0;
    float t = 0.05 + 0.15 * hash21(in.uv * u.res + fract(u.time) * 9.0);
    float dist = 0.0;
    for (int b = 0; b < 2; b++) {                                          // primary ray + one mirror bounce
        bool hit = false;
        Hall c;
        c.d = 0.0; c.stp = 0.0; c.level = 0.0; c.ch = 0.0; c.cap = 0.0; c.n = float3(0.0);
        for (int i = 0; i < (b == 0 ? 120 : 44); i++) {
            float3 p = ro + rd * t;
            c = hallMap(p, z, hist);
            float3 h = hallHue(c.ch, u);
            glow += thr * h * h * c.level * c.level * 0.010 / (0.05 + c.d * c.d * 9.0) * exp(-(dist + t) * 0.07) * min(c.d + 0.02, 0.2);
            if (c.d < 0.0015 * (1.0 + t)) { hit = true; break; }
            t += c.stp;
            if (dist + t > 26.0) break;
        }
        if (!hit) break;
        float3 p = ro + rd * t;
        dist += t;
        float3 n = c.n;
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
