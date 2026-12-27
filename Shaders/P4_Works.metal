// Ten great works (88-97): machines, crowds and weather, in the same few inks.
static float wkBox(float3 ro, float3 rd, float3 lo, float3 hi, thread float3& n) {                // nearest hit in front, or 1e5
    float3 m = 1.0 / (rd + float3(1e-6)), a = (lo - ro) * m, b = (hi - ro) * m, mn = min(a, b), mx = max(a, b);
    float t0 = max(mn.x, max(mn.y, mn.z)), t1 = min(mx.x, min(mx.y, mx.z));
    if (t0 > t1 || t0 < 0.0) return 1e5;
    n = t0 <= mn.x ? float3(-sign(rd.x), 0.0, 0.0) : t0 <= mn.y ? float3(0.0, -sign(rd.y), 0.0) : float3(0.0, 0.0, -sign(rd.z));
    return t0;
}

// 88. ARCHIVE - a shaft with no floor, and in its walls everything that was ever filed. On each beat some drawers come
// out; on the snare one of them is the right one.
struct ArchiveScene {
    float beat;
    float open(float2 id, float w) const {
        float h = hash21(id * 1.7 + w * 31.0), k = floor(beat * 0.5 + h * 8.0), g = hash21(id + float2(k * 3.1, w * 7.0)), f = fract(beat * 0.5 + h * 8.0);
        return g > 0.80 ? 1.75 * hzEase(f * 2.2) * (1.0 - smoothstep(0.70, 0.98, f)) : 0.0;
    }
    float map(float3 p) const {
        float2 a = abs(p.xz); bool side = a.x > a.y; float w = side ? (p.x > 0.0 ? 0.0 : 1.0) : (p.z > 0.0 ? 2.0 : 3.0), d = 7.0 - max(a.x, a.y);
        float2 q = float2(side ? p.z : p.x, p.y), c = float2(1.4, 0.875), id = floor(q / c), f = q - (id + 0.5) * c;
        float tier = p.y - 7.0 * floor(p.y / 7.0), led = max(max(d - 1.25, abs(tier - 0.09) - 0.09), -d), rail = max(abs(d - 1.18) - 0.035, abs(tier - 0.62) - 0.52);
        rail = max(rail, -min(abs(fract(q.x * 2.2) - 0.5) / 2.2 - 0.030, 0.93 - tier + 0.0));                                    // a gallery every eight rows
        float s = min(d + 0.05, min(led, rail));
        if (tier > 0.875) { float e = open(id, w); s = min(s, hzBox(float3(f.x, f.y, d - e * 0.5), float3(0.655, 0.392, e * 0.5 + 0.03), 0.02)); if (d < 2.0) s = min(s, max(min(0.70 - abs(f.x), 0.4375 - abs(f.y)) + 0.14, 0.14)); else s = min(s, d - 1.85); }
        float mk = floor(p.y / 7.0) * 4.0 + w, mx = 4.6 * (hash11(mk * 1.3 + 0.7) * 2.0 - 1.0);
        if (hash11(mk + 3.0) > 0.45) s = min(s, clMan(float3(q.x - mx, tier - 0.18, d - 0.62), 1.45));
        return s;
    }
};
fragment float4 fs_archive(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    ArchiveScene s; s.beat = u.beat;
    float cut = gmod(floor(u.beat / 16.0), 3.0), sw = u.beat * TAU / 64.0;
    float3 ro = float3(2.6 * sin(sw * 2.0), -1.15 * u.beat + 0.3, 2.6 * cos(sw * 2.0)), dir = cut < 0.5 ? float3(-0.35 * sin(sw * 2.0), -1.0, 0.25) : cut < 1.5 ? float3(cos(sw * 3.0), 0.10, sin(sw * 3.0)) : float3(0.30, 1.0, 0.18);
    dir.xz += 1.2 * u.mouse;
    float3 rd = camRay(uv, ro, ro + dir, 0.6 * sw, cut > 0.5 && cut < 1.5 ? 1.0 : 1.15), l = normalize(float3(0.34, 0.86, -0.38)), fog = float3(0.030, 0.029, 0.027), up = float3(0.50, 0.486, 0.45);
    float3 back = mix(fog, up, smoothstep(0.55, 1.0, rd.y)), col = back;
    float t = hzMarch(s, ro, rd, 0.05, 75.0, 84, 0.95);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.006 + 0.0006 * t);
        float2 a = abs(x.xz); bool side = a.x > a.y; float w = side ? (x.x > 0.0 ? 0.0 : 1.0) : (x.z > 0.0 ? 2.0 : 3.0), d = 7.0 - max(a.x, a.y); float2 q = float2(side ? x.z : x.x, x.y), c = float2(1.4, 0.875), id = floor(q / c), f = q - (id + 0.5) * c;
        float tier = x.y - 7.0 * floor(x.y / 7.0), e = s.open(id, w), ao = hzOcc(s, x, n, 0.30), sh = hzShadow(s, x + n * 0.03, l, 0.06, 5.0, 12, 14.0);
        float mk = floor(x.y / 7.0) * 4.0 + w, mx = 4.6 * (hash11(mk * 1.3 + 0.7) * 2.0 - 1.0); bool man = hash11(mk + 3.0) > 0.45 && clMan(float3(q.x - mx, tier - 0.18, d - 0.62), 1.45) < 0.03 + 0.001 * t;
        float3 base = man ? INK : tier < 1.16 && d > 0.05 ? float3(0.050, 0.049, 0.047) : float3(0.38, 0.369, 0.342) * (0.80 + 0.3 * hash21(id + w * 9.0));
        if (!man && tier > 0.875 && abs(n.y) < 0.5 && e * 0.98 < d + 0.03) {                             // the front of a drawer: label and handle
            if (abs(f.x) < 0.24 && abs(f.y - 0.10) < 0.095) base = e > 0.3 && hash21(id + floor(u.beat * 0.5) * 2.0) > 0.72 ? RED * 1.5 : PAPER * 0.95;
            if (abs(f.x) < 0.17 && abs(f.y + 0.15) < 0.026) base = INK;
        } else if (!man && n.y > 0.5 && e > 0.2 && d < e && tier > 0.9) base = PAPER * (0.55 + 0.45 * step(0.25, fract(d * 14.0)));          // the files
        col = clLit(base, n, l, sh, ao, 0.72);
        col = mix(back, col, exp(-pow(t * 0.030, 1.6)));
    }
    return epOut(col);
}

// 89. ENGINE - four pairs of wheels as high as a house. The rods are a true crank train: the big one runs from the third
// wheel's pin to a piston that can only go straight. One turn is two beats, and the ground goes by at the rim's speed.
struct EngineScene {
    float ang, run;
    float map(float3 p) const {
        float side = abs(p.z), d = p.y;
        // The rails and ground extend beyond the locomotive. Test the empty
        // corridor first, then skip the running gear above the wheel tops.
        if (side > 5.1) return min(d, side - 5.0);
        if (p.y < 7.6) {
        float2 pin = 1.35 * float2(cos(ang), -sin(ang));
        float k = clamp(floor(p.x / 6.9 + 0.5), -1.0, 2.0); float2 q = float2(p.x - 6.9 * k, p.y - 3.25);
        float r = length(q), a = atan2(q.y, q.x) + ang, z = side - 2.5;
        float tyre = max(abs(r - 2.98) - 0.22, abs(z) - 0.33), flange = max(abs(r - 3.12) - 0.14, abs(z + 0.40) - 0.08), hub = max(r - 0.62, abs(z) - 0.46);
        float sp = a - TAU / 14.0 * floor(a * 14.0 / TAU + 0.5), spoke = max(max(abs(r * sin(sp)) - mix(0.17, 0.10, r / 3.0), abs(z) - 0.13), r - 2.9);
        float cw = max(max(r - 2.85, 1.55 - r * cos(a - PI)), abs(z) - 0.24);                               // counterweight, opposite the pin
        d = min(d, min(min(tyre, flange), min(hub, min(spoke * 0.9, cw))));
        float2 c = float2(p.x, p.y - 3.25) - pin;                            // coupling rod: all pins move alike
        float zr = side - 3.12, rod = max(length(float2(max(abs(c.x - 3.45) - 10.35, 0.0), c.y)) - 0.21, abs(zr) - 0.10);
        float bx = c.x - 6.9 * clamp(floor(c.x / 6.9 + 0.5), -1.0, 2.0); rod = min(rod, max(length(float2(bx, c.y)) - 0.40, abs(zr) - 0.17));
        float2 P = pin + float2(0.0, 3.25);
        rod = min(rod, max(hzSeg(p.xy, P, float2(P.x - sqrt(169.0 - pin.y * pin.y), 3.25)) - 0.20, abs(side - 3.42) - 0.11));       // connecting rod
        float hx = P.x - sqrt(169.0 - pin.y * pin.y); rod = min(rod, hzBox(float3(p.x - hx, p.y - 3.25, side - 3.42), float3(0.55, 0.50, 0.26), 0.05));     // crosshead
        rod = min(rod, max(length(float2(p.y - 3.25, side - 3.42)) - 0.13, max(p.x - hx, -17.2 - p.x)));
        rod = min(rod, hzBox(float3(p.x + 12.6, abs(p.y - 3.25) - 0.66, side - 3.42), float3(2.5, 0.09, 0.20), 0.02));                                     // slide bars
        d = min(d, rod);
        float cyl = max(length(float2(p.y - 3.25, side - 3.42)) - 1.35, abs(p.x + 17.3) - 2.2); cyl = min(cyl, max(length(float2(p.y - 3.25, side - 3.42)) - 1.50, abs(abs(p.x + 17.3) - 2.05) - 0.16)); d = min(d, cyl);
        } else d = min(d, p.y - 6.6);
        if (p.y > 4.2) {
        float boiler = max(length(p.yz - float2(9.6, 0.0)) - 2.75, max(-21.0 - p.x, p.x - 13.5)); float b2 = p.x + 21.0 - 5.6 * floor((p.x + 21.0) / 5.6);
        boiler = min(boiler, max(length(p.yz - float2(9.6, 0.0)) - 2.85, max(abs(b2 - 2.8) - 0.14, max(-21.0 - p.x, p.x - 13.5))));
        boiler = min(boiler, max(length(p.yz - float2(9.6, 0.0)) - 2.95, abs(p.x + 20.4) - 0.7));
        boiler = min(boiler, max(length(p.xz + float2(18.0, 0.0)) - mix(1.05, 1.3, smoothstep(13.6, 14.4, p.y)), max(p.y - 14.5, 11.5 - p.y))); boiler = min(boiler, length((p - float3(-5.0, 12.1, 0.0)) * float3(1.0, 0.75, 1.0)) - 1.2);
        boiler = min(boiler, hzBox(p - float3(17.0, 9.0, 0.0), float3(3.4, 4.6, 3.1), 0.1)); boiler = min(boiler, hzBox(float3(p.x + 2.0, p.y - 6.55, side - 3.0), float3(19.0, 0.10, 0.75), 0.02));
        boiler = min(boiler, hzBox(float3(p.x + 1.0, p.y - 5.6, side - 1.75), float3(20.0, 0.9, 0.18), 0.02)); d = min(d, boiler);
        } else d = min(d, 4.35 - p.y);
        d = min(d, hzBox(float3(0.0, p.y - 0.10, side - 2.5), float3(1e3, 0.16, 0.16), 0.02));
        float sx = p.x + run; sx -= 1.9 * floor(sx / 1.9 + 0.5); d = min(d, hzBox(float3(sx, p.y + 0.02, p.z), float3(0.42, 0.10, 4.0), 0.02));
        if (p.x > 16.0) d = min(d, clMan(float3(p.x - 19.0, p.y - 6.0, p.z - 2.6), 1.55));
        return d;
    }
};
fragment float4 fs_engine(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    EngineScene s; s.ang = -u.beat * PI; s.run = 3.2 * u.beat * PI; s.ang = gmod(s.ang, TAU); s.run = gmod(s.run, 1.9 * 64.0);
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(-25.0 + 0.5 * b, 2.0, -15.0); ta = float3(-6.0 + 0.4 * b, 5.6, -1.0); }
    else if (cut < 1.5) { ro = float3(3.0 - 0.3 * b, 3.1, -9.6); ta = float3(3.0 - 0.3 * b, 3.5, 0.0); }
    else if (cut < 2.5) { ro = float3(-34.0 + 0.4 * b, 1.1, -5.2); ta = float3(-10.0, 6.6, 0.6); }
    else { ro = float3(16.0 - 0.8 * b, 7.5, -21.0); ta = float3(0.0, 6.0, 0.0); }
    ro += float3(6.0 * u.mouse.x, 3.0 * max(u.mouse.y, -0.2), 0.0); ro.y += 0.035 * sin(u.beat * TAU * 2.0);
    float3 rd = camRay(uv, ro, ta, 0.0, 1.3), l = normalize(float3(-0.45, 0.62, -0.62)), sky = clSky(rd.y, 1.0), col = sky;
    float t0 = 0.1; if (ro.z < -5.2 && rd.z > 0.0) t0 = max((-5.0 - ro.z) / rd.z, 0.1);     // nothing stands on this side of the running boards
    float t = hzMarch(s, ro, rd, rd.y < 0.0 ? min(t0, max(-ro.y / rd.y - 0.5, 0.1)) : t0, 90.0, 60, 0.98);
    if (t < 0.0 && rd.y < -0.001) t = min(-ro.y / rd.y, 400.0);
    if (t > 0.0) {
        float3 x = ro + rd * t; bool fl = x.y < 0.012 + 0.001 * t; float3 n = fl ? float3(0.0, 1.0, 0.0) : hzNormal(s, x, 0.008);
        float k = clamp(floor(x.x / 6.9 + 0.5), -1.0, 2.0), r = length(float2(x.x - 6.9 * k, x.y - 3.25)), side = abs(x.z);
        float sh = hzShadow(s, x + n * 0.03, l, 0.06, 12.0, 9, 14.0), ao = hzOcc(s, x, n, 0.5);
        bool rod = side > 2.99 && side < 3.75 && x.y < 5.2 && x.y > 1.0 && x.x > -14.9, wheel = !rod && r < 3.3 && side > 1.95 && side < 3.0 && x.y < 6.4;
        float metal = rod || (wheel && r > 2.77) ? 1.0 : 0.0;
        float3 base = fl ? float3(0.20, 0.194, 0.18) * (0.8 + 0.5 * hash21(floor(float2(x.x + s.run, x.z) * 7.0))) : rod ? float3(0.46, 0.45, 0.42) : wheel ? (r > 2.77 ? float3(0.34, 0.33, 0.31) : RED) : x.y < 0.4 ? float3(0.12, 0.115, 0.108) : INK * 2.6;
        col = clLit(base, n, l, sh, ao, 1.0) + (fl ? float3(0.0) : (0.06 + 0.5 * metal) * float3(0.9, 0.88, 0.82) * pow(max(dot(n, normalize(l - rd)), 0.0), 30.0) * sh + float3(0.035) * pow(1.0 - max(dot(n, -rd), 0.0), 3.0));
        col = mix(sky, col, exp(-pow(t * 0.017, 2.0)));
    }
    float3 st = float3(0.0); float sum = 0.0;                                                    // exhaust: four beats of steam to the turn
    for (int i = 0; i < 7; i++) { float a = fract(u.beat * 2.0) + float(i), w = 1.2 + 1.15 * a; float3 c = float3(-18.0 + 6.0 * a + 0.35 * a * a, 15.0 + 3.0 * sqrt(a) * 1.6, 0.0), o = c - ro; float bb = dot(o, rd), d2 = dot(o, o) - bb * bb; if (bb > 0.0 && (t < 0.0 || bb < t)) { float3 x = ro + rd * bb; sum += exp(-d2 / (w * w) * (1.1 + 1.6 * vnoise(x * 0.7 + float3(-6.0 * u.beat * 0.4, float(i), 0.0)))) * exp(-a * 0.36) * 0.75; } }
    col = mix(col, float3(0.52, 0.505, 0.47), 1.0 - exp(-sum * 1.3));
    return epOut(col);
}

// 90. LAUNCH - the bow comes out of the fog and goes on coming. Black above the line, red below it; the figures along its
// stem are the depth of water it needs.
struct ShipScene {
    float at;
    float2 beam(float y, float z) const { float k = clamp((z - max(20.0 - y, 0.0) * 0.16 * 0.0 + (y - 20.0) * 0.22) / 62.0, 0.0, 1.0), full = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k), fl = mix(0.42 + 0.58 * smoothstep(-6.0, 26.0, y), 1.0, smoothstep(0.15, 0.7, k)); return float2(12.5 * full * fl, k); }
    float map(float3 p) const {
        float z = p.z - at, top = 27.0 + 5.0 * exp(-max(z, 0.0) * 0.045); float2 b = beam(min(p.y, 32.0), z);
        float hull = max((abs(p.x) - b.x) * 0.80, max(p.y - top, -(z + (p.y - 20.0) * 0.22) * 0.9)); hull = max(hull, z - 230.0);
        hull = min(hull, max(abs(abs(p.x) - b.x) - 0.22, max(abs(p.y - top + 0.35) - 0.16, -z)));                          // rubbing strake
        float3 q = float3(abs(p.x), p.y - 27.0, z);
        float d = min(hull, hzBox(q - float3(0.0, 4.5, 76.0), float3(9.0, 6.5, 24.0), 0.2)); d = min(d, hzBox(q - float3(0.0, 12.5, 62.0), float3(11.0, 1.9, 5.0), 0.2)); d = min(d, hzBox(q - float3(0.0, 9.5, 130.0), float3(8.4, 4.0, 55.0), 0.2));
        float f = q.z - 28.0 * clamp(floor(q.z / 28.0 + 0.5), 3.0, 6.0); d = min(d, max(length(float2(q.x, f + q.y * 0.12 - 2.0)) - 4.2, abs(q.y - 17.0) - 12.0));
        d = min(d, max(length(float2(q.x, z - 34.0 + q.y * 0.08)) - 0.55, abs(q.y - 15.0) - 18.0));
        float3 an = float3(q.x - b.x - 0.1, p.y - 20.5, z - 9.5); d = min(d, hzBox(an, float3(0.45, 1.7, 0.35), 0.1)); d = min(d, hzBox(an + float3(0.0, 1.5, 0.0), float3(0.5, 0.35, 1.45), 0.1));                                                                    // anchor
        return d;
    }
};
fragment float4 fs_launch(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    ShipScene s; float cut = gmod(floor(u.beat / 16.0), 3.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    s.at = cut < 0.5 ? 34.0 - 1.9 * b : cut < 1.5 ? 11.0 - 0.75 * b : 20.0 - 2.4 * b;
    float3 ro = cut < 0.5 ? float3(-13.0, 2.2, -13.0) : cut < 1.5 ? float3(7.5, 1.5, -11.0) : float3(-44.0, 9.0, -14.0), ta = cut < 0.5 ? float3(1.0, 16.0, 22.0) : cut < 1.5 ? float3(-1.0, 17.0, 10.0) : float3(2.0, 15.0, 42.0);
    ro.y += 0.4 * sin(u.beat * PI / 4.0); ro += float3(8.0 * u.mouse.x, 5.0 * max(u.mouse.y, -0.1), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.03 * sin(u.beat * PI / 4.0 + 0.6), cut > 0.5 && cut < 1.5 ? 1.0 : 1.25), l = normalize(float3(-0.62, 0.52, -0.55)), sky = clSky(rd.y, 1.0), col = sky;
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e4, far = 1e4; float bx = 13.6, i0 = max((-bx * sign(rd.x) - ro.x) / (abs(rd.x) < 1e-4 ? 1e-4 : rd.x), 0.2); if (abs(ro.x) < bx) i0 = 0.2;
    float t = hzMarch(s, ro, rd, i0, min(tf, 260.0), 96, 1.0);
    float3 X = ro + rd * (t > 0.0 ? t : tf), R = rd, mul = float3(1.0); bool sea = t < 0.0 && tf < 900.0, seen = t > 0.0; float foam = 0.0; far = seen ? t : tf;
    if (sea) {
        float z = X.z - s.at; float2 bm = s.beam(0.0, z + 4.4), p = X.xz * 0.16 + float2(0.0, 0.35 * u.beat); float e = 0.12, n0 = epFbm(p), nx = epFbm(p + float2(e, 0.0)) - n0, nz = epFbm(p + float2(0.0, e)) - n0, out1 = abs(X.x) - bm.x;
        float w = exp(-abs(out1 - max(z + 4.4, 0.0) * 0.30) * mix(0.75, 0.16, clamp(z / 80.0, 0.0, 1.0))) * step(-5.5, z) * exp(-max(z, 0.0) * 0.012);                       // the wave it pushes
        foam = clamp(w * (0.55 + 0.9 * vnoise2(X.xz * 0.9 + float2(0.0, 1.5 * u.beat))) * (0.8 + 0.5 * ago(hist, 0.01 * max(z, 0.0)).x) + 0.9 * exp(-max(out1, 0.0) * 1.1) * step(-4.4, z), 0.0, 1.0) * smoothstep(0.32, 0.62, vnoise2(X.xz * 2.1 + float2(0.0, 2.4 * u.beat)) + 0.45 * w);
        float3 n = normalize(float3(-nx * 1.5 / (1.0 + 0.02 * tf), 1.0, -nz * 1.5 / (1.0 + 0.02 * tf))); R = reflect(rd, n); R.y = abs(R.y); mul = float3(0.03 + 0.97 * pow(1.0 - max(dot(n, -rd), 0.0), 5.0));
        float t2 = hzMarch(s, X, R, 0.3, 120.0, 26, 1.0); if (t2 > 0.0) { X += R * t2; seen = true; }
    }
    float3 body = clSky(R.y, 1.0);
    if (seen) {
        float3 x = X, n = hzNormal(s, x, 0.03), q = float3(x.x, x.y, x.z - s.at); float ao = sea ? 1.0 : hzOcc(s, x, n, 1.2), sh = sea ? 1.0 : hzShadow(s, x + n * 0.12, l, 0.25, 20.0, 12, 12.0);
        bool upper = q.y > 27.6 && q.z > 45.0, hullp = !upper && q.y < 32.5;
        float3 base = upper ? (q.y > 44.5 - 0.0 && q.y < 56.0 ? (q.y > 52.5 ? INK * 2.0 : RED) : PAPER * 0.62) : q.y < 3.6 ? RED * 0.9 : q.y < 4.2 ? PAPER * 0.8 : INK * 2.5;
        if (hullp && abs(n.x) > 0.25) {
            float2 g = float2(q.z / 6.0 + 0.5 * gmod(floor(q.y / 2.6), 2.0), q.y / 2.6), f = abs(fract(g) - 0.5); base *= 1.0 - 0.28 * smoothstep(0.480, 0.493, max(f.x, f.y)); base *= 0.88 + 0.22 * hash21(floor(g));   // plates
            float2 ph = float2(fract(q.z / 3.2) - 0.5, (q.y - 21.6) / 3.2); if (q.z > 16.0 && length(ph) < 0.10) base = float3(0.75, 0.70, 0.58);                                                          // portholes, lit
            float zz = q.z + (q.y - 20.0) * 0.22, m = floor(q.y / 2.0), dg = floor((zz - 1.4) / 0.95); float2 cc = float2((x.x < 0.0 ? 1.0 - fract((zz - 1.4) / 0.95) : fract((zz - 1.4) / 0.95)) * 6.0, (1.0 - fract(q.y / 2.0)) * 10.0 - 1.5);
            if (q.y > 0.0 && q.y < 18.0 && dg >= 0.0 && dg < 2.0) { float num = m * 2.0 + 14.0, pick = (x.x < 0.0) == (dg < 0.5) ? gmod(num, 10.0) : floor(num / 10.0); base = mix(base, PAPER, glyphBit(uint(48.0 + pick), cc)); }     // draught marks
        } else if (upper && abs(n.y) < 0.5) { float2 f = abs(fract(float2(abs(n.x) > 0.5 ? q.z : q.x, q.y - 0.3) * float2(0.42, 0.40)) - 0.5); if (f.x < 0.28 && f.y < 0.22 && q.y < 43.0) base = INK * 3.0; }
        body = clLit(base, n, l, sh, ao, 1.0) + float3(0.045) * pow(max(dot(n, normalize(l - R)), 0.0), 20.0); body = mix(clSky(R.y, 1.0), body, exp(-pow(length(x - ro) * 0.0072, 2.0)));
    }
    col = sea ? float3(0.012) + body * mul * 0.95 : body;
    if (sea) { col = mix(col, float3(0.62, 0.605, 0.56), foam); col = mix(sky, col, exp(-pow(far * 0.0075, 1.6))); }
    for (int i = 0; i < 2; i++) {                                                               // two in a boat, in the way
        float3 c = float3(cut > 1.5 ? -21.0 : cut > 0.5 ? 3.0 : -7.5, 0.25 + 0.2 * sin(u.beat * PI / 4.0), cut < 0.5 ? 4.0 : 3.0), o = ro - c; float tb = -dot(o.xz, normalize(ro.xz - c.xz)) / dot(rd.xz, normalize(ro.xz - c.xz)); float3 x = ro + rd * tb - c; float lx = dot(x.xz, normalize(float2(-(ro.z - c.z), ro.x - c.x)));
        float bt = max(abs(lx) - 2.3 + 0.7 * max(0.5 - x.y, 0.0), max(x.y - 0.42 - 0.05 * lx * lx, -0.35 - x.y)), px = 0.0016 * tb, mn = min(length(float2(lx - (float(i) * 1.7 - 0.85), x.y - 1.62)) - 0.19, max(abs(lx - (float(i) * 1.7 - 0.85)) - 0.22, abs(x.y - 0.85) - 0.62));
        if (tb > 0.0 && tb < far + 3.0) col = mix(col, INK * 1.2, smoothstep(px, -px, min(bt, mn)));
    }
    return epOut(col);
}

// 91. STAIRWELL - one stair, wound round nothing. Everybody goes down it, a step on every beat, and nobody passes.
struct WellScene {
    float beat;
    float map(float3 p) const {
        float r = length(p.xz), a = atan2(p.z, p.x) / TAU, pitch = 5.2, y = p.y - pitch * a, lv = floor(y / pitch + 0.5), h = y - pitch * lv;            // h above the ramp of this turn
        float n = 26.0, s = a * n, st = floor(s), f = s - st, rise = pitch / n, top = rise * (st + 1.0 - s), d;
        float slab = max(max(3.1 - r, r - 7.6), max(h - top, -0.62 - h + 0.0));                                                                     // treads on a smooth soffit
        d = max(slab * 0.78, -4.0); d = min(d, 9.0 - r > 0.0 ? 7.6 - r + 0.0 : 9.0); d = r > 7.6 ? min(d, 0.0) : min(d, 7.6 - r);
        float bal = abs(f - 0.5) * TAU * r / n; d = min(d, max(length(float2(bal, r - 3.25)) - 0.035, abs(h - 0.65) - 0.62)); d = min(d, length(float2(r - 3.25, (h - 1.28) * 0.95)) - 0.085);
        float g = (s + 26.0 * lv + beat - 0.12 * sin(beat * TAU)) / 3.0, id = floor(g), w = (g - id - 0.5) * 3.0 * TAU * r / n;                                         // the people, three steps apart
        if (h < 2.4 && h > -0.3) { float k = hash11(id * 0.713 + 0.1); if (k > 0.25) d = min(d, clMan(float3(w, h - top - 0.02 * sin(beat * TAU), r - 4.6 - 1.6 * k), 1.35 + 0.25 * k)); d = min(d, max(1.5 * TAU * r / n - abs(w) + 0.25, 0.25)); }
        return d;
    }
};
fragment float4 fs_well(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    WellScene s; s.beat = u.beat;
    float cut = gmod(floor(u.beat / 24.0), 3.0), sw = u.beat * TAU / 96.0;
    float3 ro = cut > 0.5 && cut < 1.5 ? float3(1.9 * cos(-sw * 4.0), -0.62 * u.beat, 1.9 * sin(-sw * 4.0)) : float3(1.1 * cos(sw * 2.0), -0.62 * u.beat, 1.1 * sin(sw * 2.0)), dir = cut < 0.5 ? float3(0.06, -1.0, 0.04) : cut < 1.5 ? float3(cos(-sw * 4.0 + 0.7), -0.85, sin(-sw * 4.0 + 0.7)) : float3(0.05, 1.0, 0.06);
    dir.xz += 1.2 * u.mouse;
    float3 rd = camRay(uv, ro, ro + dir, sw * 3.0, cut > 0.5 && cut < 1.5 ? 0.95 : 1.05), l = normalize(float3(0.22, 0.92, 0.30)), back = rd.y > 0.0 ? float3(0.80, 0.78, 0.72) : float3(0.012), col = back;
    float t = hzMarch(s, ro, rd, 0.05, 80.0, 92, 0.90);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.006 + 0.0005 * t); float r = length(x.xz), a = atan2(x.z, x.x) / TAU, y = x.y - 5.2 * a, lv = floor(y / 5.2 + 0.5), h = y - 5.2 * lv;
        float g = (a * 26.0 + 26.0 * lv + u.beat - 0.12 * sin(u.beat * TAU)) / 3.0, id = floor(g), k = hash11(id * 0.713 + 0.1), st = a * 26.0, top = 0.2 * (floor(st) + 1.0 - st), w = (g - id - 0.5) * 3.0 * TAU * r / 26.0;
        bool man = h < 2.4 && h > -0.3 && k > 0.25 && clMan(float3(w, h - top - 0.02 * sin(u.beat * TAU), r - 4.6 - 1.6 * k), 1.35 + 0.25 * k) < 0.02 + 0.001 * t, rail = r < 3.36 && h > 0.0, wall = r > 7.5;
        float ao = hzOcc(s, x, n, 0.4), key = 0.30 + 0.70 * smoothstep(7.6, 2.4, r);
        float3 base = man ? (gmod(id, 11.0) < 0.5 ? RED * 1.2 : INK) : rail ? INK * 1.5 : wall ? float3(0.40, 0.389, 0.36) : n.y > 0.6 ? float3(0.46, 0.447, 0.415) : float3(0.27, 0.262, 0.243);
        col = clLit(base, n, l, wall ? 0.35 : 1.0, ao, key); if (n.y < -0.3) col += base * 0.13 * ao;                                                                 // light from below, thrown up by the treads
        col *= 1.0 + 0.10 * ago(hist, 0.02 * t).x;
        col = mix(back, col, exp(-pow(t * 0.021, 1.8)));
    }
    return epOut(col);
}

// 92. MILLS - a plain of windmills, white on a dark sky. All of them turn together; the gust that starts each row can be
// seen crossing the field. A blade passes its tower on the beat.
struct MillScene {
    float beat;
    float turn(float2 id) const { return -beat * TAU / 6.0 - 0.10 * id.y; }
    float map(float3 p) const {
        float2 c = float2(38.0, 46.0), id = floor(p.xz / c + 0.5), q = p.xz - id * c; q.x += 7.0 * (hash21(id) - 0.5);
        float H = 30.0, r = length(q), d = max(r - mix(1.15, 0.62, clamp(p.y / H, 0.0, 1.0)), p.y - H);
        d = min(d, hzBox(float3(q.x, p.y - H - 0.3, q.y - 0.6), float3(0.85, 0.85, 2.4), 0.3));
        float3 h = float3(q.x, p.y - H - 0.3, q.y + 2.6); d = min(d, length(h * float3(1.0, 1.0, 0.7)) - 1.05);
        float a = atan2(h.y, h.x) - turn(id), s = TAU / 3.0; a -= s * floor(a / s + 0.5); float R = length(h.xy), bx = R * cos(a), by = R * sin(a), w = mix(1.05, 0.22, clamp((bx - 3.0) / 15.5, 0.0, 1.0)) * smoothstep(0.4, 3.4, bx);
        d = min(d, max(max(abs(by + 0.35 * w) - 0.22 - w * 0.75, abs(h.z + 0.03 * bx + by * 0.18) - 0.10 - 0.16 * exp(-bx * 0.25)), bx - 19.0) * 0.85);
        float edge = min(19.0 - abs(p.x - id.x * c.x), 23.0 - abs(p.z - id.y * c.y)) + 5.0;
        return min(p.y + 1.4 * sin(p.x * 0.035) * sin(p.z * 0.028 + 1.0), min(d, max(edge, 1.0)));
    }
};
fragment float4 fs_mills(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    MillScene s; s.beat = u.beat;
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro = cut < 0.5 ? float3(-17.0, 3.0, -40.0 + 0.9 * b) : cut < 1.5 ? float3(4.0 + 0.2 * b, 1.8, -11.0) : float3(-60.0 + 1.2 * b, 46.0, -78.0), ta = cut < 0.5 ? float3(4.0, 21.0, 20.0) : cut < 1.5 ? float3(-1.0, 27.0, 0.0) : float3(20.0, 8.0, 60.0);
    ro += float3(12.0 * u.mouse.x, 10.0 * max(u.mouse.y, -0.1), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, cut > 0.5 && cut < 1.5 ? 0.80 : 1.2), l = normalize(float3(-0.60, 0.42, -0.68)); float cl = epFbm(rd.xz / (0.12 + max(rd.y, 0.0)) * 0.55 + float2(0.05 * u.beat, 0.0));
    float3 sky = mix(float3(0.27, 0.263, 0.245), float3(0.028, 0.029, 0.030), smoothstep(-0.02, 0.42, rd.y)) * (0.72 + 0.65 * smoothstep(0.35, 0.75, cl)), col = sky;
    float t = hzMarch(s, ro, rd, 0.2, 260.0, 88, 0.98); if (t < 0.0 && rd.y < -0.004) t = min(-ro.y / rd.y, 600.0);
    if (t > 0.0) {
        float3 x = ro + rd * t; bool fl = x.y < 1.75 && length(x.xz - floor(x.xz / float2(38.0, 46.0) + 0.5) * float2(38.0, 46.0) + float2(7.0 * (hash21(floor(x.xz / float2(38.0, 46.0) + 0.5)) - 0.5), 0.0)) > 1.25; float3 n = hzNormal(s, x, fl ? 0.2 : 0.02);
        float2 c = float2(38.0, 46.0), id = floor(x.xz / c + 0.5), q = x.xz - id * c; q.x += 7.0 * (hash21(id) - 0.5); float R = length(float2(q.x, x.y - 30.3)), sh = hzShadow(s, x + n * 0.1, l, 0.2, fl ? 60.0 : 8.0, 16, 22.0);
        float3 base = float3(0.60, 0.585, 0.54);
        if (fl) { float g = sin(x.x * 1.9 + 1.2 * sin(x.z * 0.05)) * exp(-t * 0.045), wind = ago(hist, clamp(0.012 * (x.z + 80.0), 0.0, 3.0)).x; base = float3(0.055, 0.0535, 0.050) * (0.75 + 0.35 * g) * (1.0 + 1.3 * wind * wind) * (0.8 + 0.4 * vnoise2(x.xz * 0.4)); }
        else if (R > 14.5 && R < 17.0 && q.y < -1.5) base = RED;
        col = clLit(base, n, l, sh, fl ? 1.0 : 0.85, 1.0); col = mix(sky, col, exp(-pow(t * 0.0056, 2.2)));
    }
    return epOut(col);
}

// 93. PRESS - an endless web of paper over endless rollers. The path is exact, tangent to tangent, so the print can be
// laid on by length: the same line of type passes every roller, and each roller turns at the speed of the paper.
constant uchar PR_TEXT[64] = { 'T','H','E',' ','N','I','G','H','T',' ','W','A','S',' ','S','E','T',' ','I','N',' ','B','L','A','C','K',' ','A','N','D',' ','T',
                               'H','E',' ','M','O','R','N','I','N','G',' ','I','N',' ','W','H','I','T','E',' ','B','Y',' ','O','N','E',' ','H','A','N','D',' ' };
struct PressScene {
    float speed;
    // x = distance to the paper, y = distance along it, z = distance to the roller
    float3 web(float2 p) const {                                                                 // p = (z, y)
        float i = floor(p.x / 3.0 + 0.5), odd = gmod(i, 2.0), x = p.x - 3.0 * i, y = odd < 0.5 ? p.y : -p.y, m = abs(x); float2 c = float2(m, y - 2.4);
        float r = length(c), a = atan2(c.x, c.y), half1 = 4.02097, s, d; float2 e = float2(sin(1.37333), cos(1.37333)), dir = float2(e.y, -e.x), q = c - e; float along = dot(q, dir);
        if (a < 1.37333 && c.y > -0.2) { d = abs(r - 1.03) - 0.018; s = a; } else { d = abs(dot(q, e) - 0.03) - 0.018; s = 1.37333 + along; d = max(d, -along - 0.3); }
        return float3(d, i * 2.0 * half1 + (x < 0.0 ? -s : s), r - 1.0);
    }
    float map(float3 p) const {
        float lv = floor(p.y / 11.0 + 0.5), y = p.y - 11.0 * lv; float3 w = web(float2(p.z + 4.0 * lv, y));
        float d = max(w.x, abs(p.x) - 4.0), roll = max(w.z, abs(p.x) - 4.5); roll = min(roll, max(w.z + 0.72, abs(p.x) - 6.2)); d = min(d, roll);
        float zz = p.z + 4.0 * lv - 3.0 * floor((p.z + 4.0 * lv) / 3.0 + 0.5);
        float fr = hzBox(float3(abs(p.x) - 5.7, abs(y) - 2.4, 0.0), float3(0.35, 0.55, 1e3), 0.05); fr = min(fr, hzBox(float3(abs(p.x) - 5.7, y, p.z - 12.0 * floor(p.z / 12.0 + 0.5)), float3(0.38, 5.5, 0.55), 0.05));
        return min(d, min(fr, 5.6 - abs(y) + 1.8));
    }
};
fragment float4 fs_press(VOut in [[stage_in]], constant U& u [[buffer(0)]]) {
    float2 uv = centred(in.uv, u.res);
    PressScene s; s.speed = 4.02097;                                                                // half a roller pitch of paper per beat
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(-3.4, 5.0, -5.0 + 0.5 * b); ta = float3(0.6, 1.2, 3.6 + 0.5 * b); }
    else if (cut < 1.5) { ro = float3(3.0 - 0.1 * b, 4.6, 3.0); ta = float3(-1.6 - 0.1 * b, 1.9, 6.4); }
    else if (cut < 2.5) { ro = float3(-17.0, 4.5, -6.0 + 0.4 * b); ta = float3(0.0, 0.6, 7.0 + 0.4 * b); }
    else { ro = float3(2.2, 6.4, -1.5 + 0.4 * b); ta = float3(-0.4, 2.2, 5.0 + 0.4 * b); }
    ro += float3(4.0 * u.mouse.x, 3.0 * u.mouse.y, 0.0);
    float3 rd = camRay(uv, ro, ta, cut > 2.5 ? 0.15 : 0.0, 1.15), l = normalize(float3(-0.58, 0.72, -0.38)), back = float3(0.075, 0.073, 0.068) * (1.0 + 0.8 * max(rd.y, 0.0)), col = back;
    float t = hzMarch(s, ro, rd, 0.05, 80.0, 84, 0.92);
    if (t > 0.0) {
        float3 x = ro + rd * t, n = hzNormal(s, x, 0.006); float lv = floor(x.y / 11.0 + 0.5); float3 w = s.web(float2(x.z + 4.0 * lv, x.y - 11.0 * lv));
        bool paper = w.x < 0.012 + 0.0006 * t && abs(x.x) < 4.01; float sh = hzShadow(s, x + n * 0.04, l, 0.08, 7.0, 14, 14.0), ao = hzOcc(s, x, n, 0.4); float3 base;
        if (paper) {
            float v = w.y - s.speed * 2.0 * u.beat + 40.0 * lv, pg = floor(v / 8.04194), y = v - 8.04194 * pg, k = hash11(pg * 0.37 + lv); float2 g = float2(x.x + 4.0, y);           // one page to each roller pitch
            base = PAPER * 0.92; float ink = 0.0, fade = smoothstep(36.0, 12.0, t);
            if (y < 2.1) { float2 c = float2((g.x - 0.35) * 5.8, (1.0 - (y - 0.25) / 1.5) * 7.6); float at = floor(c.x / 6.0); if (at >= 0.0 && at < 7.0) ink = glyphBit(uint(PR_TEXT[int(gmod(at + pg * 7.0, 64.0))]), float2(c.x - 6.0 * at, c.y)); base = mix(base, k > 0.66 ? RED : INK, ink); }
            else if (y < 5.4 && g.x > 0.4 && g.x < 4.6) { float2 c = float2(g.x - 2.5, y - 3.8); float2 dt = rot2(0.6) * c * 7.0; float tone = k < 0.33 ? smoothstep(1.35, 1.25, length(c - float2(0.3, 0.1))) * 0.9 + 0.12 : k < 0.66 ? 0.15 + 0.8 * step(c.y * 1.4, 0.7 * sin(c.x * 2.2) - 0.1) : 0.5 + 0.5 * sin(length(c) * 7.0); base = mix(base, INK, step(length(fract(dt) - 0.5), 0.70 * sqrt(tone)) * mix(tone, 1.0, fade)); }
            else { float col1 = floor(g.x / 2.0), cx = g.x - 2.0 * col1, ln = floor(y / 0.19); float2 c = float2((cx - 0.12) * 34.0, (1.0 - fract(y / 0.19)) * 10.0 - 1.0); float at = floor(c.x / 6.0); if (cx > 0.12 && cx < 1.85 && at < 10.0 && y < 9.5 && hash21(float2(ln, col1)) < 0.93) ink = mix(0.34, glyphBit(uint(PR_TEXT[int(gmod(at + 10.0 * ln + 17.0 * col1 + pg * 5.0, 64.0))]), float2(c.x - 6.0 * at, c.y)), smoothstep(22.0, 8.0, t)); base = mix(base, INK, ink * 0.92); }
            col = clLit(base, n, l, sh, ao, 1.0) + base * 0.16 * max(-dot(n, l), 0.0);
        } else { bool roll = w.z < 0.03 && abs(x.x) < 6.25 && abs(x.x) < 4.55; base = roll ? float3(0.20, 0.195, 0.182) : INK * 2.8; float a = atan2(x.z, x.y); col = clLit(base, n, l, sh, ao, 1.0) + float3(0.20) * pow(max(dot(n, normalize(l - rd)), 0.0), 40.0) * sh; }
        col = mix(back, col, exp(-pow(t * 0.024, 2.0)));
    }
    return epOut(col);
}

// 94. UMBRELLAS - rain, and everyone under black. They open in a wave from the first beat; one of them is red.
struct RainScene {
    float beat;
    float open(float2 id) const { float r = length(id) * 0.42, k = beat < 32.0 ? smoothstep(0.0, 1.6, beat - r) : beat < 48.0 ? 1.0 : 1.0 - smoothstep(0.0, 1.6, beat - 48.0 - r) + smoothstep(0.0, 1.6, beat - 56.0 - r); return clamp(k, 0.0, 1.0); }
    float map(float3 p) const {
        float2 g = p.xz + float2(0.0, 0.0), id = floor(g / 2.05 + 0.5), q = g - id * 2.05; float h = hash21(id + 0.3), k = open(id), top = 2.45 + 0.38 * h + 0.03 * sin(beat * PI + 9.0 * h); q -= 0.16 * float2(sin(h * 40.0), cos(h * 40.0));
        float r = length(q), a = atan2(q.y, q.x) + h * 6.0, sc = abs(sin(a * 4.0)), R = mix(0.16, 1.0, k) * (0.955 + 0.045 * (1.0 - sc)), y = p.y - top;
        float dome = mix(-1.05 * r * 4.5, -0.46 * r * r - 0.05 * (1.0 - sc) * r, k), d = max(abs(y - dome) * mix(0.25, 0.72, k) - 0.014, (r - R) * 0.9);
        d = min(d, max(r - 0.022, abs(y + 0.62) - 0.78)); d = min(d, clMan(float3(q.x + 0.12, p.y, q.y), 1.62));
        float edge = 1.025 - max(abs(g.x - id.x * 2.05), abs(g.y - id.y * 2.05)) + 0.10;
        return min(p.y, p.y > 3.0 ? p.y - 2.9 : min(d, max(edge, 0.10)));
    }
};
fragment float4 fs_umbrellas(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    RainScene s; s.beat = u.beat;
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(0.0, 17.0, -9.0 + 0.2 * b); ta = float3(0.0, 0.0, 1.5 + 0.2 * b); }
    else if (cut < 1.5) { ro = float3(-9.0 + 0.25 * b, 5.6, -12.0); ta = float3(0.0, 1.8, 2.0); }
    else if (cut < 2.5) { ro = float3(1.0, 0.95, -5.0 + 0.10 * b); ta = float3(0.2, 2.1, 4.0); }
    else { ro = float3(0.0, 9.0 + 1.2 * b, -0.6); ta = float3(0.0, 0.0, 0.0); }
    ro += float3(4.0 * u.mouse.x, 3.0 * max(u.mouse.y, -0.1), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, 1.25), l = normalize(float3(-0.48, 0.80, 0.36)), back = float3(0.34, 0.331, 0.308), col = back;
    float t0 = rd.y < 0.0 ? max((3.0 - ro.y) / rd.y, 0.05) : 0.05, tf = rd.y < 0.0 ? -ro.y / rd.y : 1e4, t = ro.y > 3.0 && rd.y >= 0.0 ? -1.0 : hzMarch(s, ro, rd, t0, min(tf, 70.0), 76, 0.95); bool fl = t < 0.0 && tf < 200.0; if (fl) t = tf;
    if (t > 0.0) {
        float3 x = ro + rd * t; fl = fl || x.y < 0.01 + 0.001 * t; float3 n = fl ? float3(0.0, 1.0, 0.0) : hzNormal(s, x, 0.006); float2 id = floor(x.xz / 2.05 + 0.5); bool canopy = x.y > 1.72;
        float ao = hzOcc(s, x, n, 0.3), sh = hzShadow(s, x + n * 0.03, l, 0.06, 4.0, 12, 12.0); bool red = abs(id.x - 0.0) < 0.5 && abs(id.y - 0.0) < 0.5;
        float3 base = fl ? float3(0.13, 0.1265, 0.118) : canopy ? (red ? RED * 1.15 : INK * 2.7) : INK;
        col = clLit(base, n, l, sh, ao, 1.0);
        if (canopy) { if (dot(n, rd) < 0.0 && n.y > 0.0) col += float3(0.22) * pow(max(dot(n, normalize(l - rd)), 0.0), 36.0); if (n.y < 0.0) col += (red ? RED : float3(0.02)) * 0.45; }
        if (fl) {                                                                                      // wet stone, and rings where the drops land
            float2 c = floor(x.xz * 3.0), f = fract(x.xz * 3.0) - 0.5; float h = hash21(c), a = fract(u.beat + h * 7.0), w = length(f - 0.3 * (float2(h, fract(h * 9.0)) - 0.5)) - 0.36 * a;
            col += float3(0.20) * smoothstep(0.035, 0.0, abs(w)) * (1.0 - a) * smoothstep(22.0, 6.0, t); col += back * 0.45 * pow(1.0 - max(-rd.y, 0.0), 4.0);
        }
        col = mix(back, col, exp(-pow(t * 0.026, 2.0)));
    }
    for (int i = 0; i < 4; i++) {                                                                   // the rain, in four sheets
        float k = float(i), z = 1.6 + 2.6 * k; float2 q = float2(uv.x * z * 3.4 + 5.0 * k + 0.25 * uv.y * z, uv.y * z * 0.42 + u.time * (3.4 - 0.25 * k) + 9.0 * k), c = floor(q); float h = hash21(c), x = fract(q.x) - 0.2 - 0.6 * h, y = fract(q.y + 0.7 * h);
        col += float3(0.16, 0.156, 0.145) * smoothstep(0.045, 0.0, abs(x)) * smoothstep(0.0, 0.35, y) * smoothstep(0.62, 0.35, y) * step(0.35, h) * (0.55 - 0.10 * k) * (0.7 + 0.6 * u.hat) * (1.0 - 0.75 * max(-rd.y, 0.0));
    }
    return epOut(col);
}

// 95. CARD STUNT - eighty thousand people, each with one card, black on one side and white on the other. Together they are
// a screen. The picture changes every eight beats, and it changes at the speed of a crowd.
static int cdPic(float2 p, float k, float beat) {                                              // p: angle in seat widths, row 0..63; returns 0 white, 1 black, 2 red
    float y = p.y - 32.0, x = p.x, m = gmod(k, 6.0);
    if (m < 0.5) { float r = length(float2(x, y)); return r < 23.0 ? 2 : abs(r - 29.0) < 1.6 ? 1 : 0; }
    if (m < 1.5) { float r = length(float2(x, y)); return fract(r / 13.0 - beat * 0.25) < 0.5 ? 1 : 0; }
    if (m < 2.5) { float e = 27.0 * max(1.0 - x * x / 3600.0, 0.0), r = length(float2(x - 14.0 * sin(beat * PI / 4.0), y)); if (abs(y) > e) return 1; return r < 8.0 ? 1 : r < 19.0 ? 2 : 0; }
    if (m < 3.5) { float a = x + y * 1.0 - beat * 8.0; return fract(a / 44.0) < 0.5 ? 1 : 0; }
    if (m < 4.5) { float w = 15.0 * sin(x * 0.045 + beat * PI / 4.0) + 7.0 * sin(x * 0.11 - beat * PI / 2.0); return y < w ? 1 : (length(float2(x - 40.0, y - 14.0)) < 11.0 ? 2 : 0); }
    float2 c = float2((x + 143.0) / 6.0, (64.0 - p.y - 11.0) / 6.0); float at = floor(c.x / 6.0); const uint W0 = 72u, W1 = 69u, W2 = 80u, W3 = 84u, W4 = 65u, W5 = 76u, W6 = 85u, W7 = 88u;
    if (at < 0.0 || at > 7.5) return 0; int i = int(at); uint ch = i == 0 ? W0 : i == 1 ? W1 : i == 2 ? W2 : i == 3 ? W3 : i == 4 ? W4 : i == 5 ? W5 : i == 6 ? W6 : W7; return glyphBit(ch, float2(c.x - 6.0 * at, c.y)) > 0.5 ? 1 : 0;
}
fragment float4 fs_cards(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = u.beat - 16.0 * floor(u.beat / 16.0);
    float3 ro, ta;
    if (cut < 0.5) { ro = float3(0.0, 6.0, -34.0 + 0.7 * b); ta = float3(0.0, 28.0, 90.0); }
    else if (cut < 1.5) { ro = float3(-24.0 + 0.6 * b, 1.4, 4.0); ta = float3(6.0, 27.0, 90.0); }
    else if (cut < 2.5) { ro = float3(0.0, 22.0, -18.0 - 0.5 * b); ta = float3(8.0 - 1.0 * b, 32.0, 95.0); }
    else { ro = float3(0.0, 58.0, -62.0 + 0.8 * b); ta = float3(0.0, 16.0, 50.0); }
    ro += float3(20.0 * u.mouse.x, 10.0 * max(u.mouse.y, -0.1), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, cut > 1.5 && cut < 2.5 ? 1.7 : 1.25), sky = float3(0.018, 0.018, 0.0185) + float3(0.05) * exp(-max(rd.y, 0.0) * 5.0), col = sky, l = normalize(float3(-0.40, 0.80, -0.45));
    // the bowl: a cone that starts at 78 and rises 0.62 for every step outwards
    float k = 1.5, r0 = 78.0, y0 = 3.0, c0 = r0 - y0 / k, A = dot(rd.xz, rd.xz) - rd.y * rd.y / (k * k), h = c0 + ro.y / k, B = dot(ro.xz, rd.xz) - h * rd.y / k, C = dot(ro.xz, ro.xz) - h * h, D = B * B - A * C, t = 1e5;
    if (D > 0.0) { float s = sqrt(D), a = (-B - s) / A, e = (-B + s) / A; for (int i = 0; i < 2; i++) { float q = i == 0 ? min(a, e) : max(a, e), y = ro.y + rd.y * q; if (q > 0.0 && q < t && y > y0 && y < y0 + 60.0 && h + rd.y * q / k > 0.0) t = q; } }
    float tw = 1e5; { float a = dot(rd.xz, rd.xz), bb = dot(ro.xz, rd.xz), cc = dot(ro.xz, ro.xz) - r0 * r0, dd = bb * bb - a * cc; if (dd > 0.0) { float q = (-bb + sqrt(dd)) / a, y = ro.y + rd.y * q; if (q > 0.0 && y >= 0.0 && y <= y0) tw = q; } }
    float tf = rd.y < 0.0 ? -ro.y / rd.y : 1e5; if (tf < 1e4 && length((ro + rd * tf).xz) > r0) tf = 1e5;
    if (t < 1e4 && t < tw && t < tf) {
        float3 x = ro + rd * t; float r = length(x.xz), an = atan2(x.x, x.z), row = (x.y - y0) / 60.0 * 64.0, px = 1.9 * t / u.res.y; float2 cell = float2(1.10, 1.12), q = float2(an * 95.0 / 1.10, row), id = floor(q), f = fract(q) - 0.5;
        float beat = u.beat, n = floor(beat / 8.0), since = beat - 8.0 * n, late = 0.018 * length(float2(id.x, id.y - 32.0)) + 0.5 * hash21(id), turn = clamp((since - late) * 1.6, 0.0, 1.0); int was = cdPic(id + 0.5, n - 1.0, 8.0 * n), is = cdPic(id + 0.5, n, beat), c = turn < 0.5 ? was : is;
        if (n < 0.5) was = 1; float flip = was == is ? 1.0 : abs(cos(turn * PI)), jump = 0.10 * ago(hist, 0.004 * abs(id.x)).x * step(0.5, hash21(id + 3.0));
        float3 card = c == 2 ? RED * 1.15 : c == 1 ? INK * 1.8 : PAPER * 1.05; float vis = smoothstep(0.55, 0.20, px / cell.y);
        float w = smoothstep(0.03, -0.03, abs(f.x) - 0.43) * smoothstep(0.03, -0.03, abs(f.y - 0.06 - jump) - 0.36 * max(flip, 0.05)), head = smoothstep(0.03, -0.03, length((f - float2(0.0, -0.40)) * float2(1.0, 0.9)) - 0.15);
        float3 seat = float3(0.030), one = mix(mix(seat, float3(0.10, 0.097, 0.09), head), card * (0.75 + 0.35 * flip) * (0.92 + 0.12 * hash21(id + 8.0)), w), mean = mix(seat, card, 0.66 * max(flip, 0.1));
        col = mix(mean, one, vis); float aisle = abs(fract(an * 95.0 / 1.10 / 40.0 + 0.5) - 0.5); if (aisle > 0.482) col = float3(0.16, 0.155, 0.145); if (abs(row - 0.4) < 0.45 || row > 63.2) col = float3(0.22, 0.213, 0.198);
        col *= 1.18 * (0.70 + 0.30 * smoothstep(0.0, 40.0, row)); col = mix(sky, col, exp(-t * 0.0022));
    } else if (tw < tf && tw < 1e4) col = float3(0.075, 0.073, 0.068);
    else if (tf < 1e4) {
        float3 x = ro + rd * tf; float r = length(x.xz); col = float3(0.17, 0.165, 0.153) * (0.92 + 0.12 * vnoise2(x.xz * 0.5)); if (abs(r - 9.15) < 0.10 || (abs(x.z) < 0.10 && r < 60.0) || abs(max(abs(x.x) / 1.5, abs(x.z)) - 34.0) < 0.10) col = PAPER * 0.6;
        float2 q = x.xz - float2(0.0, 0.0); float2 ld = normalize(-l.xz); float al = dot(q, ld), ac = abs(dot(q, float2(-ld.y, ld.x))); if (al > 0.0 && al < 9.0 && ac < 0.38) col *= 0.35;                                                              // the one who gives the sign
        col *= 0.55 + 0.75 * exp(-r * r * 0.0012); col = mix(sky, col, exp(-tf * 0.0022));
    }
    float2 tc = -ro.xz; float dl = length(tc), tm = dl / max(dot(rd.xz, tc / dl), 1e-3); float3 m = ro + rd * tm; float lx = dot(m.xz, float2(-tc.y, tc.x) / dl), py = 0.0015 * tm, arm = 0.9 * max(u.kick, u.snare);
    if (tm > 0.0 && tm < min(t, min(tw, tf)) + 0.6) { float d = min(length(float2(lx, m.y - 1.68)) - 0.15, max(abs(lx) - 0.22 - 0.05 * (1.4 - m.y), abs(m.y - 0.75) - 0.75)); d = min(d, hzSeg(float2(abs(lx), m.y), float2(0.2, 1.38), float2(0.75, 1.1 + arm)) - 0.065); col = mix(col, RED * 1.3, smoothstep(py, -py, d)); }
    return epOut(col);
}

// 96. THUNDER - a line of poles across an empty plain, and the weather it runs under. Every snare is a stroke; what you see
// of the land you see by it.
static float tdBolt(float2 p, float k, float len) {                                            // distance to a stroke that starts at (0, 1) and falls to y = 0
    float y = clamp(p.y, 1.0 - len, 1.0), w = 0.30 * (vnoise2(float2(y * 3.0, k)) - 0.5) + 0.12 * (vnoise2(float2(y * 9.0, k + 5.0)) - 0.5) + 0.045 * (vnoise2(float2(y * 31.0, k + 9.0)) - 0.5) + 0.016 * (vnoise2(float2(y * 90.0, k + 2.0)) - 0.5);
    float w0 = 0.30 * (vnoise2(float2(3.0, k)) - 0.5) + 0.12 * (vnoise2(float2(9.0, k + 5.0)) - 0.5); return length(float2(p.x - w + w0, max(abs(p.y - y), 0.0)));
}
fragment float4 fs_thunder(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float cut = gmod(floor(u.beat / 16.0), 2.0), n = floor((u.beat - 2.0) / 4.0), age = max(u.beat - 2.0 - 4.0 * n, 0.0), sec = age * 60.0 / u.bpm; if (u.beat < 2.0) { n = -1.0; sec = 9.0; }
    float fl = exp(-sec * 5.5) + 0.75 * exp(-abs(sec - 0.16) * 26.0) + 0.45 * exp(-abs(sec - 0.31) * 30.0), h = hash11(n * 1.37 + 0.2), bx = (h - 0.5) * 2.1;       // three strokes, as they come
    float3 ro = float3(0.0, 1.9, 1.6 * u.beat), rd = camRay(uv - float2(0.0, cut < 0.5 ? 0.0 : 0.0), ro, ro + float3(0.12 * sin(u.beat * TAU / 64.0) + u.mouse.x, cut < 0.5 ? 0.34 : 0.15 + 0.5 * u.mouse.y, 1.0), 0.0, 1.15);
    float hz = max(rd.y, 0.0), th = 1.0 / (0.10 + hz); float2 cp = rd.xz * th * 1.25 + float2(0.03, 0.10) * u.beat; float q = epFbm(cp * 0.75), c = epFbm(cp * 1.5 + 2.2 * q), bel = smoothstep(0.25, 0.80, c);
    float az = rd.x / max(rd.z, 0.05), gl = exp(-(az - bx) * (az - bx) * 1.8) * exp(-abs(hz - 0.42) * 2.6);
    float3 dark = mix(float3(0.060, 0.0585, 0.055), float3(0.010, 0.0101, 0.0103), smoothstep(0.0, 0.40, hz)), col = dark * (0.45 + 1.1 * bel) + float3(0.92, 0.905, 0.86) * fl * (0.10 + 0.95 * gl) * (0.18 + 0.95 * bel * bel);
    float rain = smoothstep(0.40, 0.75, vnoise2(float2(az * 5.0 + 0.10 * u.beat, 3.0))) * exp(-hz * 7.0); col = mix(col, col * 0.35 + float3(0.09) * fl, rain * 0.75);                                  // shafts of rain on the horizon
    float base = 0.60, y = hz / base; float px = 1.7 / u.res.y;
    if (rd.y > 0.0 && rd.z > 0.0 && n >= 0.0) {
        float2 p = float2((az - bx) / 1.1, y); float d = tdBolt(p, n * 7.3, 1.0), w = 0.0022 + px * 0.6, s = w / max(d, w * 0.5); float li = s * s * 1.4 + 0.015 / (0.05 + d) * 0.25;
        for (int i = 0; i < 4; i++) { float k = float(i), at = 0.88 - 0.19 * k - 0.1 * hash11(n + k), side = hash11(n * 3.0 + k) < 0.5 ? -1.0 : 1.0, sl = (0.35 + 0.5 * hash11(n * 5.0 + k)) * side; float bw = 0.30 * (vnoise2(float2(at * 3.0, n * 7.3)) - 0.5) + 0.12 * (vnoise2(float2(at * 9.0, n * 7.3 + 5.0)) - 0.5) + 0.045 * (vnoise2(float2(at * 31.0, n * 7.3 + 9.0)) - 0.5), b0 = 0.30 * (vnoise2(float2(3.0, n * 7.3)) - 0.5) + 0.12 * (vnoise2(float2(9.0, n * 7.3 + 5.0)) - 0.5); float2 r = p - float2(bw - b0, at); r.x -= -r.y * sl; float e = tdBolt(float2(r.x, r.y / 0.42 + 1.0), n * 3.1 + k * 11.0, 1.0); float s2 = w * 0.6 / max(e, w * 0.4); li += (s2 * s2 * 0.45) * step(r.y, 0.0) * smoothstep(-0.44, -0.10, r.y); }
        col += float3(1.0, 0.985, 0.94) * min(li, 6.0) * fl * smoothstep(1.35, 0.8, y);
    }
    if (rd.y < 0.0) {
        float t = -ro.y / rd.y; float3 x = ro + rd * t; float f = vnoise2(x.xz * float2(3.5, 1.2)), g = sin(x.x * 4.2 + 0.8 * vnoise2(x.xz * 0.2)); float2 lp = float2(bx * 90.0, ro.z + 90.0), L = lp - x.xz; float dl = length(L);
        float3 land = float3(0.060, 0.058, 0.054) * (0.45 + 0.35 * f + 0.30 * g * exp(-t * 0.07)); bool road = abs(x.x - 3.4) < 1.7; if (road) land = float3(0.085, 0.083, 0.077) * (abs(x.x - 3.4) < 0.06 && fract(x.z * 0.16) < 0.55 ? 5.0 : 1.0);
        col = land * (0.32 + 13.0 * fl * (0.35 + 0.65 * exp(-dl * 0.012))); if (road) col += float3(0.5) * fl * pow(1.0 - max(-rd.y, 0.0), 10.0) * 0.6; col = mix(dark * (0.6) + float3(0.30) * fl, col, exp(-t * 0.010));
    }
    for (int i = 0; i < 12; i++) {                                                                  // the poles and their two wires
        float z = (floor(ro.z / 9.0) + 1.0 + float(i)) * 9.0 - ro.z; float3 x = ro + rd * (z / max(rd.z, 0.01)); if (rd.z < 0.02) break; float w = px * z * 0.7, d = max(abs(x.x + 2.4) - 0.085, x.y - 6.2); d = min(d, max(abs(x.x + 2.4) - 0.95, abs(x.y - 5.75) - 0.065)); d = min(d, max(abs(abs(x.x + 2.4) - 0.8) - 0.05, abs(x.y - 5.92) - 0.13)); d = max(d, -x.y);
        col = mix(col, INK * (0.7 + 3.0 * fl), smoothstep(w, -w, d) * exp(-z * 0.006));
    }
    for (int i = 0; i < 2; i++) {
        float X = i == 0 ? -3.2 : -1.6, t = (X - ro.x) / (abs(rd.x) < 1e-4 ? 1e-4 : rd.x); if (t < 0.0 || t > 110.0) continue; float3 x = ro + rd * t; float f = fract((x.z) / 9.0), sag = 6.02 - 0.75 * 4.0 * f * (1.0 - f), w = px * t * 0.8; if (rd.z * t > 0.5) col = mix(col, INK * (0.8 + 3.0 * fl), smoothstep(w + 0.018, 0.012, abs(x.y - sag)) * exp(-t * 0.02) * min(1.0, 0.03 / w));
    }
    float2 rq = float2(uv.x * 26.0 + uv.y * 3.0, uv.y * 1.5 + u.time * 5.0); float rh = hash21(floor(rq)); col += float3(0.5) * (0.03 + fl) * 0.16 * smoothstep(0.08, 0.0, abs(fract(rq.x) - 0.5)) * step(0.55, rh) * smoothstep(0.0, 0.3, fract(rq.y + rh)) * smoothstep(0.7, 0.4, fract(rq.y + rh));
    return epOut(col);
}

// 97. SENTENCE - a city whose streets are the gaps between letters. From below it is only walls; the camera climbs for as
// long as the tune lasts, and from high enough it can be read.
constant uchar ST_TEXT[128] = { 'Y','O','U',' ','H','A','V','E',' ','B','E','E','N',' ',' ',' ', 'W','A','L','K','I','N','G',' ','A','L','L',' ',' ',' ',' ',' ', 'N','I','G','H','T',' ','I','N','S','I','D','E',' ',' ',' ',' ', 'O','N','E',' ','L','O','N','G',' ',' ',' ',' ',' ',' ',' ',' ',
                                'S','E','N','T','E','N','C','E',' ','A','N','D',' ',' ',' ',' ', 'O','N','L','Y',' ','F','R','O','M',' ',' ',' ',' ',' ',' ',' ', 'U','P',' ','H','E','R','E',' ','C','A','N',' ',' ',' ',' ',' ', 'I','T',' ','B','E',' ','R','E','A','D',' ',' ',' ',' ',' ',' ' };
struct TextCity {
    float rise, rest;
    float3 at(float2 c) const {                                                              // a cell: height, letter hash, is it the first word
        float col = floor(c.x / 6.0), row = floor(-c.y / 9.0); if (col < 0.0 || col > 15.0 || row < 0.0 || row > 7.0) { float2 b = floor(c / 5.0); float2 f = c - 5.0 * b; return float3(f.x < 0.5 || f.y < 0.5 ? 0.0 : (0.6 + 1.8 * hash21(b + 0.5)) * rest, hash21(b), 0.0); }
        uint ch = uint(ST_TEXT[int(row) * 16 + int(col)]); float on = glyphBit(ch, float2(c.x - 6.0 * col + 0.5, -c.y - 9.0 * row - 0.5)), h = hash21(float2(col, row) + 2.0);
        return float3(on * (5.0 + 5.5 * h) * rise, h, row < 0.5 && col < 2.5 ? 1.0 : 0.0);
    }
};
fragment float4 fs_sentence(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    TextCity s; float p01 = clamp((u.beat - 8.0) / 40.0, 0.0, 1.0), e = p01 * p01 * p01 * (p01 * (p01 * 6.0 - 15.0) + 10.0), H = 1.6 + 45.0 * e; s.rise = mix(1.0, 0.07, smoothstep(0.72, 1.0, p01)); s.rest = 1.0 - smoothstep(0.55, 0.85, p01);
    float2 street = float2(24.6 + 0.55 * u.beat * (1.0 - e), -8.3), mid = float2(40.0, -36.0), pos = mix(street, mid + float2(0.0, -6.0 * (1.0 - e)), smoothstep(0.05, 0.75, p01));
    float3 ro = float3(pos.x, H, pos.y), f0 = normalize(float3(1.0, 0.16, -0.05)), f1 = normalize(float3(0.0, -1.0, 0.0001)), fw = normalize(mix(f0, f1, smoothstep(0.0, 0.70, p01)) + float3(u.mouse.x, 0.0, u.mouse.y) * 0.5), rt = normalize(mix(normalize(cross(float3(0.0, 1.0, 0.0), f0)), float3(1.0, 0.0, 0.0), smoothstep(0.0, 0.75, p01)));
    rt = normalize(rt - fw * dot(rt, fw)); float3 up = cross(fw, rt), rd = normalize(uv.x * rt + uv.y * up + 1.12 * fw), sky = clSky(rd.y, 1.0), col = sky, l = normalize(float3(-0.55, 0.62, 0.42));
    float2 c = floor(ro.xz), sg = sign(rd.xz), inv = 1.0 / max(abs(rd.xz), float2(1e-5)), sd = ((c - ro.xz) * sg + 0.5 + 0.5 * sg) * inv; float t = 0.0, hit = -1.0; float3 n = float3(0.0, 1.0, 0.0), g = float3(0.0); int face = 0;
    float t0 = rd.y < 0.0 && ro.y > 11.0 ? (11.0 - ro.y) / rd.y : 0.0; if (t0 > 0.0) { float2 q = ro.xz + rd.xz * t0; c = floor(q); sd = ((c - ro.xz) * sg + 0.5 + 0.5 * sg) * inv; t = t0; }
    for (int i = 0; i < 80; i++) {
        float tn = min(sd.x, sd.y), y0 = ro.y + rd.y * t, y1 = ro.y + rd.y * tn; g = s.at(c);
        if (g.x > 0.02) { if (y0 < g.x && t > 0.0) { hit = t; n = t == t0 && t0 > 0.0 ? float3(0.0, 1.0, 0.0) : face == 0 ? float3(-sg.x, 0.0, 0.0) : float3(0.0, 0.0, -sg.y); break; } if (y1 < g.x) { hit = (g.x - ro.y) / rd.y; n = float3(0.0, 1.0, 0.0); break; } }
        if (y1 < 0.0) { hit = -ro.y / rd.y; g = float3(0.0, 0.0, -1.0); n = float3(0.0, 1.0, 0.0); break; }
        if ((rd.y > 0.0 && y0 > 11.0) || tn > 160.0) break; t = tn; if (sd.x < sd.y) { c.x += sg.x; sd.x += inv.x; face = 0; } else { c.y += sg.y; sd.y += inv.y; face = 1; }
    }
    if (hit > 0.0) {
        float3 x = ro + rd * hit; float2 p = x.xz + n.xz * 0.02, cc = floor(p), sg2 = sign(l.xz), i2 = 1.0 / abs(l.xz), s2 = ((cc - p) * sg2 + 0.5 + 0.5 * sg2) * i2; float sh = 1.0;
        for (int i = 0; i < 15; i++) { float st = min(s2.x, s2.y); if (s2.x < s2.y) { cc.x += sg2.x; s2.x += i2.x; } else { cc.y += sg2.y; s2.y += i2.y; } float y = x.y + l.y * st; if (y > 11.0) break; if (y < s.at(cc).x) { sh = 0.0; break; } }
        float ao = g.z < -0.5 ? 0.55 : n.y > 0.5 ? 1.0 : 0.40 + 0.60 * clamp(x.y / 7.0, 0.0, 1.0), roof = mix(1.0, 0.08, smoothstep(0.45, 0.85, p01)); float3 base = g.z < -0.5 ? float3(0.46, 0.447, 0.415) * mix(0.42, 1.0, smoothstep(0.4, 0.85, p01)) : float3(0.36, 0.35, 0.325) * (n.y > 0.5 ? roof : 1.0);
        if (g.z > 0.5) base = RED * (n.y > 0.5 ? 1.2 : 0.9);
        if (n.y < 0.5 && s.rise > 0.3) { float2 w = float2(abs(n.x) > 0.5 ? x.z : x.x, x.y) * float2(3.0, 1.9), q = abs(fract(w) - 0.5), id = floor(w); if (q.x < 0.27 && q.y < 0.30) { base *= 0.25; float on = step(0.72, hash21(id + c)) * (1.0 - smoothstep(0.2, 0.6, p01)); col = float3(0.0); base = mix(base, float3(1.0, 0.90, 0.68) * (0.35 + 1.3 * ago(hist, 0.1 * hash21(id)).w), on); if (on > 0.5) { ao = 1.0; } } }
        else if (n.y > 0.5 && g.z < -0.5) { float2 q = abs(fract(x.xz) - 0.5); base *= 1.0 - 0.10 * smoothstep(0.46, 0.49, max(q.x, q.y)) * smoothstep(60.0, 10.0, hit); }
        col = clLit(base, n, l, sh, ao, 1.0); col = mix(sky, col, exp(-pow(hit * mix(0.022, 0.0035, e), 2.0)));
    }
    return epOut(col);
}
