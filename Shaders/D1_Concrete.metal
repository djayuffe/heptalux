// 32. CONCRETE - a bow to the farbrausch school: daylight, bare concrete, hard cuts on the bar and a city
// that comes apart cube by cube. The city is a 3D grid walked cell by cell; every cell holds one cube that
// can shrink, tumble and drift inside it. Every eight beats a blast runs outwards and then back again.
struct Blast { float3 at; float r; };
static float concTower(float2 b) {                                          // storeys of the tower on block b
    float h = hash21(b + 3.7);
    if (gmod(b.y, 5.0) < 1.5) return 0.0;                                      // the avenue
    return h < 0.12 ? 0.0 : floor(5.0 + 24.0 * h * h + 6.0 * hash21(b * 1.7 + 9.0));
}
static bool concFilled(float3 c, float2 b, float h, float k) {               // h, k: height and style of the tower on block b
    float2 l = c.xz - b * 8.0;
    if (c.y < 0.0 || c.y >= h || l.x > 5.5 || l.y > 5.5) return false;
    if (k > 0.55 && gmod(c.y, 6.0) > 4.5 && min(min(l.x, l.y), min(5.0 - l.x, 5.0 - l.y)) < 0.5) return false;   // open storeys
    if (k < 0.35 && c.y > h * 0.6 && l.x > 2.5) return false;                 // set-back
    return true;
}
static Blast concBlast(constant U& u) {
    float n = floor(u.beat / 8.0), p = u.beat - n * 8.0;
    Blast b;
    float2 k = float2(floor(hash11(n + 2.0) * 5.0) - 2.0, 2.0);
    b.at = float3(k.x * 8.0 + 3.0, 5.0 + 6.0 * hash11(n + 8.0), k.y * 8.0 + 3.0);
    b.r = 13.0 * smoothstep(0.0, 1.0, 1.0 - exp(-p * 1.1)) * (1.0 - smoothstep(6.6, 8.0, p));
    return b;
}
// The cube of one cell: half size (0 = empty), phase of its drift (0 = none) and turn. No trigonometry here: most rays miss.
static float concCube(float3 c, bool solid, Blast b, constant U& u, thread float& drift, thread float2& turn) {
    float r = length(c + 0.5 - b.at), w = clamp((b.r - r) * 0.45 + 0.6, 0.0, 1.0);
    if (solid && w <= 0.0) return 0.5;
    if (!solid && (c.y < 0.0 || r >= b.r * 1.35)) return 0.0;
    float h = hash31(c + 0.5);
    if (solid) {
        float s = 0.5 * (1.0 - w) + 0.30 * w * step(0.45, h) * (1.0 - smoothstep(0.55, 1.0, w) * 0.55);
        if (w > 0.95 && h < 0.45) return 0.0;
        turn = w * (h - 0.5) * float2(5.0, 7.0);
        return max(s * mix(1.0, 0.62, w), 0.0);
    }
    float e = clamp((b.r * 1.35 - r) * 0.3, 0.0, 1.0) * step(0.2, b.r);
    if (e <= 0.0 || c.y < 0.0 || h > 0.16 * e * (1.0 - r / 20.0)) return 0.0;     // rubble in flight
    float a = u.time * (0.6 + h * 9.0) + h * 90.0;
    turn = float2(a, a * 0.7);
    drift = a;
    return 0.07 + 1.1 * h;
}
// The city as a volume of 224 x 40 x 128 cells, one byte each: how many cells away (Chebyshev, at most 7) is the nearest one
// that holds anything? A second table keeps each cube (centre, size and turn). Filled anew every frame by four small passes, so rays leap through the empty parts.
constant int CX = 224, CY = 40, CZ = 128;
constant float3 CORG = float3(-112.0, 0.0, -21.0);
kernel void conc_fill(constant U& u [[buffer(0)]], device uchar* dst [[buffer(1)]], device float4* cube [[buffer(2)]], uint3 g [[thread_position_in_grid]]) {
    float3 c = float3(g) + CORG;
    float2 blk = floor(c.xz / 8.0), turn = float2(0.0);
    float drift = 0.0;
    float s = concCube(c, concFilled(c, blk, concTower(blk), hash21(blk + 21.0)), concBlast(u), u, drift, turn);
    int at = (int(g.z) * CY + int(g.y)) * CX + int(g.x);
    if (s > 0.01) {
        float3 off = drift == 0.0 ? float3(0.0) : 0.2 * float3(sin(drift * 0.7), cos(drift * 0.5), sin(drift * 0.9));
        cube[at * 2] = float4(c + 0.5 + off, s);
        cube[at * 2 + 1] = float4(cos(turn.x), sin(turn.x), cos(turn.y), sin(turn.y));
    }
    dst[at] = s > 0.01 ? 0 : 7;
}
kernel void conc_near(constant U& u [[buffer(0)]], device const uchar* src [[buffer(1)]], device uchar* dst [[buffer(2)]], uint3 g [[thread_position_in_grid]]) {
    int ax = int(u.frame), p = ax == 0 ? int(g.x) : ax == 1 ? int(g.y) : int(g.z), n = ax == 0 ? CX : ax == 1 ? CY : CZ, st = ax == 0 ? 1 : ax == 1 ? CX : CX * CY;
    int at = (int(g.z) * CY + int(g.y)) * CX + int(g.x), best = int(src[at]);
    for (int k = 1; k < best; k++) {
        if (p >= k) best = min(best, max(k, int(src[at - k * st])));
        if (p + k < n) best = min(best, max(k, int(src[at + k * st])));
    }
    dst[at] = uchar(best);
}
static bool concFull(float3 c, device const uchar* map, device const float4* cube) {                  // an undisturbed cube, for contact shadows
    float3 g = c - CORG;
    if (g.x < 0.0 || g.y < 0.0 || g.z < 0.0 || g.x >= float(CX) || g.y >= float(CY) || g.z >= float(CZ)) return false;
    int at = (int(g.z) * CY + int(g.y)) * CX + int(g.x);
    return map[at] == 0 && cube[at * 2].w > 0.49;
}
struct ConcHit { float t; float3 n; float3 c; float half1; };
// Neighbouring rays run in lockstep on a GPU, so the loop holds only what every step needs; the normal is worked out after it.
static ConcHit concTrace(float3 ro, float3 rd, float tmax, int steps, device const uchar* map, device const float4* cube) {
    ConcHit o;
    o.t = -1.0; o.n = float3(0.0); o.c = float3(0.0); o.half1 = 0.0;
    float3 inv = 1.0 / (abs(rd) + 1e-6), sg = float3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
    float t = 0.0;
    if (ro.y > 37.0) { if (rd.y >= 0.0) return o; t = (ro.y - 37.0) * inv.y; }     // nothing is higher
    float3 g = floor(ro + rd * t) - CORG, rg = ro - CORG, base = sg * rg - 0.5 * sg - 0.5, top = float3(float(CX), float(CY), float(CZ)) - 1.0;     // cell g is left at t = (sg * g - base) / |rd|
    for (int i = 0; i < steps; i++) {
        if (any(g < float3(0.0)) || any(g > top)) break;
        int at = (int(g.z) * CY + int(g.y)) * CX + int(g.x);
        float d = float(map[at]);
        if (d < 0.5) {                                                       // something is in here
            d = 1.0;
            float4 a = cube[at * 2], b = cube[at * 2 + 1];                    // centre and half size; cosine and sine of its two turns
            float3 q = ro - a.xyz, w = rd;
            q.xz = float2(b.x * q.x - b.y * q.z, b.y * q.x + b.x * q.z); w.xz = float2(b.x * w.x - b.y * w.z, b.y * w.x + b.x * w.z);
            q.yz = float2(b.z * q.y - b.w * q.z, b.w * q.y + b.z * q.z); w.yz = float2(b.z * w.y - b.w * w.z, b.w * w.y + b.z * w.z);
            float3 iv = 1.0 / (w + float3(w.x < 0.0 ? -1e-6 : 1e-6, w.y < 0.0 ? -1e-6 : 1e-6, w.z < 0.0 ? -1e-6 : 1e-6)), m = -iv * q, e = abs(iv) * a.w;
            float3 t1 = m - e, t2 = m + e;
            float n = max(t1.x, max(t1.y, t1.z)), f = min(t2.x, min(t2.y, t2.z));
            if (n < f && n > 1e-3) { o.t = n; o.half1 = a.w; o.c = g; break; }
        }
        // everything closer than d cells is empty: leave that block in one step
        float3 side = (sg * g + d - 1.0 - base) * inv;
        float m = min(side.x, min(side.y, side.z));
        if (m > tmax) break;
        float3 q = clamp(floor(rg + rd * m), g - d + 1.0, g + d - 1.0);
        if (side.x == m) q.x = g.x + sg.x * d; else if (side.y == m) q.y = g.y + sg.y * d; else q.z = g.z + sg.z * d;
        g = q;
    }
    if (o.t > 0.0) {
        int at = (int(o.c.z) * CY + int(o.c.y)) * CX + int(o.c.x);
        float4 a = cube[at * 2], b = cube[at * 2 + 1];
        float3 p = ro + rd * o.t - a.xyz;
        p.xz = float2(b.x * p.x - b.y * p.z, b.y * p.x + b.x * p.z);
        p.yz = float2(b.z * p.y - b.w * p.z, b.w * p.y + b.z * p.z);
        float3 v = abs(p), n = v.x > v.y && v.x > v.z ? float3(sign(p.x), 0.0, 0.0) : v.y > v.z ? float3(0.0, sign(p.y), 0.0) : float3(0.0, 0.0, sign(p.z));
        n.yz = float2(b.z * n.y + b.w * n.z, b.z * n.z - b.w * n.y);
        n.xz = float2(b.x * n.x + b.y * n.z, b.x * n.z - b.y * n.x);
        o.n = n;
        o.c += CORG;
    }
    return o;
}
static float3 concSky(float3 rd, float3 sun) {
    float m = max(dot(rd, sun), 0.0);
    return mix(float3(0.62, 0.60, 0.56), float3(0.24, 0.33, 0.42), smoothstep(-0.02, 0.6, rd.y)) * 0.62 + float3(1.0, 0.78, 0.48) * (0.35 * pow(m, 8.0) + 2.5 * smoothstep(0.9985, 0.9993, m));
}
fragment float4 fs_concrete(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], device const uchar* map [[buffer(5)]], device const float4* cube [[buffer(6)]]) {
    Blast b = concBlast(u);
    float n = floor(u.beat / 4.0), k = hash11(n * 1.3 + 0.7), p = (u.beat - n * 4.0) / 4.0;      // a new shot every bar
    float a = (k - 0.5) * 2.4 + 0.10 * p, dist = mix(12.5, 17.5, hash11(n + 11.0)), high = mix(1.1, 13.0, hash11(n * 2.0 + 4.0) * hash11(n + 31.0));
    float3 ta = b.at + float3(0.0, 1.5 - 1.5 * p, 0.0), ro = ta + float3(sin(a) * dist * 1.1, 0.0, 0.0);
    ro.z = b.at.z - dist;                                                    // from across the avenue
    ro.y = high + 0.8 * p;
    ro += 0.05 * u.kick * float3(sin(u.time * 61.0), cos(u.time * 47.0), 0.0);
    float3 rd = camRay(centred(in.uv, u.res), ro, ta + float3(u.mouse * 8.0, 0.0), 0.10 * (k - 0.5), 1.25), sun = normalize(float3(0.55, 0.62, -0.42));
    ConcHit h = concTrace(ro, rd, 95.0, 110, map, cube);
    float tg = rd.y < 0.0 ? -ro.y / rd.y : 1e9, t = h.t > 0.0 && h.t < tg ? h.t : tg;
    float3 col = concSky(rd, sun);
    if (t < 95.0) {
        float3 x = ro + rd * t, nn = t == tg ? float3(0.0, 1.0, 0.0) : h.n, alb;
        float grain = (0.35 * vnoise(x * 1.3) + 0.21 * vnoise(x * 2.64 + 17.1) + 0.08) + 0.35 * (t < 45.0 ? vnoise(x * 11.0) : 0.5), glow = 0.0;
        if (t == tg) {
            float2 l = float2(gmod(x.x, 8.0), gmod(x.z, 8.0));
            float road = max(step(6.0, l.x), step(6.0, l.y));
            alb = mix(float3(0.40, 0.39, 0.37), float3(0.13, 0.135, 0.15), road) * (0.55 + 0.6 * grain);
            alb = mix(alb, float3(0.75, 0.70, 0.55), step(abs(l.x - 7.0), 0.05) * step(0.5, fract(x.z * 0.5)) * step(l.y, 6.0) * 0.8);
        } else {
            float3 f = fract(x);
            float2 w = abs(nn.x) > 0.5 ? f.zy : abs(nn.y) > 0.5 ? f.xz : f.xy;
            float id = hash31(h.c + 1.5);
            alb = float3(0.60, 0.575, 0.53) * (0.55 + 0.55 * grain) * (0.86 + 0.2 * id);
            if (h.half1 > 0.499) {
                float edge = min(min(w.x, 1.0 - w.x), min(w.y, 1.0 - w.y));
                alb *= mix(0.55, 1.0, smoothstep(0.010, 0.035, edge));             // shuttering joints
                float2 tie = abs(w - 0.5) - 0.27;
                alb *= mix(0.45, 1.0, smoothstep(0.018, 0.030, length(tie)));      // tie holes
                alb *= 1.0 - 0.30 * smoothstep(0.45, 0.9, vnoise(float3(x.x * 3.0 + x.z * 3.0, x.y * 0.25, 4.0))) * step(abs(nn.y), 0.5);   // rain streaks
                if (abs(nn.y) < 0.5 && hash31(h.c + 7.5) > 0.72 && w.y > 0.24 && w.y < 0.76 && w.x > 0.14 && w.x < 0.86) {
                    alb = float3(0.05, 0.06, 0.07);
                    glow = step(0.6, hash31(h.c + 3.5)) * ago(hist, hash31(h.c + 2.5) * 0.5).z;
                }
            } else if (id > 0.80) alb = float3(0.95, 0.30, 0.05);                 // the school's orange
        }
        float dif = max(dot(nn, sun), 0.0), sh = 1.0;
        if (dif > 0.0) { ConcHit s = concTrace(x + nn * 0.02, sun, 42.0, 44, map, cube); sh = s.t > 0.0 ? 0.0 : 1.0; }
        float ao = 1.0;
        float3 e1 = abs(nn.y) > 0.5 ? float3(1.0, 0.0, 0.0) : float3(0.0, 1.0, 0.0), e2 = cross(nn, e1), o = floor(x + nn * 0.5), fr = fract(x);
        float fa = dot(fr, abs(e1)), fb = dot(fr, abs(e2));
        e2 = abs(e2);
        ao -= 0.30 * ((concFull(o + e1, map, cube) ? fa : 0.0) + (concFull(o - e1, map, cube) ? 1.0 - fa : 0.0) + (concFull(o + e2, map, cube) ? fb : 0.0) + (concFull(o - e2, map, cube) ? 1.0 - fb : 0.0));
        if (x.y < 1.0 && abs(nn.y) < 0.5) ao *= 0.6 + 0.4 * x.y;
        float3 lit = alb * (float3(1.45, 1.22, 0.92) * 1.35 * dif * sh + float3(0.42, 0.52, 0.64) * (0.55 + 0.45 * nn.y) * ao * 0.75 + float3(0.30, 0.25, 0.18) * 0.4 * ao * max(-nn.y + 0.3, 0.0));
        lit += float3(1.0, 0.62, 0.22) * glow * 1.6;
        float fire = exp(-length(x - b.at) * 0.35) * smoothstep(1.5, 0.0, u.beat - floor(u.beat / 8.0) * 8.0);
        lit += alb * float3(1.0, 0.45, 0.12) * fire * 16.0;
        float fog = 1.0 - exp(-t * 0.016 - 0.02 * max(8.0 - x.y, 0.0) * smoothstep(8.0, 50.0, t));
        col = mix(lit, concSky(normalize(rd * float3(1.0, 0.3, 1.0)), sun), fog);
    }
    // dust thrown out by the blast, lit by the sun
    float q = dot(b.at - ro, rd), s2 = length(ro + rd * q - b.at), R = b.r * 1.15 + 0.01;
    if (q > 0.0 && s2 < R && b.r < 13.5) {
        float in1 = min(sqrt(R * R - s2 * s2), max(t - q, 0.0) * 0.5 + sqrt(R * R - s2 * s2) * 0.5) / R;
        float3 d = normalize(ro + rd * q - b.at) * s2;
        float den = in1 * in1 * smoothstep(0.30, 0.75, fbm3(d * 0.42 + float3(0.0, -u.time * 0.25, u.time * 0.1))) * smoothstep(13.5, 5.0, b.r) * 0.85;
        if (q < t + R) col = mix(col, float3(0.74, 0.62, 0.47) * 0.85, den);
    }
    return float4(col, 1.0);
}
