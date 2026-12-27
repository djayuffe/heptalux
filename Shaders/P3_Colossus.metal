// The colossal scenes (80-87). One idea each, a few inks, and people in the frame so that the size can be felt.
static float3 clLit(float3 base, float3 n, float3 l, float sh, float ao, float key) { return base * (float3(2.05, 1.99, 1.85) * key * max(dot(n, l), 0.0) * sh + float3(0.235, 0.238, 0.238) * (0.62 + 0.38 * n.y) * ao); }
static float clMan(float3 p, float s) {                                                 // someone, s units tall, standing at the origin
    p /= s; float a = clamp(p.y, 0.12, 0.72);
    return min(length(float3(p.x, (p.y - a) * 0.9, p.z * 1.25)) - 0.115 - 0.03 * smoothstep(0.7, 0.1, p.y), length(p - float3(0.0, 0.92, 0.0)) - 0.085) * s * 0.75;
}
static float3 clSky(float y, float dark) { return mix(float3(0.40, 0.389, 0.36), float3(0.115, 0.115, 0.113), smoothstep(-0.02, 0.60, y)) * dark; }

// 80. PROCESSION - an army without an end walks in step towards one gate. Every foot comes down on the beat; every sixth
// rank carries a banner, and the banners are the only colour.
struct MarchScene {
    float walk, beat;
    float map(float3 p) const {
        float d = min(p.y, 60.0);
        if (p.y > 3.4) return min(d, max(p.y - 3.2, 0.2));
        float2 cs = float2(1.15, 1.45), q = float2(p.x, p.z - walk), id = floor(q / cs + 0.5); q -= id * cs;
        if (abs(id.x) > 26.0) return min(d, max((abs(p.x) - 30.0) * 0.9, 0.12));
        float edge = min(0.575 - abs(q.x), 0.725 - abs(q.y)) + 0.30, h = hash21(id), t = beat * PI + (h - 0.5) * 0.5, s = 0.95 + 0.14 * h;
        q += 0.10 * (float2(h, fract(h * 7.0)) - 0.5);
        float bob = 0.035 * abs(sin(t)), sw = 0.30 * sin(t);
        float3 b = float3(q.x, p.y - bob, q.y) / s; float a = clamp(b.y, 0.78, 1.32);
        float man = length(float3(b.x, (b.y - a) * 0.9, b.z * 1.3)) - 0.17;
        man = min(man, length(b - float3(0.0, 1.70, 0.02)) - 0.125);
        float2 l1 = float2(b.y, b.z), hip = float2(0.80, 0.0);
        float leg = min(max(hzSeg(l1, hip, float2(0.06, sw)) - 0.075, abs(b.x - 0.085) - 0.07), max(hzSeg(l1, hip, float2(0.06, -sw)) - 0.075, abs(b.x + 0.085) - 0.07));
        man = min(man, leg) * s;
        if (gmod(id.y, 6.0) < 0.5 && gmod(id.x, 4.0) < 0.5) {                                      // the banner bearer
            float3 f = float3(q.x - 0.16, p.y - bob, q.y - 0.16);
            man = min(man, max(length(f.xz) - 0.022, abs(f.y - 1.6) - 1.5));
            float w = 0.035 * sin(f.y * 4.0 - beat * PI + id.x);
            man = min(man, hzBox(float3(f.x + 0.27, f.y - 2.42, f.z - w), float3(0.27, 0.66, 0.012), 0.004));
        }
        return min(d, min(man * 0.85, edge));
    }
};
fragment float4 fs_march(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    MarchScene s;
    s.walk = 0.72 * (u.beat - 0.10 * sin(u.beat * TAU)); float gateZ = 96.0 - 0.55 * u.beat; s.beat = u.beat;
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(3.3, 4.4 + 0.25 * b, -9.0); ta = float3(0.0, 6.5 + 0.30 * b, 30.0); }
    else if (cut < 1.5) { ro = float3(-1.72, 0.62, -4.0 + 0.40 * b); ta = float3(0.6, 3.6, 12.0); }
    else if (cut < 2.5) { ro = float3(-20.0 + 0.8 * b, 13.0, 2.0); ta = float3(0.0, 0.0, 20.0 + 0.5 * b); }
    else { ro = float3(0.0, 7.0 + 0.8 * b, 6.0 + 0.6 * b); ta = float3(0.0, 15.0, 80.0); }
    ro += float3(6.0 * u.mouse.x, 4.0 * max(u.mouse.y, -0.1), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, cut > 1.5 && cut < 2.5 ? 1.5 : 1.25), l = normalize(float3(-0.62, 0.40, 0.45)), sky = clSky(rd.y, 1.0), col = sky;
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e4, t = hzMarch(s, ro, rd, 0.1, min(tf, 150.0), 96, 1.0);
    bool fl = t < 0.0 && tf < 400.0;
    if (fl) t = tf;
    float3 gn = float3(0.0); bool gate = false;                                               // the gate: two slabs and a lintel
    for (int i = 0; i < 3; i++) {
        float3 c = i < 2 ? float3(i == 0 ? -11.0 : 11.0, 19.0, gateZ) : float3(0.0, 40.5, gateZ), h = i < 2 ? float3(3.6, 19.0, 3.0) : float3(17.5, 3.0, 3.6), m = 1.0 / (rd + 1e-5), a = (c - h - ro) * m, e = (c + h - ro) * m, mn = min(a, e), mx = max(a, e);
        float t0 = max(mn.x, max(mn.y, mn.z)), t1 = min(mx.x, min(mx.y, mx.z));
        if (t0 < t1 && t0 > 0.0 && (t < 0.0 || t0 < t)) { t = t0; gate = true; fl = false; gn = t0 <= mn.x ? float3(-sign(rd.x), 0.0, 0.0) : t0 <= mn.y ? float3(0.0, -sign(rd.y), 0.0) : float3(0.0, 0.0, -sign(rd.z)); }
    }
    if (t > 0.0) {
        float3 x = ro + rd * t; fl = !gate && (fl || x.y < 0.012 + 0.0012 * t);
        float3 n = fl ? float3(0.0, 1.0, 0.0) : gate ? gn : hzNormal(s, x, 0.006 + 0.0006 * t);
        float sh = t < 60.0 ? hzShadow(s, x + n * 0.03, l, 0.05, 5.0, 14, 12.0) : 1.0, ao = fl ? 0.75 : clamp(0.35 + 0.5 * x.y, 0.0, 1.0);
        float2 cs = float2(1.15, 1.45), id = floor(float2(x.x, x.z - s.walk) / cs + 0.5); float2 q = float2(x.x, x.z - s.walk) - id * cs;
        bool cloth = !fl && !gate && x.y > 1.72 && x.y < 3.2 && gmod(id.y, 6.0) < 0.5 && gmod(id.x, 4.0) < 0.5 && q.x < 0.125 - 0.02 && q.x > -0.42 && x.y > 1.78 && abs(q.y - 0.16) < 0.14;
        float3 base = fl ? float3(0.30, 0.291, 0.27) : gate ? float3(0.085, 0.084, 0.082) * (0.8 + 0.4 * vnoise(x * float3(0.4, 1.6, 0.4))) : cloth ? RED : INK * 2.6;
        if (fl) base *= 1.0 - 0.10 * ago(hist, 0.01 * abs(x.z - gateZ)).x;
        col = clLit(base, n, l, sh, ao, 1.0);
        col = mix(sky, col, exp(-pow(t * 0.0095, 1.8)));
    }
    if (rd.z > 0.01) {                                                                    // the great cloth in the gate
        float tc = (gateZ - ro.z) / rd.z; float3 x = ro + rd * tc; float w = 1.2 * sin(x.y * 0.18 - u.beat * PI * 0.25) * (38.0 - x.y) / 38.0;
        if ((t < 0.0 || tc < t) && abs(x.x) < 4.6 && x.y > 9.0 && x.y < 37.6) { float f = 0.62 + 0.38 * sin(x.x * 2.1 + w * 2.0 + 0.8 * sin(x.y * 0.3)); col = mix(sky, RED * (0.55 + 0.75 * f), exp(-pow(tc * 0.0085, 1.7))); }
    }
    return epOut(col);
}

// 81. VIADUCT - bridges over nothing. The piers go down until the fog has them; black trains cross on the bar, each
// deck in its own direction, and one lamp in every train is red.
struct ViaScene {
    float beat;
    float deck(float k) const { return 9.0 * hash11(k * 1.7 + 0.4) - 4.0; }
    float map(float3 p) const {
        float k = floor(p.x / 15.0 + 0.5), x = p.x - 15.0 * k, y = p.y - deck(k), z = p.z + 4.0 * hash11(k + 7.0);
        float c = z - 7.0 * floor(z / 7.0) - 3.5, edge = 7.5 - abs(x) + 4.6;
        float tier = y > -13.0 ? y : y + 13.0 * floor(-y / 13.0), arch = max(length(float2(c, max(tier + 4.6, 0.0))) - 2.65, -(tier + 12.2));   // round arches, tier under tier
        float thick = 1.15 + 0.10 * floor(max(-y, 0.0) / 13.0), wall = max(max(abs(x) - thick, y), -arch);
        wall = min(wall, max(max(abs(x) - thick - 0.22, abs(y + 0.35) - 0.20), -1.0));                     // cornice
        wall = min(wall, max(abs(abs(x) - 1.25) - 0.07, abs(y - 0.28) - 0.30));                           // parapet
        float dir = gmod(k, 2.0) < 0.5 ? 1.0 : -1.0, s = dir * p.z - 30.0 * (beat - 4.0 * hash11(k + 3.0)), w = s - 240.0 * floor(s / 240.0) - 60.0;   // a train every eight beats
        float car = w - 5.2 * floor(w / 5.2) - 2.6;
        float train = max(hzBox(float3(x, y - 1.35, car), float3(0.85, 1.0, 2.45), 0.12), abs(w) - 57.0);
        if (abs(w) < 60.0) wall = min(wall, max(train, -30.0)); else wall = min(wall, max(abs(w) - 58.0, y > 3.0 ? y - 2.8 : 0.35));
        return min(wall * 0.9, edge);
    }
};
fragment float4 fs_viaduct(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    ViaScene s; s.beat = u.beat;
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(-8.0, 7.5 - 0.1 * b, -26.0 + 0.7 * b); ta = float3(9.0, -1.0, 12.0 + 0.7 * b); }
    else if (cut < 1.5) { ro = float3(7.0, -22.0 + 0.6 * b, -8.0 + 0.4 * b); ta = float3(1.0, 1.0, 10.0); }
    else { ro = float3(-34.0 + 0.5 * b, 13.0, -14.0); ta = float3(0.0, -7.0, 14.0 + 0.5 * b); }
    ro += float3(8.0 * u.mouse.x, 8.0 * u.mouse.y, 0.0);
    float3 rd = camRay(uv, ro, ta, cut < 0.5 ? 0.05 : 0.0, 1.25), l = normalize(float3(-0.70, 0.55, -0.45)), sky = mix(float3(0.36, 0.350, 0.325), float3(0.12, 0.12, 0.117), smoothstep(-0.35, 0.65, rd.y)), col = sky;
    float t = hzMarch(s, ro, rd, 0.1, 150.0, 92, 1.0);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.012 + 0.0008 * t);
        float k = floor(x.x / 15.0 + 0.5), y = x.y - s.deck(k), lx = x.x - 15.0 * k;
        bool train = y > 0.33 && abs(lx) < 0.90 && y < 2.4;
        float sh = hzShadow(s, x + n * 0.05, l, 0.1, 9.0, 14, 12.0), ao = hzOcc(s, x, n, 0.6);
        float2 g = float2(abs(n.x) > 0.5 ? x.z : x.x, x.y * 1.8); g.x += 0.5 * gmod(floor(g.y), 2.0); float2 f = abs(fract(g * 0.8) - 0.5);
        float3 base = train ? INK * 1.7 : float3(0.33, 0.320, 0.296) * (0.80 + 0.32 * hash21(floor(g * 0.8))) * (1.0 - 0.35 * smoothstep(0.455, 0.49, max(f.x, f.y)));
        col = clLit(base, n, l, sh, ao, 1.0);
        if (train && abs(n.x) > 0.6 && y > 1.45 && y < 1.95) {                                     // windows
            float dir = gmod(k, 2.0) < 0.5 ? 1.0 : -1.0, w = dir * x.z - 30.0 * (u.beat - 4.0 * hash11(k + 3.0)), c = w - 5.2 * floor(w / 5.2), v = abs(fract(c * 0.95) - 0.5);
            if (v < 0.33 && c > 0.4 && c < 4.8) col = floor(gmod(w / 5.2, 9.0)) == 3.0 ? RED * 2.2 : float3(1.0, 0.94, 0.80) * 0.9;
        }
        float depth = exp(-max(4.0 - x.y, 0.0) * 0.032);                                          // the fog lies below
        col = mix(sky, col, exp(-pow(t * 0.0125, 1.6)) * depth);
    }
    return epOut(col);
}

// 83. TWO CITIES - one is the mould of the other. The upper city is exactly what the lower one leaves free, so when they
// close there is no gap at all; they are held apart by the tune and come together on the drop.
struct Jaws { float gap, amp; float h(float2 id, constant float4* hist) const { float a = hash21(id + 0.3), b = hash21(floor(id / 3.0) + 5.0); return 0.6 + 8.5 * b * b * (0.45 + 0.55 * a) + 1.9 * a + 0.9 * ago(hist, 0.02 * length(id - floor(id / 40.0) * 40.0 - 20.0)).x * step(0.75, a); } };
fragment float4 fs_jaws(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    Jaws s;
    float cyc = u.beat / 32.0, k = floor(cyc), f = cyc - k;                                         // 28 beats to open, four to fall
    s.gap = f < 0.86 ? 1.6 + 17.0 * smoothstep(0.0, 0.70, f) : 18.6 * pow(max(1.0 - (f - 0.86) / 0.13, 0.0), 1.6) + 0.02; s.amp = 1.0;
    float cut = gmod(floor(u.beat / 16.0), 2.0);
    float3 ro = float3(2.6 * u.beat * 0.6, 0.0, 1.9 * u.beat * 0.6); ro.y = 6.6 + 0.5 * s.gap;
    float yaw = 0.6 + 0.25 * sin(u.beat * TAU / 64.0) + 1.5 * u.mouse.x, pitch = (cut < 0.5 ? -0.05 : 0.10) + u.mouse.y;
    float3 rd = camRay(uv, ro, ro + float3(sin(yaw), pitch, cos(yaw)), 0.12 * sin(u.beat * TAU / 32.0), 0.95), sky = float3(0.43, 0.418, 0.388) * (1.0 - 0.10 * abs(rd.y)), col = sky, l = normalize(float3(-0.60, 0.50, -0.42));
    float2 c = floor(ro.xz), sg = sign(rd.xz), inv = 1.0 / max(abs(rd.xz), float2(1e-5)), sd = ((c - ro.xz) * sg + 0.5 + 0.5 * sg) * inv;
    float t = 0.0, hit = -1.0, ht = 0.0; float3 n = float3(0.0); bool up = false; int face = 0;
    for (int i = 0; i < 96; i++) {
        float tn = min(sd.x, sd.y), h = s.h(c, hist), y0 = ro.y + rd.y * t, y1 = ro.y + rd.y * tn, top = h + s.gap;
        if (t > 1.2) {                                                                            // the camera's own cell is kept clear
            if (y0 < h) { hit = t; up = false; ht = h; n = face == 0 ? float3(-sg.x, 0.0, 0.0) : float3(0.0, 0.0, -sg.y); break; }
            if (y0 > top) { hit = t; up = true; ht = top; n = face == 0 ? float3(-sg.x, 0.0, 0.0) : float3(0.0, 0.0, -sg.y); break; }
            if (y1 < h) { hit = (h - ro.y) / rd.y; up = false; ht = h; n = float3(0.0, 1.0, 0.0); break; }
            if (y1 > top) { hit = (top - ro.y) / rd.y; up = true; ht = top; n = float3(0.0, -1.0, 0.0); break; }
        }
        t = tn; if (t > 75.0) break;
        if (sd.x < sd.y) { c.x += sg.x; sd.x += inv.x; face = 0; } else { c.y += sg.y; sd.y += inv.y; face = 1; }
    }
    if (hit > 0.0) {
        float3 x = ro + rd * hit, w = up ? float3(-l.x, -l.y, l.z) : l; float sh = 1.0, st = 0.0; float2 p = x.xz + n.xz * 0.02;
        float2 cc = floor(p), sg2 = sign(w.xz), i2 = 1.0 / max(abs(w.xz), float2(1e-5)), s2 = ((cc - p) * sg2 + 0.5 + 0.5 * sg2) * i2;
        for (int i = 0; i < 9; i++) { st = min(s2.x, s2.y); if (s2.x < s2.y) { cc.x += sg2.x; s2.x += i2.x; } else { cc.y += sg2.y; s2.y += i2.y; } float y = x.y + w.y * st, h = s.h(cc, hist); if (up ? y > h + s.gap : y < h) { sh = 0.0; break; } }
        float d = up ? x.y - ht : ht - x.y, ao = n.y == 0.0 ? mix(0.35, 1.0, exp(-d * 0.22)) : 1.0, id = hash21(c + 9.0);
        float3 base = up ? INK * 2.6 : float3(0.44, 0.428, 0.396) * (0.86 + 0.2 * id);
        if (n.y == 0.0) { float2 g = float2(abs(n.x) > 0.5 ? x.z : x.x, x.y) * float2(4.0, 2.2); float2 q = abs(fract(g) - 0.5); base *= q.x < 0.28 && q.y < 0.30 ? (up ? 1.9 : 0.42) : 1.0; }
        if (id > 0.985) base = RED;                                                               // in each city, a few red houses; they fit too
        float3 m = n; if (up) m.y = -m.y;
        col = clLit(base, m, up ? float3(w.x, -w.y, w.z) : l, sh, ao, up ? 0.8 : 1.0);
        col = mix(sky, col, exp(-pow(hit * 0.024, 1.8)));
    }
    float dark = smoothstep(1.2, 0.0, s.gap);
    return epOut(col * (1.0 - dark));
}

// 86. BLACK SUN - a stair for a whole people, and an eclipse. The moon takes the first half of the tune to arrive; at the
// drop it is dark, the fires are lit, and the corona is all the light there is.
struct StairScene {
    float folk(float3 p, float s) const { float2 c = float2(0.88, 1.0), q = float2(p.x, s), id = floor(q / c) + 0.5; q -= id * c; float k = hash21(id); return k > 0.42 ? clMan(float3(q.x + 0.3 * (k - 0.7), p.y - floor(id.y * c.y / 0.5) * 0.5, q.y), 1.25 + 0.3 * k) : 9.0; }
    float map(float3 p) const {
        float r = max(abs(p.x), abs(p.z - 60.0)), d = p.y;
        float lv = clamp(floor((46.0 - r) / 5.0), -1.0, 7.0), h = 4.6 * (lv + 1.0), up = 4.6 * (min(lv + 1.0, 7.0) + 1.0);           // eight terraces
        float in1 = 46.0 - 5.0 * (lv + 1.0);                                                      // the riser of the next one
        float py = min(p.y - h, max(r - in1, p.y - up) > 0.0 ? length(max(float2(r - in1, p.y - up), 0.0)) : -0.1);
        d = min(d, max(py, -2.0));
        float x = abs(p.x), s = (p.z - 60.0 + 51.6) * 0.92, st = floor(s / 0.5) * 0.5, y = clamp(st, 0.0, 36.8);                          // the great stair
        if (p.z < 60.0) { float f = (s - st) / 0.92, step1 = p.y < y ? p.y - y : p.y < y + 0.5 && s < 36.8 ? min(p.y - y, 0.5435 - f) : length(max(float2(0.5435 - f, p.y - y - 0.5), 0.0)); step1 = p.y > y + 0.5 ? min(step1, p.y - y) : step1;   // this tread and the next riser
            d = min(d, max(max(x - 4.4, step1), -s)); d = min(d, max(max(abs(x - 4.8) - 0.4, (p.y - clamp(s, 0.0, 36.8) - 0.9) * 0.70), -s)); }
        if (p.y > y - 0.3 && p.y < y + 2.4 && s > 0.0 && s < 36.8 && p.z < 60.0 && x < 4.6) {              // people on it
            float2 c = float2(0.88, 1.0), q = float2(p.x, s); q -= (floor(q / c) + 0.5) * c;
            d = min(d, folk(p, s)); d = min(d, max(min(0.44 - abs(q.x), 0.5 - abs(q.y)) + 0.16, 0.1));
        }
        return d;
    }
};
fragment float4 fs_blacksun(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    StairScene s;
    float m = u.beat < 32.0 ? pow(1.0 - u.beat / 32.0, 1.2) : u.beat < 56.0 ? 0.0 : -pow((u.beat - 56.0) / 8.0, 1.6) * 0.5, tot = smoothstep(0.10, 0.0, abs(m));
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro = cut < 0.5 ? float3(-9.0, 2.2, -8.0 + 0.5 * b) : cut < 1.5 ? float3(1.2, 9.6 + 0.2 * b, 13.0 + 0.2 * b) : cut < 2.5 ? float3(0.0, 1.7, -22.0 + 0.7 * b) : float3(-26.0 + 0.3 * b, 10.0, -14.0);
    float3 sun = normalize(float3(0.0, 0.62, 1.0)), ta = cut > 0.5 && cut < 1.5 ? float3(0.0, 27.0, 40.0) : float3(0.0, 21.0, 60.0);
    ro += float3(6.0 * u.mouse.x, 4.0 * max(u.mouse.y, -0.2), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, cut > 1.5 && cut < 2.5 ? 1.15 : 1.25);
    float3 c = normalize(float3(0.0, 0.60, 1.0)), r1 = normalize(cross(float3(0.0, 1.0, 0.0), c)), u1 = cross(c, r1); float2 q = float2(dot(rd, r1), dot(rd, u1)) / max(dot(rd, c), 0.02); float R = 0.235, d = length(q), dm = length(q - float2(m * 0.62, m * 0.22));
    float day = mix(1.0, 0.055, tot) * mix(1.0, 0.45, smoothstep(0.45, 0.10, abs(m)));
    float3 sky = clSky(rd.y, 1.0) * day, col = sky;
    if (dot(rd, c) > 0.0) {
        float an = atan2(q.y, q.x), ray = 0.55 * vnoise(float3(q / max(d, 1e-4) * 3.2 + 20.0, 0.12 * u.beat)) + 0.45 * vnoise(float3(q / max(d, 1e-4) * 10.0 + 60.0, 3.0)), wing = 0.7 + 0.5 * cos(2.0 * an);
        col += float3(1.0, 0.975, 0.92) * tot * exp(-(d - R) * mix(7.5, 3.2, ray * wing)) * (0.55 + 0.35 * u.kick) * step(R, d);                                                                  // corona
        col = mix(col, float3(2.6, 2.5, 2.3), smoothstep(R + 0.002, R - 0.002, d) * smoothstep(R - 0.002, R + 0.002, dm));
        col = mix(col, INK * 0.5 + sky * 0.10, smoothstep(R + 0.003, R - 0.001, dm) * (d < R + 0.02 || tot > 0.5 ? 1.0 : 0.0));
        col += RED * 3.0 * tot * smoothstep(0.006, 0.0, abs(d - R - 0.002)) * smoothstep(0.35, 0.75, vnoise(float3(q / max(d, 1e-4) * 4.0 + 9.0, 1.0)));                                    // prominences
    }
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e4, t = hzMarch(s, ro, rd, 0.1, min(tf, 170.0), 96, 0.95); bool fl = t < 0.0 && tf < 300.0; if (fl) t = tf;
    if (t > 0.0) {
        float3 x = ro + rd * t, n = fl ? float3(0.0, 1.0, 0.0) : hzNormal(s, x, 0.01 + 0.0006 * t), l = normalize(float3(-0.45, 0.62, -0.35));
        float sh = hzShadow(s, x + n * 0.05, l, 0.1, 9.0, 16, 60.0), ao = hzOcc(s, x, n, 0.5), sc = (x.z - 8.4) * 0.92;
        bool folk = !fl && abs(x.x) < 4.35 && sc > 0.0 && sc < 36.8 && s.folk(x, sc) < 0.02 + 0.0012 * t;
        float3 base = folk ? INK * 2.0 : float3(0.33, 0.320, 0.296) * (0.85 + 0.22 * vnoise(x * float3(0.6, 2.4, 0.6)));
        col = clLit(base, n, l, sh, ao, 1.0) * day;
        for (int i = 0; i < 6; i++) {                                                          // fires along the stair, lit one after another
            float k = floor((clamp(x.y, 2.0, 36.0)) / 6.0) + float(i / 2) - 1.0, side = gmod(float(i), 2.0) < 0.5 ? -1.0 : 1.0, on = tot * smoothstep(33.0 + k, 33.5 + k, u.beat + 0.0); if (k < 0.0 || k > 6.0) continue;
            float3 fp = float3(side * 4.8, k * 5.2 + 2.6, 8.4 + (k * 5.2 + 0.6) / 0.92), L = fp - x; float d2 = dot(L, L);
            col += base * float3(1.0, 0.13, 0.025) * on * (4.5 + 5.0 * ago(hist, k * 0.05).x) * max(dot(n, L) / sqrt(d2) * 0.8 + 0.2, 0.0) / (0.8 + 0.35 * d2);
        }
        col = mix(sky, col, exp(-pow(t * 0.0085, 1.8)));
    }
    for (int i = 0; i < 14; i++) { float k = float(i / 2), side = gmod(float(i), 2.0) < 0.5 ? -1.0 : 1.0; float3 fp = float3(side * 4.8, k * 5.2 + 2.2, 8.4 + (k * 5.2 + 0.6) / 0.92) - ro; float bb = dot(fp, rd), on = tot * smoothstep(33.0 + k, 33.5 + k, u.beat); if (bb > 0.0 && (t < 0.0 || bb < t + 1.2)) { float2 g = float2(length(cross(rd, fp)), 0.0); col += float3(1.0, 0.16, 0.03) * on * 0.10 / (0.05 + g.x * g.x) * 0.5; } }
    return epOut(col);
}

// 87. GIANT - it walks. Two bars of approach, then a step every two beats, and the city learns what a kick drum is.
struct GiantScene {
    float2 hip, knee[2], foot[2], sho, elb[2], hand[2]; float ride, shock[2]; float2 at[2];                  // the figure in its own plane: (z, y)
    float seg(float2 p, float x, float2 a, float2 b, float r0, float r1, float w) const { float2 d = b - a; float k = clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0); return max(length(p - a - d * k) - mix(r0, r1, k), abs(x) - w); }
    float body(float3 p) const {
        float2 q = p.zy; float d = 1e3;
        for (int i = 0; i < 2; i++) {
            float sd = i == 0 ? 1.0 : -1.0, x = p.x - 2.3 * sd, y = p.x - 5.0 * sd;
            d = min(d, min(seg(q, x, hip, knee[i], 2.0, 1.45, 1.55), seg(q, x, knee[i], foot[i] + float2(0.0, 1.3), 1.45, 1.05, 1.30)));
            d = min(d, hzBox(float3(x, q.y - foot[i].y - 0.75, q.x - foot[i].x - 0.9), float3(1.5, 0.75, 2.6), 0.15));
            d = min(d, min(seg(q, y, sho, elb[i], 1.35, 1.05, 1.1), seg(q, y, elb[i], hand[i], 1.05, 0.85, 0.95)));
        }
        d = min(d, seg(q, p.x, hip + float2(0.0, 0.6), sho - float2(0.0, 0.6), 1.9, 2.4, 3.9));
        return min(d, hzBox(float3(p.x, q.y - sho.y - 4.3, q.x - sho.x - 1.0), float3(1.45, 1.9, 1.6), 0.12));
    }
    float map(float3 p) const {
        float far = max(max(abs(p.x) - 7.5, abs(p.z - hip.x) - 11.0), p.y - 43.0), d = far > 2.0 ? far : body(p) * 0.92;
        // All roofs and both shock displacements fit below this plane.
        if (p.y > 9.6) return min(d, p.y - 9.4);
        float2 g = float2(p.x, p.z + ride), id = floor(g / 3.0), q = g - (id + 0.5) * 3.0; float k = hash21(id + 0.7), cx = (id.x + 0.5) * 3.0;
        float h = 0.9 + 3.6 * k * k + (abs(cx) > 17.0 ? 3.0 * k : 0.0), hop = 0.0;
        for (int i = 0; i < 2; i++) { float r = length(float2(cx, (id.y + 0.5) * 3.0 - ride) - at[i]), w = shock[i] - r; hop += 0.9 * exp(-w * w * 0.05) * exp(-shock[i] * 0.05) * step(0.0, shock[i]); }
        if (abs(cx) < 6.0) return min(d, min(p.y, max(abs(abs(p.x) - 6.0) * 0.9, 0.25)));                         // the avenue it uses
        float b = hzBox(float3(q.x, p.y - h * 0.5 - hop, q.y), float3(1.12, h * 0.5 + 0.02, 1.12), 0.02), edge = 1.5 - max(abs(q.x), abs(q.y)) + 0.38;
        return min(d, min(p.y, min(b, max(edge, 0.38))));
    }
};
static float2 gtKnee(float2 a, float2 b, float l1, float l2, float bend) { float2 d = b - a; float m = min(length(d), l1 + l2 - 0.01), x = (l1 * l1 - l2 * l2 + m * m) / (2.0 * m), h = sqrt(max(l1 * l1 - x * x, 0.0)); d = normalize(d); return a + d * x + bend * h * float2(-d.y, d.x); }
fragment float4 fs_giant(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    GiantScene s;
    float stride = 13.0, ph = u.beat / 4.0; s.ride = stride * ph;                                    // a full cycle is four beats: left, right
    for (int i = 0; i < 2; i++) {
        float f = fract(ph + (i == 0 ? 0.0 : 0.5)), z, y = 0.0;                                     // 0 = this foot lands
        if (f < 0.56) z = stride * (0.28 - f); else { float k = (f - 0.56) / 0.44, e = k * k * (3.0 - 2.0 * k); z = stride * mix(-0.28, 0.28, e); y = 5.2 * sin(PI * k) * (1.0 - 0.25 * k); }
        s.foot[i] = float2(z, y); float since = f * 4.0; s.shock[i] = 26.0 * since * 60.0 / u.bpm; s.at[i] = float2(i == 0 ? 2.3 : -2.3, stride * (0.28 - f)); 
    }
    float two = fract(ph * 2.0), dip = exp(-two * 7.0);
    s.hip = float2(0.6, 18.4 + 0.7 * sin(PI * two) - 0.9 * dip); s.sho = s.hip + float2(1.5, 12.0 - 0.4 * dip);
    for (int i = 0; i < 2; i++) {
        s.knee[i] = gtKnee(s.hip, s.foot[i] + float2(0.0, 1.3), 9.4, 9.4, 1.0);
        float a = 0.52 * sin(TAU * (ph + (i == 0 ? 0.25 : 0.75))); s.elb[i] = s.sho + 7.4 * float2(sin(a), -cos(a)); a += 0.42; s.hand[i] = s.elb[i] + 7.6 * float2(sin(a), -cos(a));
    }
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0), jolt = dip * 0.22;
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(-26.0 + 0.3 * b, 3.0, 44.0); ta = float3(0.0, 17.0, 0.0); }
    else if (cut < 1.5) { ro = float3(4.9, 1.1, 19.0 - 0.2 * b); ta = float3(-0.5, 15.0 + 0.2 * b, 0.0); }
    else if (cut < 2.5) { ro = float3(46.0, 24.0 - 0.3 * b, 12.0); ta = float3(0.0, 14.0, 2.0); }
    else { ro = float3(-15.0, 9.5, -34.0 + 0.2 * b); ta = float3(2.0, 18.0, 12.0); }
    ro += float3(10.0 * u.mouse.x, 8.0 * max(u.mouse.y, -0.05) + jolt * sin(u.time * 90.0), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.012 * dip * sin(u.time * 70.0), cut > 0.5 && cut < 1.5 ? 0.85 : 1.25), l = normalize(float3(-0.70, 0.46, 0.38)), sky = clSky(rd.y, 1.0), col = sky;
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e4, t = hzMarch(s, ro, rd, 0.1, min(tf, 140.0), 84, 1.0); bool fl = t < 0.0 && tf < 300.0; if (fl) t = tf;
    if (t > 0.0) {
        float3 x = ro + rd * t; fl = fl || x.y < 0.02 + 0.0012 * t; float3 n = fl ? float3(0.0, 1.0, 0.0) : hzNormal(s, x, 0.012 + 0.0006 * t);
        bool it = !fl && abs(x.x) < 7.4 && abs(x.z - s.hip.x) < 11.0 && s.body(x) < 0.08 + 0.002 * t;
        float sh = hzShadow(s, x + n * 0.06, l, 0.12, it ? 14.0 : 60.0, 14, 14.0), ao = hzOcc(s, x, n, it ? 0.9 : 0.5);
        float3 base = it ? INK * 2.7 * (0.8 + 0.5 * vnoise(x * float3(0.8, 0.5, 0.8))) : fl ? float3(0.22, 0.214, 0.20) : float3(0.40, 0.389, 0.36);
        if (!it && !fl) { float2 w = float2(abs(n.x) > 0.5 ? x.z + s.ride : x.x, x.y) * float2(2.2, 2.0), q = abs(fract(w) - 0.5); if (n.y < 0.5 && q.x < 0.24 && q.y < 0.27) base *= 0.35; }
        col = clLit(base, n, l, sh, ao, 1.0);
        float3 hd = float3(x.x, x.y - s.sho.y - 4.6, x.z - s.sho.x - 2.6);                               // one eye, a slit
        if (it && abs(hd.x) < 1.15 && abs(hd.y) < 0.17 && hd.z > -0.12) col = RED * 3.2;
        if (it) col += float3(0.05) * pow(1.0 - max(dot(n, -rd), 0.0), 3.0);
        for (int i = 0; i < 2 && !it; i++) { float r = length(x.xz - s.at[i]), w = r - s.shock[i]; col += float3(0.30, 0.29, 0.27) * exp(-w * w * 0.14) * exp(-s.shock[i] * 0.06) * step(0.1, s.shock[i]); }   // dust
        col = mix(sky, col, exp(-pow(t * 0.0098, 2.1)));
    }
    return epOut(col);
}
