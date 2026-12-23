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
static bool concSolid(float3 c) {
    float2 b = floor(c.xz / 8.0);
    return concFilled(c, b, concTower(b), hash21(b + 21.0));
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
struct ConcHit { float t; float3 n; float3 c; float half1; };
static ConcHit concTrace(float3 ro, float3 rd, float tmax, int steps, Blast b, constant U& u) {
    ConcHit o;
    o.t = -1.0; o.n = float3(0.0); o.c = float3(0.0); o.half1 = 0.0;
    float3 inv = 1.0 / (abs(rd) + 1e-6), sg = float3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0);
    float t = 0.0;
    if (ro.y > 37.0) { if (rd.y >= 0.0) return o; t = (ro.y - 37.0) * inv.y; }     // nothing is higher
    float3 p = ro + rd * t, c = floor(p), side = t + (sg * (c - p) + sg * 0.5 + 0.5) * inv;
    float2 blk = float2(1e6);
    float high = 0.0, style = 0.0, reach = max(b.r * 1.35, b.r + 1.4);
    bool busy = false;
    for (int i = 0; i < steps; i++) {
        float2 now = floor(c.xz / 8.0);
        if (now.x != blk.x || now.y != blk.y) {                              // a new block: look its tower up once
            blk = now;
            high = concTower(blk); style = hash21(blk + 21.0);
            busy = length(max(abs(blk * 8.0 + 4.0 - b.at.xz) - 4.0, 0.0)) < reach;
        }
        if (!busy && c.y >= high) {                                          // over the roofs and out of the blast: straight to the next block or down to the roof
            float2 bx = ((blk + 0.5 + 0.5 * sg.xz) * 8.0 - ro.xz) * sg.xz * inv.xz;
            float ty = rd.y < 0.0 ? (ro.y - high) * inv.y : 1e9, tj = min(ty, min(bx.x, bx.y));
            if (tj > tmax) break;
            float3 q = floor(ro + rd * tj);
            c = float3(clamp(q.x, blk.x * 8.0, blk.x * 8.0 + 7.0), rd.y < 0.0 ? clamp(q.y, high, c.y) : max(q.y, c.y), clamp(q.z, blk.y * 8.0, blk.y * 8.0 + 7.0));
            if (tj == ty) c.y = high - 1.0;
            else if (tj == bx.x) c.x = sg.x > 0.0 ? blk.x * 8.0 + 8.0 : blk.x * 8.0 - 1.0;
            else c.z = sg.z > 0.0 ? blk.y * 8.0 + 8.0 : blk.y * 8.0 - 1.0;
            side = (sg * (c - ro) + sg * 0.5 + 0.5) * inv;
            if ((c.y > 37.0 && rd.y > 0.0) || (c.y < 0.0 && rd.y < 0.0)) break;
            continue;
        }
        float drift = 0.0;
        float2 turn = float2(0.0);
        bool solid = concFilled(c, blk, high, style);
        float s = !busy ? (solid ? 0.5 : 0.0) : concCube(c, solid, b, u, drift, turn);
        if (s > 0.01) {
            float3 q = ro - c - 0.5, d = rd;
            if (drift != 0.0) q -= 0.2 * float3(sin(drift * 0.7), cos(drift * 0.5), sin(drift * 0.9));
            float along = dot(q, rd);
            bool near1 = dot(q, q) - along * along < 3.01 * s * s;             // does the ray pass the cube's bounding sphere at all?
            if (near1) {
            if (abs(turn.x) + abs(turn.y) > 1e-4) {
                float2x2 m1 = rot2(turn.x), m2 = rot2(turn.y);
                q.xz = m1 * q.xz; d.xz = m1 * d.xz; q.yz = m2 * q.yz; d.yz = m2 * d.yz;
            }
            float3 iv = 1.0 / (d + float3(d.x < 0.0 ? -1e-6 : 1e-6, d.y < 0.0 ? -1e-6 : 1e-6, d.z < 0.0 ? -1e-6 : 1e-6)), a = -iv * q, e = abs(iv) * s;
            float3 t1 = a - e, t2 = a + e;
            float n = max(t1.x, max(t1.y, t1.z)), f = min(t2.x, min(t2.y, t2.z));
            if (n < f && n > 1e-3) {
                float3 nn = n == t1.x ? float3(-sign(d.x), 0.0, 0.0) : n == t1.y ? float3(0.0, -sign(d.y), 0.0) : float3(0.0, 0.0, -sign(d.z));
                if (abs(turn.x) + abs(turn.y) > 1e-4) { nn.yz = rot2(-turn.y) * nn.yz; nn.xz = rot2(-turn.x) * nn.xz; }
                o.t = n; o.n = nn; o.c = c; o.half1 = s;
                return o;
            }
            }
        }
        float m = min(side.x, min(side.y, side.z));
        if (m > tmax) break;
        if (side.x == m) { c.x += sg.x; side.x += inv.x; } else if (side.y == m) { c.y += sg.y; side.y += inv.y; } else { c.z += sg.z; side.z += inv.z; }
        if ((c.y > 37.0 && rd.y > 0.0) || (c.y < -1.0 && rd.y < 0.0)) break;
    }
    return o;
}
static float3 concSky(float3 rd, float3 sun) {
    float m = max(dot(rd, sun), 0.0);
    return mix(float3(0.62, 0.60, 0.56), float3(0.24, 0.33, 0.42), smoothstep(-0.02, 0.6, rd.y)) * 0.62 + float3(1.0, 0.78, 0.48) * (0.35 * pow(m, 8.0) + 2.5 * smoothstep(0.9985, 0.9993, m));
}
fragment float4 fs_concrete(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    Blast b = concBlast(u);
    float n = floor(u.beat / 4.0), k = hash11(n * 1.3 + 0.7), p = (u.beat - n * 4.0) / 4.0;      // a new shot every bar
    float a = (k - 0.5) * 2.4 + 0.10 * p, dist = mix(12.5, 17.5, hash11(n + 11.0)), high = mix(1.1, 13.0, hash11(n * 2.0 + 4.0) * hash11(n + 31.0));
    float3 ta = b.at + float3(0.0, 1.5 - 1.5 * p, 0.0), ro = ta + float3(sin(a) * dist * 1.1, 0.0, 0.0);
    ro.z = b.at.z - dist;                                                    // from across the avenue
    ro.y = high + 0.8 * p;
    ro += 0.05 * u.kick * float3(sin(u.time * 61.0), cos(u.time * 47.0), 0.0);
    float3 rd = camRay(centred(in.uv, u.res), ro, ta + float3(u.mouse * 8.0, 0.0), 0.10 * (k - 0.5), 1.25), sun = normalize(float3(0.55, 0.62, -0.42));
    ConcHit h = concTrace(ro, rd, 95.0, 110, b, u);
    float tg = rd.y < 0.0 ? -ro.y / rd.y : 1e9, t = h.t > 0.0 && h.t < tg ? h.t : tg;
    float3 col = concSky(rd, sun);
    if (t < 95.0) {
        float3 x = ro + rd * t, nn = t == tg ? float3(0.0, 1.0, 0.0) : h.n, alb;
        float grain = fbm3(x * 1.3) * 0.7 + 0.35 * (t < 45.0 ? vnoise(x * 11.0) : 0.5), glow = 0.0;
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
        if (dif > 0.0) { ConcHit s = concTrace(x + nn * 0.02, sun, 42.0, 44, b, u); sh = s.t > 0.0 ? 0.0 : 1.0; }
        float ao = 1.0;
        float3 e1 = abs(nn.y) > 0.5 ? float3(1.0, 0.0, 0.0) : float3(0.0, 1.0, 0.0), e2 = cross(nn, e1), o = floor(x + nn * 0.5), fr = fract(x);
        float fa = dot(fr, abs(e1)), fb = dot(fr, abs(e2));
        e2 = abs(e2);
        ao -= 0.30 * ((concSolid(o + e1) ? fa : 0.0) + (concSolid(o - e1) ? 1.0 - fa : 0.0) + (concSolid(o + e2) ? fb : 0.0) + (concSolid(o - e2) ? 1.0 - fb : 0.0));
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
    if (q > 0.0 && s2 < R) {
        float in1 = min(sqrt(R * R - s2 * s2), max(t - q, 0.0) * 0.5 + sqrt(R * R - s2 * s2) * 0.5) / R;
        float3 d = normalize(ro + rd * q - b.at) * s2;
        float den = in1 * in1 * smoothstep(0.30, 0.75, fbm3(d * 0.42 + float3(0.0, -u.time * 0.25, u.time * 0.1))) * smoothstep(13.5, 5.0, b.r) * 0.85;
        if (q < t + R) col = mix(col, float3(0.74, 0.62, 0.47) * 0.85, den);
    }
    return float4(col, 1.0);
}
