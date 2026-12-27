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

// 82. LIGHTHOUSE - night, a heavy sea, and a beam that goes round once in eight beats. Nothing else gives light: where it
// is not, there is nothing to see. When it crosses the eye, that is the downbeat.
struct SeaScene {
    float t;
    float h(float2 p) const { return hn(p, 4); }
    float hn(float2 p, int oct) const {
        float s = 0.0, a = 1.5, f = 0.13; float2 q = p;
        for (int i = 0; i < oct; i++) {                                                   // crests are broken along their length, and lean on the swell below them
            float an = 0.75 * sin(float(i) * 2.3 + 0.6) + 0.45, c = cos(an), n = sin(an), g = vnoise2(q * f * 0.9 + float2(0.21 * t, 7.0 * float(i))), h = vnoise2(q * f * 0.45 - float2(3.0 * float(i), 0.16 * t));
            float w = (q.x * c + q.y * n) * f * 1.9 + 3.4 * g + t * (0.8 + 0.35 * float(i)), v = 1.0 - abs(sin(w));
            s += a * v * (0.35 + 0.65 * v) * (0.25 + 1.2 * h); q = float2(0.92 * q.x + 0.39 * q.y, -0.39 * q.x + 0.92 * q.y) + 0.35 * s; a *= 0.42; f *= 2.15;
        }
        return s - 1.0;
    }
    float tower(float3 p) const {
        float r = length(p.xz), rock = (length(float3(p.x, (p.y + 1.6) * 1.25, p.z)) - 5.1 - 0.35 * sin(p.x * 1.9 + 2.0 * p.y) * sin(p.z * 1.7)) * 0.75;
        float body = max(r - mix(1.45, 0.86, clamp((p.y - 1.0) / 13.0, 0.0, 1.0)), max(p.y - 14.0, -p.y));
        body = min(body, max(r - 1.30, abs(p.y - 14.1) - 0.16)); body = min(body, max(r - 0.95, abs(p.y - 16.35) - 0.12)); body = min(body, max(length(p - float3(0.0, 16.2, 0.0)) - 0.95, 16.35 - p.y));
        float a = atan2(p.z, p.x), rib = max(abs(r - 0.82) - 0.03, max(abs(p.y - 15.3) - 1.0, abs(sin(a * 4.0)) * r - 0.05));
        return min(rock, min(body, rib));
    }
    float map(float3 p) const { return tower(p); }
};
fragment float4 fs_lighthouse(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    SeaScene s; s.t = u.beat * PI / 8.0;
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro = cut < 0.5 ? float3(-7.0 + 0.2 * b, 3.4, -31.0 + 0.25 * b) : cut < 1.5 ? float3(12.0, 2.3, -14.0 + 0.1 * b) : float3(-26.0 + 0.4 * b, 17.0, -40.0), ta = cut < 0.5 ? float3(-1.0, 7.0, 0.0) : cut < 1.5 ? float3(0.0, 11.0, 0.0) : float3(0.0, 5.0, 0.0);
    ro.xy += float2(0.0, 0.25) * sin(u.beat * PI / 8.0) + 8.0 * u.mouse * float2(1.0, 0.4);
    float3 rd = camRay(uv, ro, ta, 0.03 * sin(u.beat * PI / 8.0 + 1.0), 1.2), lamp = float3(0.0, 15.3, 0.0);
    float2 eye = normalize(ro.xz); float turn = atan2(eye.y, eye.x) + u.beat * TAU / 8.0;                 // points at the eye on every eighth beat
    float3 dir = normalize(float3(cos(turn), -0.10, sin(turn)));
    float3 night = float3(0.0070, 0.0072, 0.0076) + float3(0.034) * exp(-max(rd.y, 0.0) * 7.0), col = night;
    float bb = dot(ro.xz, rd.xz), aa = max(dot(rd.xz, rd.xz), 1e-5), dd = bb * bb - aa * (dot(ro.xz, ro.xz) - 33.0), t = -1.0;
    if (dd > 0.0) t = hzMarch(s, ro, rd, max((-bb - sqrt(dd)) / aa, 0.1), max((-bb + sqrt(dd)) / aa, 0.1), 34, 1.0);
    float ts = rd.y < 0.02 ? max((ro.y - 1.9) / max(-rd.y, 1e-3), 0.1) : 1e4, te = rd.y < -0.002 ? min((ro.y + 1.0) / -rd.y, 125.0) : 125.0; if (ro.y < 1.9) ts = 0.3;
    if (t > 0.0) te = min(te, t);
    if (ts < te) {                                                                         // the sea alone: steps that lengthen, then a secant
        float a = ts, da = max(0.0, ro.y + rd.y * a - s.hn((ro + rd * a).xz, 3)), gr = pow(te / ts, 1.0 / 14.0);
        for (int i = 0; i < 14; i++) {
            float b2 = min(te, a * gr + 0.02), db = ro.y + rd.y * b2 - s.hn((ro + rd * b2).xz, 3);
            if (db < 0.0) { for (int k = 0; k < 3; k++) { float m = a + (b2 - a) * da / max(da - db, 1e-4), dm = ro.y + rd.y * m - s.h((ro + rd * m).xz); if (dm > 0.0) { a = m; da = dm; } else { b2 = m; db = dm; } } float hit = a + (b2 - a) * da / max(da - db, 1e-4); if (t < 0.0 || hit < t) t = hit; break; }
            a = b2; da = db; if (a >= te) break;
        }
    }
    float far = t > 0.0 ? t : 120.0;
    if (t > 0.0) {
        float3 x = ro + rd * t; bool sea = s.tower(x) > 0.03 + 0.002 * t;
        float e = 0.02 + 0.004 * t, sh0 = 0.0; float3 n;
        if (sea) { int oc = t > 40.0 ? 3 : 4; float h0 = s.hn(x.xz, oc); sh0 = h0; n = normalize(float3(h0 - s.hn(x.xz + float2(e, 0.0), oc), e, h0 - s.hn(x.xz + float2(0.0, e), oc))); float2 r = x.xz * 1.9; n = normalize(n + 0.10 * exp(-t * 0.03) * float3(vnoise2(r + u.time * 0.6) - 0.5, 0.0, vnoise2(r + 9.0 - u.time * 0.5) - 0.5)); }
        else n = hzNormal(s, x, 0.01);
        float3 L = lamp - x; float d = length(L); L /= d;
        float c = dot(-L, dir), beam = smoothstep(0.978, 0.996, c), spill = 0.030 * smoothstep(-0.2, 1.0, c);
        float3 base = sea ? float3(0.018) : x.y > 2.6 ? (gmod(floor((x.y - 1.0) / 2.6), 2.0) < 0.5 ? float3(0.60, 0.58, 0.53) : float3(0.030)) : float3(0.07, 0.068, 0.064);
        float dif = max(dot(n, L), 0.0) * (sea ? 1.0 : 0.6 + 0.4), light = (beam * 60.0 + spill * 60.0) / (1.0 + 0.006 * d * d);
        col = base * (light * dif + 0.16 * (0.6 + 0.4 * n.y));
        if (!sea && x.y > 13.0) col += base * 0.5 * exp(-abs(x.y - 15.3));
        if (sea) {
            float foam = smoothstep(0.60, 1.05, sh0 * 0.55 + 0.75 * vnoise2(x.xz * 2.2 + u.time * 0.2)) + smoothstep(1.4, 0.2, s.tower(x)) * vnoise2(x.xz * 4.0 - u.time);
            float3 r = reflect(rd, n); float sp = pow(max(dot(r, L), 0.0), 40.0);
            col += (float3(0.75, 0.73, 0.68) * clamp(foam, 0.0, 1.0) * (0.25 + 0.75 * dif) + float3(1.6) * sp) * light * 0.55 + float3(0.045) * pow(1.0 - max(dot(n, -rd), 0.0), 4.0) + float3(0.050) * clamp(foam, 0.0, 1.0);
        }
    }
    // the beam in the spray, both ways: stepped where the ray is nearest to its axis
    float3 w = ro - lamp; float a = dot(rd, dir), q = 1.0 - a * a, tn = clamp((a * dot(w, dir) - dot(w, rd)) / max(q, 0.01), 0.0, far), sum = 0.0, sp = 5.5 / max(sqrt(q), 0.18), j = hash21(in.uv * u.res + fract(u.time) * 71.0) - 0.5;
    for (int i = 0; i < 12; i++) {
        float f = (float(i) + 0.5 + j) / 6.0 - 1.0, tt = tn + sp * f * abs(f) * 4.0;
        if (tt < 0.0 || tt > far) continue;
        float3 x = ro + rd * tt - lamp; float d = length(x), c = dot(x, dir) / max(d, 0.01), r = d * sqrt(max(1.0 - c * c, 0.0)), wd = 0.28 + 0.085 * d;
        float g = exp(-r * r / (wd * wd) * 1.6) / (0.30 + 0.05 * d) * (c > 0.0 ? 1.0 : 0.45) * step(0.6, d);
        sum += g * (0.45 + 0.9 * vnoise(x * 0.35 + float3(0.8 * u.time, 0.0, 0.0))) * abs(f) * sp;
    }
    col += float3(1.0, 0.975, 0.90) * sum * 0.040;
    float face = max(dot(normalize(ro - lamp), dir), 0.0), seen = t > 0.0 && t < length(w) - 1.2 ? 0.0 : 1.0, near1 = length(cross(rd, normalize(lamp - ro)));
    if (dot(rd, lamp - ro) > 0.0) col += float3(1.0, 0.97, 0.88) * seen * (0.0010 / (0.00035 + near1 * near1) * (0.25 + 3.0 * pow(face, 60.0)) * 0.5 + 0.9 * pow(face, 400.0) * exp(-near1 * 2.6));
    float3 ship = float3(21.0 - 0.18 * u.beat, 1.1 + 0.5 * sin(u.beat * PI / 8.0 + 2.0), 26.0), so = ship - ro; float sb = dot(so, rd);  // someone out there
    if (sb > 0.0 && (t < 0.0 || sb < t)) col += RED * 2.6 * 0.00004 / (0.00002 + max(dot(so, so) - sb * sb, 0.0) / (sb * sb));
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

// 84. PENDULUM - fifteen iron balls, each cut to make one swing more than the last in sixty-four beats. The beam they hang
// from is as long at every place as physics needs, and at the end of the tune they are one line again.
fragment float4 fs_pendulum(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(-0.9, 1.5, -8.5 + 0.12 * b); ta = float3(0.5, 7.6, 10.0); }
    else if (cut < 1.5) { ro = float3(-17.0 + 0.2 * b, 1.3, -5.0); ta = float3(0.0, 8.6, 9.0); }
    else if (cut < 2.5) { ro = float3(2.0, 27.0, 11.0 + 0.25 * b); ta = float3(0.0, 0.0, 15.5 + 0.1 * b); }
    else { ro = float3(8.5, 1.6 + 0.2 * b, 36.0); ta = float3(-1.0, 6.5, 12.0); }
    ro += float3(8.0 * u.mouse.x, 5.0 * max(u.mouse.y, -0.1), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, 1.25), l = normalize(float3(-0.48, 0.80, -0.34)), sky = mix(float3(0.36, 0.350, 0.325), float3(0.105, 0.105, 0.103), smoothstep(0.0, 0.7, max(rd.y, 0.0))), col = sky;
    float best = rd.y < 0.0 ? -ro.y / rd.y : 1e4; int who = -1; float3 n = float3(0.0, 1.0, 0.0), C[15]; float R = 1.02;
    float thin = 0.0, zt = 1e4;
    for (int i = 0; i < 15; i++) {
        float k = float(i), N = 16.0 + k, L = 22.0 * 256.0 / (N * N), a = 0.62 * cos(u.beat / 64.0 * TAU * N);   // T ~ 1/N, so L ~ 1/N^2
        float z = 2.15 * k, py = 3.0 + L; C[i] = float3(L * sin(a), py - L * cos(a), z);
        float3 o = ro - C[i]; float bb = dot(o, rd), dd = bb * bb - dot(o, o) + R * R;
        if (dd > 0.0) { float h = -bb - sqrt(dd); if (h > 0.0 && h < best) { best = h; who = i; n = (o + rd * h) / R; } }
        float3 p = float3(0.0, py, z), v = C[i] - p, w = ro - p; float vv = dot(v, v), vd = dot(v, rd), wv = dot(w, v), wd = dot(w, rd), den = max(vv - vd * vd, 1e-4), q = clamp((wv - wd * vd) / den, 0.0, 1.0), tt = q * vd - wd;   // the wire
        if (tt > 0.0) { float r = length(w + rd * tt - v * q), px = 1.7 * tt / u.res.y; float c = smoothstep(0.030 + px, 0.030, r) * min(1.0, 0.045 / max(px, 0.001)); if (c > thin) { thin = c; zt = tt; } }
        // the beam: one bracket each, stepping down as the wires get shorter
        float3 lo = float3(-0.9, py, z - 1.075), hi = float3(0.9, py + 1.6, z + 1.075), m = 1.0 / (rd + 1e-5), t0 = (lo - ro) * m, t1 = (hi - ro) * m, mn = min(t0, t1), mx = max(t0, t1);
        float e = max(mn.x, max(mn.y, mn.z)), x1 = min(mx.x, min(mx.y, mx.z));
        if (e < x1 && e > 0.0 && e < best) { best = e; who = 20 + i; n = e <= mn.x ? float3(-sign(rd.x), 0.0, 0.0) : e <= mn.y ? float3(0.0, -sign(rd.y), 0.0) : float3(0.0, 0.0, -sign(rd.z)); }
    }
    for (int i = 0; i < 5; i++) {                                                               // visitors
        float k = float(i); float3 p = float3(4.6 + 2.2 * hash11(k) - 11.0 * step(2.5, k), 0.0, 3.0 + 6.0 * k), o = ro - p; float a = dot(rd.xz, rd.xz), bb = dot(o.xz, rd.xz), dd = bb * bb - a * (dot(o.xz, o.xz) - 0.045);
        if (dd > 0.0) { float t = (-bb - sqrt(dd)) / a, y = ro.y + rd.y * t; if (t > 0.0 && t < best && y > 0.0 && y < 1.45) { best = t; who = 40; n = normalize(float3(o.x + rd.x * t, 0.0, o.z + rd.z * t)); } }
        float3 hd = ro - p - float3(0.0, 1.62, 0.0); float hb = dot(hd, rd), h2 = hb * hb - dot(hd, hd) + 0.022; if (h2 > 0.0 && -hb > 0.0 && -hb - sqrt(h2) < best) { best = -hb - sqrt(h2); who = 40; n = float3(0.0, 0.5, 0.0); }
    }
    if (best < 500.0) {
        float3 x = ro + rd * best; float sh = 1.0, ao = 1.0;
        for (int i = 0; i < 15; i++) {
            if (i == who) continue;
            float3 o = C[i] - x; float al = dot(o, l), d2 = dot(o, o); if (al > 0.0) sh = min(sh, smoothstep(0.86, 1.0 + 0.045 * al, sqrt(max(d2 - al * al, 0.0)) / R));
            ao *= 1.0 - 0.8 * max(dot(n, o), 0.0) / sqrt(d2) * R * R / d2;
            float L = 22.0 * 256.0 / ((16.0 + float(i)) * (16.0 + float(i))), tb = (3.8 + L - x.y) / l.y; float2 q = abs(x.xz + l.xz * tb - float2(0.0, 2.15 * float(i))) - float2(0.9, 1.075);
            if (tb > 1.5) sh = min(sh, 1.0 - smoothstep(0.35, -0.35, q.x) * step(q.y, 0.0));
        }
        float3 base = who < 0 ? float3(0.235, 0.228, 0.212) : who == 7 ? RED : who < 20 ? INK * 2.4 : who < 40 ? float3(0.30, 0.291, 0.27) * (0.9 + 0.14 * vnoise(x * float3(1.0, 5.0, 1.0))) : INK;
        if (who < 0) { float2 q = abs(fract(x.xz / 2.15 + float2(0.0, 0.5)) - 0.5); base *= 1.0 - 0.18 * smoothstep(0.488, 0.496, max(q.x, q.y)) * smoothstep(60.0, 20.0, best); }
        col = clLit(base, n, l, sh, max(ao, 0.0), 1.0);
        if (who >= 0 && who < 20) col += float3(0.16) * pow(max(dot(n, normalize(l - rd)), 0.0), 34.0) * sh + float3(0.05) * pow(1.0 - max(dot(n, -rd), 0.0), 4.0);
        col = mix(sky, col, exp(-pow(best * 0.013, 2.2)));
    }
    if (zt < best) col = mix(col, INK * 2.0, thin * exp(-zt * 0.010));
    return epOut(col);
}

// 85. BELL - the bell is the size of a hill, and it swings over the clouds. The clapper meets the rim on the first beat of
// every bar; the ring you see in the cloud is the one you hear, leaving at its own speed.
struct BellScene {
    float2 sw, cl;                                                                       // cos, sin of the bell and of the clapper
    float prof(float y) const { float k = clamp(-y / 9.0, 0.0, 1.0); return 2.7 + 1.0 * k + 3.4 * k * k * k * k + 0.5 * smoothstep(0.10, 0.0, k) * -2.2; }   // half width, y from the crown down
    float3 loc(float3 p, float2 r) const { return float3(r.x * p.x + r.y * p.y, -r.y * p.x + r.x * p.y, p.z); }
    float map(float3 p) const {
        float3 q = loc(p - float3(0.0, 13.0, 0.0), sw); q.y += 1.4;
        float r = length(q.xz), w = prof(q.y), wall = abs(r - w + 0.30) - 0.30 - 0.22 * smoothstep(-7.0, -9.0, q.y);
        float bell = max(wall * 0.72, max(q.y, -9.0 - q.y)); bell = min(bell, max(r - w + 0.2, abs(q.y + 0.25) - 0.30));
        bell = min(bell, max(abs(r - w) - 0.10, min(abs(q.y + 7.0), min(abs(q.y + 7.5), abs(q.y + 1.4))) - 0.09));                    // bands
        float cr = max(length(float2(q.x, q.y - 0.7)) - 0.9, abs(q.z) - 0.5); bell = min(bell, cr);
        float3 c = loc(p - float3(0.0, 11.4, 0.0), cl); float rod = max(length(c.xz) - 0.22, max(c.y, -8.2 - c.y));
        bell = min(bell, min(rod, length((c + float3(0.0, 8.3, 0.0)) * float3(1.0, 0.8, 1.0)) - 0.92));
        float3 y = float3(p.x, p.y - 13.0, abs(p.z) - 9.6);
        float yoke = min(hzBox(float3(p.x, p.y - 13.4, p.z), float3(0.7, 0.7, 10.8), 0.08), hzBox(float3(abs(y.x) - 0.9 - max(-y.y, 0.0) * 0.22, y.y + 20.0, y.z), float3(0.65, 21.5, 0.8), 0.06) * 0.95);
        return min(bell, yoke);
    }
};
static float blCloud(float2 p, constant float4* hist, float t) { float r = length(p), w = ago(hist, r * 0.026).x; return -13.5 + 3.4 * epFbm(p * 0.075 + float2(0.03 * t, 0.0)) + 2.3 * w * w * exp(-r * 0.018); }
fragment float4 fs_bell(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    BellScene s;
    float a = 0.52 * cos(u.beat * PI / 4.0), c = clamp(-0.30 * cos(u.beat * PI / 4.0 + 0.5) * 2.4, a - 0.50, a + 0.50);
    s.sw = float2(cos(a), sin(a)); s.cl = float2(cos(c), sin(c));
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro = cut < 0.5 ? float3(-19.0 + 0.2 * b, -3.0, -12.5) : cut < 1.5 ? float3(1.5, -8.5 + 0.10 * b, -7.0) : float3(21.0 - 0.4 * b, 15.0, -22.0), ta = cut < 0.5 ? float3(1.5, 6.5, 0.0) : cut < 1.5 ? float3(-0.5, 8.5, 1.0) : float3(0.0, 1.5, 0.0);
    ro.xy += 8.0 * u.mouse;
    float3 rd = camRay(uv, ro, ta, 0.0, cut > 0.5 && cut < 1.5 ? 0.95 : 1.35), l = normalize(float3(-0.68, 0.45, -0.42)), sky = mix(float3(0.38, 0.369, 0.342), float3(0.085, 0.085, 0.084), smoothstep(-0.02, 0.65, rd.y)), col = sky;
    float t = hzMarch(s, ro, rd, 0.2, 90.0, 78, 1.0);
    if (rd.y < -0.01) {                                                                     // the cloud floor
        float tc = max((-9.0 - ro.y) / rd.y, 0.0), e = 0.5;
        for (int i = 0; i < 9; i++) { float3 x = ro + rd * tc; tc += (x.y - blCloud(x.xz, hist, u.time)) / max(-rd.y, 0.25) * 0.55; }
        if (tc > 0.0 && (t < 0.0 || tc < t)) {
            float3 x = ro + rd * tc; float h = blCloud(x.xz, hist, u.time), hx = blCloud(x.xz + float2(e, 0.0), hist, u.time) - h, hz = blCloud(x.xz + float2(0.0, e), hist, u.time) - h;
            float3 n = normalize(float3(-hx, e, -hz)); float2 q = x.xz - l.xz / l.y * (3.0 - x.y); float shade = 1.0 - 0.45 * smoothstep(8.5, 5.5, length(q - float2(13.0 * 0.0 - 8.0 * s.sw.y, 0.0)));
            col = float3(0.40, 0.390, 0.365) * (0.20 + 1.05 * max(dot(n, l), 0.0) * shade) ; col = mix(sky, col, exp(-pow(tc * 0.0125, 1.7))); t = -1.0;
        }
    }
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.012), q = s.loc(x - float3(0.0, 13.0, 0.0), s.sw), cp = s.loc(x - float3(0.0, 11.4, 0.0), s.cl);
        bool clap = min(length(cp.xz) - 0.24, length((cp + float3(0.0, 8.3, 0.0)) * float3(1.0, 0.8, 1.0)) - 0.95) < 0.0, yoke = !clap && (abs(x.z) > 7.8 || (q.y > 0.35 && abs(x.x) < 0.8));
        float sh = hzShadow(s, x + n * 0.06, l, 0.12, 16.0, 18, 12.0), ao = hzOcc(s, x, n, 0.8);
        float3 base = clap ? RED : yoke ? float3(0.30, 0.291, 0.27) : INK * 3.4;
        col = clLit(base, n, l, sh, ao, 1.0) + (yoke || clap ? float3(0.0) : float3(0.20, 0.195, 0.18) * pow(max(dot(n, normalize(l - rd)), 0.0), 22.0) * sh + float3(0.055) * pow(1.0 - max(dot(n, -rd), 0.0), 3.0));
        col = mix(sky, col, exp(-pow(t * 0.011, 2.0)) * smoothstep(-14.0, -6.0, x.y));
    }
    return epOut(col);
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
