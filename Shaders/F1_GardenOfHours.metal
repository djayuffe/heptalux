// 35. GARDEN OF HOURS - a garden in which time is tied in a knot. Every flower lives through one year, twelve beats long:
// bud, bloom, leaf-fall, frost. What date it is somewhere is the phase of a complex field whose zero line is a knot
// (Milnor's fibration), so all dates exist at once and a walk around the thread takes exactly a year. On the thread
// itself there is no date. New Year is a sheet hinged on the knot and sweeping through the garden like a page of a book,
// and every flower faces its own tomorrow. The knot is retied while the garden grows: ring, link, trefoil, cinquefoil.
constant float GPITCH = 0.25;
constant float GEDGE = 3.4;                                                   // the garden's radius
static float2 gardenKnot(float k, float2 a, float2 b) {
    float2 b2 = cmul(b, b);
    if (k < 0.5) return b;                                                   // a ring
    float2 a2 = cmul(a, a);
    if (k < 1.5) return a2 - b2;                                             // two linked rings
    float2 a3 = cmul(a2, a);
    if (k < 2.5) return a3 - b2;                                             // the trefoil
    return cmul(a3, a2) - b2;                                                // five crossings
}
static float2 gardenField(float3 x, float3 k) {                               // k: from, to, how far
    float r2 = dot(x, x), w = 1.0 / (1.0 + r2);
    float2 a = 2.0 * w * x.xy, b = w * float2(2.0 * x.z, r2 - 1.0), f = gardenKnot(k.x, a, b);
    return k.z > 0.0 ? mix(f, gardenKnot(k.y, a, b), k.z) : f;
}
static float gardenDate(float2 f, float clock) { return clock - atan2(f.y, f.x) / TAU; }      // in years; only the fraction means anything
static float3 gardenTomorrow(float3 x, float2 f, float3 k) {                   // direction in which the date runs ahead, not normalised
    float e = 0.01;
    float2 g = float2(-f.y, f.x) / max(dot(f, f), 1e-8);                      // derivative of the phase
    return -float3(dot(gardenField(x + float3(e, 0.0, 0.0), k) - f, g), dot(gardenField(x + float3(0.0, e, 0.0), k) - f, g), dot(gardenField(x + float3(0.0, 0.0, e), k) - f, g)) / (e * TAU);
}
static float gardenThread(float3 x, float2 f) { return length(f) * (1.0 + dot(x, x)) * 0.235; }    // distance to the knot, good near it
struct Bloom { float up, up2, ice, size; };
static Bloom gardenLife(float d) {                                            // d: date 0..1, 0 = New Year
    Bloom b;
    float open = smoothstep(0.06, 0.30, d), wilt = smoothstep(0.50, 0.72, d);
    b.ice = smoothstep(0.70, 0.80, d) * (1.0 - smoothstep(0.93, 1.0, d));
    b.up = mix(1.38, 0.22, open) - 0.85 * wilt;
    b.up2 = mix(1.45, 0.70, open) - 1.00 * wilt;
    b.size = mix(0.42, 1.0, open) * (1.0 - 0.30 * wilt * (1.0 - b.ice)) * (1.0 - 0.58 * smoothstep(0.93, 1.0, d));
    return b;
}
static float petal(float2 q, float z, float up, float3 r) {                    // q.x outwards; the blade is lifted by the angle up
    float c = cos(up), s = sin(up);
    float3 p = float3(c * q.x + s * z, q.y, c * z - s * q.x);
    p.z -= 0.22 * p.x * p.x - 0.5 * p.y * p.y;
    p.x -= r.x;
    float k0 = length(p / r), k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-4);
}
// x: distance, y: 0 outer petal, 1 inner petal, 2 heart, 3 ice
static float2 gardenFlower(float3 p, Bloom b) {
    float2 q = abs(p.xy);
    float m = dot(q, float2(-0.5, 0.8660254));
    if (m > 0.0) q -= 2.0 * m * float2(-0.5, 0.8660254);
    q.y = abs(q.y);                                                         // one twelfth of a turn is enough
    float2 o = float2(100.0, 0.0);
    if (b.ice < 0.99) {
        float a = petal(q, p.z, b.up, float3(0.47, 0.25, 0.045));
        float2 t = float2(0.8660254 * q.x + 0.5 * q.y, 0.8660254 * q.y - 0.5 * q.x);
        float c = petal(t, p.z - 0.03, b.up2, float3(0.33, 0.17, 0.040)), h = length(p - float3(0.0, 0.0, 0.05)) - 0.13;
        o = a < c ? float2(a, 0.0) : float2(c, 1.0);
        if (h < o.x) o = float2(h, 2.0);
    }
    if (b.ice > 0.01) {
        float arm = length(float2(q.x - clamp(q.x, 0.0, 0.92), q.y));
        float2 v = q - float2(0.36, 0.0), w = q - float2(0.62, 0.0), d = float2(0.5, 0.8660254);
        arm = min(arm, min(length(v - d * clamp(dot(v, d), 0.0, 0.30)), length(w - d * clamp(dot(w, d), 0.0, 0.18))));
        float i = max(arm - 0.045, abs(p.z) - 0.035);
        o = float2(b.ice > 0.99 ? i : mix(o.x, i, b.ice), b.ice > 0.5 ? 3.0 : o.y);
    }
    return o;
}
static float3 gardenSky(float3 rd, float date) {                               // far from the knot it is the same day everywhere
    float3 sp = float3(0.05, 0.12, 0.10), su = float3(0.12, 0.07, 0.17), au = float3(0.17, 0.07, 0.04), wi = float3(0.03, 0.07, 0.17);
    float f = fract(date) * 4.0;
    float3 c = f < 1.0 ? mix(sp, su, f) : f < 2.0 ? mix(su, au, f - 1.0) : f < 3.0 ? mix(au, wi, f - 2.0) : mix(wi, sp, f - 3.0);
    return c * (0.10 + 0.42 * pow(0.5 + 0.5 * rd.y, 2.0));
}
struct GardenEye { float3 ro, ta, k; float clock, bar, dist; };
static GardenEye gardenEye(constant U& u) {
    // the clock ticks: most of a month passes on the beat itself
    float bt = floor(u.beat), clock = (bt + 0.55 * smoothstep(0.0, 0.45, u.beat - bt) + 0.45 * (u.beat - bt)) / 12.0;
    float bar = u.beat / 3.0, s = bar < 5.5 ? 0.0 : bar < 9.5 ? 1.0 : bar < 17.5 ? 2.0 : 3.0;      // one bar to retie the thread
    float3 k = float3(s, 0.0, 0.0);
    if (bar > 4.5 && bar < 5.5) k = float3(0.0, 1.0, smoothstep(4.5, 5.5, bar));
    if (bar > 8.5 && bar < 9.5) k = float3(1.0, 2.0, smoothstep(8.5, 9.5, bar));
    if (bar > 16.5 && bar < 17.5) k = float3(2.0, 3.0, smoothstep(16.5, 17.5, bar));
    float a = 0.5 + 0.17 * u.st + u.mouse.x * 2.5, el = 0.55 + 0.45 * sin(u.st * 0.21) + u.mouse.y * 1.2;
    float dist = 4.7 - 1.5 * smoothstep(0.0, 9.0, bar) + 1.3 * smoothstep(9.0, 12.0, bar) - 2.6 * smoothstep(13.0, 21.0, bar) + 3.2 * smoothstep(21.5, 24.0, bar);
    float3 ro = dist * float3(cos(el) * cos(a), cos(el) * sin(a), sin(el)), ta = float3(0.35 * sin(u.st * 0.3), 0.3 * cos(u.st * 0.23), 0.0) * smoothstep(5.0, 2.0, dist);
    GardenEye o;
    o.ro = ro; o.ta = ta; o.k = k; o.clock = clock; o.bar = bar; o.dist = dist;
    return o;
}
// Once a frame: which cells hold a flower, where, how big, which way it faces and what date it has there.
constant int GN = 28;
kernel void garden_plant(constant U& u [[buffer(0)]], device float4* bed [[buffer(1)]], uint2 g [[thread_position_in_grid]]) {
    GardenEye e = gardenEye(u);
    float3 c = float3(float(int(g.x) % GN), float(int(g.x) / GN), float(g.y)) - float(GN / 2);
    int at = (int(g.y) * GN * GN + int(g.x)) * 3;
    float h = hash31(c + 0.5);
    bed[at] = float4(0.0);
    if (h >= 0.42) return;
    float3 ce = (c + 0.5 + 0.26 * (float3(fract(h * 91.7), fract(h * 317.3), fract(h * 713.9)) - 0.5)) * GPITCH;
    float2 f = gardenField(ce, e.k);
    if (dot(ce, ce) > GEDGE * GEDGE || gardenThread(ce, f) < 0.10) return;     // nothing can grow where there is no date
    float R = GPITCH * (0.30 + 0.13 * fract(h * 57.3)) * smoothstep(0.25, 0.7, length(e.ro - ce)), da = fract(gardenDate(f, e.clock) + 0.05 * (fract(h * 1931.0) - 0.5)), sp = h * 40.0;
    float3 n = normalize(gardenTomorrow(ce, f, e.k)), e1 = normalize(cross(n, abs(n.z) < 0.9 ? float3(0.0, 0.0, 1.0) : float3(1.0, 0.0, 0.0))), e2 = cross(n, e1);
    bed[at] = float4(ce, R * gardenLife(da).size);
    bed[at + 1] = float4(n, da);
    bed[at + 2] = float4(e1 * cos(sp) + e2 * sin(sp), h);
}
fragment float4 fs_garden(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], const device float4* bed [[buffer(5)]]) {
    GardenEye eye = gardenEye(u);
    float3 ro = eye.ro, ta = eye.ta, k = eye.k;
    float clock = eye.clock, dist = eye.dist;
    float3 rd = camRay(centred(in.uv, u.res), ro, ta, 0.25 * sin(u.st * 0.13), 1.45);
    float3 col = gardenSky(rd, clock + 0.25);
    float qb = dot(ro, rd), disc = qb * qb - dot(ro, ro) + GEDGE * GEDGE;
    if (disc <= 0.0) return float4(col, 1.0);
    float t0 = max(-qb - sqrt(disc), 0.0), t1 = -qb + sqrt(disc), th = 1e9;

    // the flowers: one per occupied cell; rays that miss its bounding sphere cost next to nothing
    float3 sg = float3(rd.x < 0.0 ? -1.0 : 1.0, rd.y < 0.0 ? -1.0 : 1.0, rd.z < 0.0 ? -1.0 : 1.0), inv = GPITCH / (abs(rd) + 1e-6);
    float3 org = ro / GPITCH, c = floor(org + rd * (t0 / GPITCH)), side = (sg * (c - org) + sg * 0.5 + 0.5) * inv;
    float3 hp = float3(0.0), hn = float3(0.0);
    float date = 0.0, id = 0.0, hid = 0.0, r0 = 0.0;
    Bloom life;
    life.up = 0.0; life.up2 = 0.0; life.ice = 0.0; life.size = 1.0;
    float3 A = float3(1.0, 0.0, 0.0), B = float3(0.0, 1.0, 0.0), N = float3(0.0, 0.0, 1.0);
    int left = 60;
    for (int tries = 0; tries < 4 && th > 1e8 && left > 0; tries++) {
        // neighbouring rays run in lockstep: first let all of them find a flower they may hit, then look at the flowers
        int at = -1;
        for (; left > 0 && at < 0; left--) {
            float m = min(side.x, min(side.y, side.z));
            float3 g = c + float(GN / 2);
            if (g.x >= 0.0 && g.y >= 0.0 && g.z >= 0.0 && g.x < float(GN) && g.y < float(GN) && g.z < float(GN)) {
                int q = ((int(g.z) * GN + int(g.y)) * GN + int(g.x)) * 3;
                float4 f = bed[q];
                float3 w = ro - f.xyz;
                float b = dot(w, rd);
                if (f.w > 0.0 && b * b - dot(w, w) + 1.05 * f.w * f.w > 0.0) at = q;
            }
            if (m > t1) left = 1;
            if (side.x == m) { c.x += sg.x; side.x += inv.x; } else if (side.y == m) { c.y += sg.y; side.y += inv.y; } else { c.z += sg.z; side.z += inv.z; }
        }
        if (at < 0) break;
        float4 f0 = bed[at], f1 = bed[at + 1], f2 = bed[at + 2];
        float3 w = (ro - f0.xyz) / f0.w, y = cross(f1.xyz, f2.xyz), lo = float3(dot(w, f2.xyz), dot(w, y), dot(w, f1.xyz)), ld = float3(dot(rd, f2.xyz), dot(rd, y), dot(rd, f1.xyz));
        float b = dot(w, rd), q = sqrt(max(b * b - dot(w, w) + 1.05, 0.0)), tt = max(-b - q, 0.0), te = -b + q;
        Bloom bl = gardenLife(f1.w);
        for (int j = 0; j < 10 && tt < te; j++) {
            float2 d = gardenFlower(lo + ld * tt, bl);
            if (d.x < 0.014) { th = tt * f0.w; id = d.y; hp = lo + ld * tt; break; }
            tt += max(d.x * 0.88, 0.028);
        }
        if (th < 1e8) { life = bl; date = f1.w; hid = f2.w; A = f2.xyz; B = y; N = f1.xyz; r0 = length(f0.xyz); }
    }
    if (th < 1e8) {
        float e = 0.02, d0 = gardenFlower(hp, life).x;
        hn = float3(gardenFlower(hp + float3(e, 0.0, 0.0), life).x, gardenFlower(hp + float3(0.0, e, 0.0), life).x, gardenFlower(hp + float3(0.0, 0.0, e), life).x) - d0;
        hn = normalize(hn + 1e-6);
        float3 n = A * hn.x + B * hn.y + N * hn.z;
        if (dot(n, rd) > 0.0) n -= rd * dot(n, rd) * 1.02;
        float rad = length(hp.xy), v = fract(hid * 2311.0), autumn = smoothstep(0.42, 0.66, date), bud = 1.0 - smoothstep(0.06, 0.26, date);
        // spring green, a summer of its own colour, gold and rust, frost
        float3 own = v < 0.34 ? float3(1.0, 0.045, 0.24) : v < 0.62 ? float3(0.40, 0.06, 0.95) : v < 0.82 ? float3(1.0, 0.20, 0.10) : float3(0.07, 0.20, 1.0);
        float3 alb = mix(own, float3(1.0, 0.80, 0.72), id == 1.0 ? 0.38 : 0.22 * smoothstep(0.9, 0.1, rad));
        alb *= 0.75 + 0.25 * cos(rad * 14.0);
        alb = mix(alb, mix(float3(0.95, 0.38, 0.02), float3(0.62, 0.06, 0.015), v), autumn);
        alb = mix(alb, float3(0.14, 0.50, 0.06), bud);
        if (id == 2.0) alb = mix(float3(1.0, 0.72, 0.12), float3(0.35, 0.18, 0.08), autumn);
        if (id == 3.0) alb = float3(0.36, 0.66, 1.0);
        // each flower stands in the light of its own season
        float yr = date * TAU;
        float3 L = normalize(float3(cos(yr) * 0.7, 0.5, 0.65 + 0.35 * sin(yr))), sun = mix(float3(1.25, 1.10, 0.85), float3(1.35, 0.75, 0.35), autumn);
        sun = mix(sun, float3(0.55, 0.80, 1.35), life.ice);
        float dif = max(dot(n, L), 0.0), back = pow(max(dot(rd, L), 0.0), 2.0) * (id < 1.5 ? 0.8 : 0.1), fr = pow(1.0 - max(-dot(n, rd), 0.0), 3.0);
        float3 lit = alb * (sun * (dif + back) + float3(0.09, 0.11, 0.18)) * (0.45 + 0.55 * smoothstep(0.05, 0.6, rad)) * 1.1;
        lit += sun * pow(max(dot(reflect(rd, n), L), 0.0), 40.0) * (0.35 + 2.2 * life.ice) + alb * fr * 0.35;
        float ny = date < 0.5 ? date : 1.0 - date;                             // midnight passes and the flower lights up
        lit += float3(1.0, 0.86, 0.60) * exp(-ny * 45.0) * 2.2;
        lit += alb * step(0.86, fract(hid * 77.7)) * ago(hist, r0 * 0.25).z * 1.3;
        col = mix(col, lit, exp(-max(th - max(dist - 2.2, 0.3), 0.0) * 0.30));
    }

    // the thread and the page of midnight, marched with steps that shrink towards the knot
    float dk = qb * qb - dot(ro, ro) + 2.7 * 2.7, t = dk > 0.0 ? max(-qb - sqrt(dk), 0.0) : 1.0, end = dk > 0.0 ? min(-qb + sqrt(dk), th) : 0.0, tl = t, clear = 1.0, last = 0.0, cc = cos(clock * TAU), cs = sin(clock * TAU);
    float3 light = float3(0.0);
    for (int i = 0; i < 26 && t < end; i++) {
        float3 x = ro + rd * t;
        float2 f = gardenField(x, k);
        float d = gardenThread(x, f), st = clamp(d * 0.70, 0.024, 0.36), g = f.y * cc - f.x * cs;      // the field turned back by the clock: midnight is its positive real axis
        light += (float3(1.0, 0.55, 0.16) * 0.00075 / (d * d + 0.00030) + float3(0.9, 0.15, 0.5) * 0.0022 / (d + 0.05) * smoothstep(0.7, 0.0, d)) * min(st, end - t) * (3.2 + 4.0 * u.kick);
        if (i > 0 && (g > 0.0) != (last > 0.0) && f.x * cc + f.y * cs > 0.0) {   // a page lies between the two samples
            float tc = mix(tl, t, last / (last - g));
            float3 y = ro + rd * tc;
            float2 fy = gardenField(y, k);
            float dy = gardenThread(y, fy), edge = smoothstep(2.65, 1.5, length(y));
            float3 n = normalize(gardenTomorrow(y, fy, k));
            float gl = 1.0 - abs(dot(n, rd)), ripple = 0.5 + 0.5 * cos(dy * 42.0 - u.time * 5.0);
            float3 film = 0.5 + 0.5 * cos(TAU * (gl * 1.4 + dy * 0.5 + float3(0.0, 0.33, 0.62)));
            float al = edge * (0.10 + 0.55 * gl * gl * gl);
            light += clear * edge * mix(float3(1.0, 0.72, 0.40), film * film * 1.3, 0.65) * (0.018 + 0.62 * gl * gl * gl * gl + 0.05 * ripple * (0.4 + u.lead) + 0.45 * exp(-dy * 14.0));
            clear *= 1.0 - al;
        }
        last = g; tl = t;
        t += st;
    }
    return float4(col * clear + light, 1.0);
}
