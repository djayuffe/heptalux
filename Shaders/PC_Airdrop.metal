// 132. AIRDROP - a man steps out for every note. Transports cross the sky in three lanes; the one nearest his mark drops him
// from its door, he falls, the canopy streams out and fills on his note, he swings, comes down, lands, and the silk folds
// over beside him. High notes open high. Everything here is a mesh with a depth buffer: canopies with sixteen gores and
// lines, men with limbs and packs, aeroplanes, hedgerow trees and farms. The shadows are those same meshes laid on the
// ground along the light.
constant float3 AD_L = float3(-0.55, 0.66, -0.42);
constant float AD_FALL = 1.4, AD_SINK = 5.5, AD_PLANE_Y = 46.0;
constant int AD_BACK = 230, AD_AHEAD = 44;

struct AdV { float4 pos [[position]]; float3 w; float3 n; float3 col; float2 q; float kind; };
struct AdCam { float3 ro, r, up, f; float zoom; };
struct AdJ { float3 man; float a, hs, sc, open, down, gone, tilt, yaw; bool on, red; };

static bool adJumps(float4 n) { int r = tkRole(n); return n.x > -9.0 && r != 1 && r != 3 && r != 4; }
static float adPlaneX(int p, float t) { return gmod(15.0 * t + 30.0 * float(p), 150.0) - 75.0; }
static float adPlaneZ(int p) { return 16.0 + 18.0 * float(p % 3); }

// Where the man of note i is at time now.
static AdJ adJumper(thread const Trk& k, int i, float now) {
    AdJ j; j.on = false; j.man = float3(0.0); j.open = j.down = j.gone = j.tilt = j.yaw = j.a = j.hs = 0.0; j.sc = 1.0; j.red = false;
    float4 n = k.note(i); if (!adJumps(n)) return j;
    float a = now - n.x; if (a < -AD_FALL || a > 9.0) return j;
    float hs = hash11(float(i) * 1.61 + 0.7), h2 = hash11(hs * 91.0 + 0.3); int r = tkRole(n);
    float y0 = clamp(14.0 + 0.55 * (n.z - 45.0), 9.0, 34.0), te = n.x - AD_FALL, mark = (hs - 0.5) * 46.0; int p = 0; float best = 1e9;
    for (int q = 0; q < 5; q++) { float d = abs(adPlaneX(q, te) - mark); if (d < best) { best = d; p = q; } }
    float side = hash11(h2 * 37.0) < 0.5 ? -1.0 : 1.0; float3 door = float3(adPlaneX(p, te) - 2.4, AD_PLANE_Y - 0.9, adPlaneZ(p) + 1.9 * side), spot = float3(door.x + 3.0 + 9.0 * hash11(hs * 53.0), y0, adPlaneZ(p) + side * (1.5 + 12.0 * h2));
    float s = clamp((a + AD_FALL) / AD_FALL, 0.0, 1.0), out1 = 1.0 - (1.0 - s) * (1.0 - s);
    j.on = true; j.a = a; j.hs = hs; j.red = r > 6 && h2 < 0.45; j.sc = r == 2 ? 0.80 : r == 5 ? 1.30 : 1.0; j.yaw = hs * TAU + 0.25 * sin(a * 0.8 + hs * 20.0);
    j.man = float3(mix(door.x, spot.x, out1), mix(door.y, spot.y, s * s), mix(door.z, spot.z, out1));
    if (a > 0.0) {
        float fall = AD_SINK * a + 2.4 * (1.0 - exp(-a * 5.0)), y = y0 - fall, tl = max((y0 - 2.4) / AD_SINK, 0.0), b = min(a, tl);
        j.down = max(a - tl, 0.0); j.man = float3(spot.x + 0.8 * b + 0.7 * sin(b * 0.9 + hs * 9.0) * min(b, 1.0), max(y, 0.0), spot.z);
        j.open = clamp(a / 0.22, 0.0, 1.0); j.open += 0.20 * exp(-a * 4.0) * sin(a * 14.0) * step(0.12, a);
        j.tilt = (0.13 * sin(a * 1.9 + hs * 9.0) + 0.38 * exp(-a * 1.4) * sin(a * 4.6)) * (1.0 - clamp(j.down * 4.0, 0.0, 1.0));
        j.gone = clamp((j.down - 1.3) / 0.5, 0.0, 1.0); if (j.gone >= 1.0) j.on = false;
    }
    return j;
}

// Four cuts of eight beats: wide, from above, from the grass, and close beside one man from the moment his canopy fills.
static AdCam adCam(constant U& u, thread const Trk& k) {
    float cut = gmod(floor(u.beat / 8.0), 4.0), b = gmod(u.beat, 8.0); float3 ro = float3(-13.0 + 1.6 * b, 24.0, -32.0), ta = float3(0.0, 24.0, 28.0); float zoom = 1.45, roll = 0.0;
    if (cut > 0.5) { ro = float3(24.0 - 2.0 * b, 74.0, -20.0); ta = float3(0.0, 8.0, 30.0); zoom = 1.55; roll = 0.05 * sin(u.beat * PI / 16.0); }
    if (cut > 1.5) { ro = float3(-9.0 + 1.2 * b, 5.5, -22.0); ta = float3(2.0, 22.0, 28.0); zoom = 1.25; roll = 0.0; }
    if (cut > 2.5) {
        float t0 = max(u.st - b * 60.0 / max(u.bpm, 30.0), 0.0); int h = int(k.head(t0).y); float3 m = float3(0.0); float front = 1e9;
        for (int i = h - 24; i < h + 6; i++) { float4 n = k.note(i); if (!adJumps(n) || n.x < t0 - 1.2) continue; AdJ j = adJumper(k, i, u.st); if (j.on && j.man.z < front) { front = j.man.z; m = j.man; } }
        if (front < 1e8) { ro = m + float3(5.0 - 0.6 * b, 1.6 + 0.15 * b, -12.0); ta = m + float3(0.0, 2.9, 0.0); zoom = 1.75; } else { ro = float3(10.0 - b, 30.0, -14.0); ta = float3(0.0, 22.0, 26.0); zoom = 1.6; }
    }
    ro += float3(10.0 * u.mouse.x, 8.0 * u.mouse.y, 0.0); ro.y = max(ro.y, 1.5);
    AdCam c; c.ro = ro; c.f = normalize(ta - ro); c.r = normalize(cross(float3(sin(roll), cos(roll), 0.0), c.f)); c.up = cross(c.f, c.r); c.zoom = zoom; return c;
}
constant int AD_NOTES = AD_BACK + AD_AHEAD;
static float4 adProject(thread const AdCam& c, float3 p, constant U& u) {
    float3 d = p - c.ro; float x = dot(d, c.r), y = dot(d, c.up), z = dot(d, c.f);
    return float4(x * c.zoom * u.res.y / u.res.x, y * c.zoom, (z - 0.5) * 2000.0 / 1999.5, z);
}
static float3 adSky(float3 rd, float beat) {
    float3 sky = mix(float3(0.42, 0.41, 0.385), float3(0.115, 0.113, 0.109), smoothstep(-0.02, 0.75, rd.y));
    float cl = epFbm(float2(rd.x * 2.4 - 0.012 * beat, rd.y * 7.0) + 4.0);
    return sky * (0.80 + 0.42 * cl) + float3(0.10, 0.097, 0.09) * smoothstep(0.55, 0.80, cl) * smoothstep(0.0, 0.25, rd.y);
}
static float3 adFog(float3 col, float3 p, float3 ro, float beat) {
    float3 d = p - ro; float t = length(d);
    return mix(adSky(normalize(float3(d.x, max(d.y, 0.0) * 0.2 + 0.01, d.z)), beat), col, exp(-pow(t * 0.0050, 1.7)));
}
static float2 adField(float2 p) { return float2(p.x / 46.0 + 0.15 * sin(p.y * 0.02), p.y / 33.0 + 0.2 * sin(p.x * 0.017)); }
static float adRiver(float x) { return 66.0 + 22.0 * sin(x * 0.021) + 7.0 * sin(x * 0.06); }

static float3 adGround(float2 p, float shade, float dist) {
    float2 g = adField(p), id = floor(g), f = fract(g); float hs = hash21(id * 1.7 + 3.0), near = exp(-dist * 0.010);
    float2 along = hs > 0.5 ? p : p.yx; float row = sin(along.x * 3.1 + 1.5 * vnoise2(p * 0.15)) * near;
    float3 base = mix(float3(0.055, 0.053, 0.048), float3(0.25, 0.242, 0.215), hs) * (0.90 + 0.13 * row);
    base *= 0.82 + 0.36 * epFbm(p * 0.11) - 0.10 * near * step(0.72, vnoise2(p * 2.3));
    if (hs > 0.80) base *= 1.0 + 0.55 * step(0.6, fract(along.y * 0.21)) * near;                      // mown strips
    float hedge = min(min(f.x, 1.0 - f.x) * 46.0, min(f.y, 1.0 - f.y) * 33.0); base = mix(base, INK * 3.4, smoothstep(1.5, 0.8, hedge + 0.9 * vnoise2(p * 0.7)));
    float road = abs(p.y - 24.0 - 9.0 * sin(p.x * 0.031)); base = mix(base, float3(0.34, 0.33, 0.30), smoothstep(1.3, 1.0, road)); base = mix(base, INK * 4.0, smoothstep(0.12, 0.06, abs(road - 1.3)) + step(road, 0.10) * step(0.5, fract(p.x * 0.3)) * near);
    float river = abs(p.y - adRiver(p.x)); if (river < 6.2) { base = mix(float3(0.10, 0.098, 0.092), float3(0.40, 0.39, 0.36), smoothstep(0.35, 0.75, vnoise2(float2(p.x * 0.10, p.y * 0.8)))); if (river > 4.9) base = INK * 3.5; }
    return clLit(base, float3(0.0, 1.0, 0.0), normalize(AD_L), shade, 0.55 + 0.45 * shade, 0.9);
}

fragment float4 fs_airdrop(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant AdCam* cam [[buffer(10)]]) {
    float2 uv = centred(in.uv, u.res); AdCam c = cam[0];
    float3 rd = normalize(uv.x * c.r + uv.y * c.up + c.zoom * c.f);
    if (rd.y < -0.001) { float t = -c.ro.y / rd.y; if (t < 900.0) { float3 X = c.ro + rd * t; return epOut(adFog(adGround(X.xz, 1.0, t), X, c.ro, u.beat)); } }
    return epOut(adSky(rd, u.beat));
}

// Once a frame: where every man is, and where the camera stands. The meshes only read.
kernel void ad_prepare(constant U& u [[buffer(0)]], TRACK_ARGS, device AdJ* js [[buffer(1)]], device AdCam* cam [[buffer(2)]], uint id [[thread_position_in_grid]]) {
    Trk k = trkOf(cw, ci, ce);
    if (int(id) == AD_NOTES) cam[0] = adCam(u, k);
    else js[id] = adJumper(k, int(k.head(u.st).y) - AD_BACK + int(id), u.st);
}

// ---------------------------------------------------------------- the meshes
// Corner of a grid of nu x nv quads for vertex number vid.
static float2 adGrid(uint vid, int nu, int nv) {
    int q = int(vid) / 6, c = int(vid) % 6; int iu = q % nu, iv = q / nu;
    int du = c == 1 || c == 4 || c == 5 ? 1 : 0, dv = c == 2 || c == 3 || c == 5 ? 1 : 0;
    return float2(float(iu + du) / float(nu), float(iv + dv) / float(nv));
}
static AdV adNone() { AdV o; o.pos = float4(3.0, 3.0, 3.0, 1.0); o.w = float3(0.0); o.n = float3(0.0, 1.0, 0.0); o.col = float3(0.0); o.q = float2(0.0); o.kind = 0.0; return o; }
static AdV adOut(thread const AdCam& c, constant U& u, float3 p, float3 n, float3 col, float2 q, float kind, float shadow) {
    AdV o; o.n = n; o.col = col; o.q = q; o.kind = kind;
    if (shadow > 0.5) { float3 l = normalize(AD_L); p -= l * (max(p.y, 0.0) / l.y); p.y = 0.03; o.kind = -1.0; }
    o.w = p; o.pos = adProject(c, p, u); return o;
}
// A tapered limb from a to b, rounded at both ends: u goes round, v goes along.
static float3 adLimb(float2 g, float3 a, float3 b, float ra, float rb, thread float3& n) {
    float3 d = b - a; float len = max(length(d), 1e-4); d /= len;
    float3 s = normalize(cross(d, abs(d.y) < 0.9 ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0))), t = cross(d, s); float an = g.x * TAU;
    float3 ring = s * cos(an) + t * sin(an); float v = g.y;
    float lat = v < 0.3 ? -(1.0 - v / 0.3) * 0.5 * PI : v > 0.7 ? (v - 0.7) / 0.3 * 0.5 * PI : 0.0, r = v < 0.3 ? ra : v > 0.7 ? rb : mix(ra, rb, (v - 0.3) / 0.4);
    float3 at = v < 0.3 ? a : v > 0.7 ? b : mix(a, b, (v - 0.3) / 0.4);
    n = ring * cos(lat) + d * sin(lat); return at + n * r;
}

// The silk. a goes round the sixteen gores, v from the vent to the hem.
static float3 adSilk(thread const AdJ& j, float a, float v, float now) {
    float S = 2.3 * j.sc, o = clamp(j.open, 0.0, 1.25), an = a * TAU, gore = abs(sin(a * 16.0 * PI));
    float phi = 0.13 + v * 1.42, bulge = 1.0 + 0.085 * gore * sin(phi) + 0.018 * sin(now * 9.0 + an * 3.0 + j.hs * 30.0) * v;
    float r = S * sin(phi) * bulge, y = S * 0.82 * cos(phi) - S * 0.10 + 0.13 * S * gore * v * v * v;
    float rs = S * (0.05 + 0.17 * sin(v * PI * 0.8)) * (1.0 + 0.3 * sin(an * 5.0 + v * 9.0 + now * 23.0)), ys = S * 2.1 * (1.0 - v);        // streaming, not yet full
    r = mix(rs, r, o); y = mix(ys, y, min(o, 1.0));
    float fold = clamp(j.down / 0.9, 0.0, 1.0); float3 p = float3(r * cos(an), y, r * sin(an));
    if (fold > 0.0) {                                                                                   // landed: the cap falls in and lies down beside him
        float crease = vnoise2(float2(a * 24.0, v * 9.0) + j.hs * 40.0);
        float3 flat1 = float3(p.x * 1.15 + S * 1.5 + 0.6 * crease, 0.05 + 0.55 * crease * (1.0 - v), p.z * (1.0 - 0.45 * v));
        float3 up = p + float3(S * 1.0 * fold, -4.2 * j.sc * fold * fold, 0.0); p = mix(up, flat1 - float3(0.0, 4.2 * j.sc + j.man.y, 0.0), fold * fold);
    }
    return p;
}
static float3 adHang(thread const AdJ& j, float3 p) {                       // swing about the man's shoulders
    float2x2 m = rot2(j.tilt); float2 q = m * float2(p.x, p.y); return float3(q.x, q.y, p.z);
}
vertex AdV vs_ad_silk(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant AdJ* js [[buffer(9)]], constant AdCam* cam [[buffer(10)]], TRACK_ARGS, constant float& shadow [[buffer(8)]]) {
    AdJ j = js[iid]; if (!j.on || j.a < 0.0) return adNone();
    AdCam c = cam[0]; float2 g = adGrid(vid, shadow > 0.5 ? 24 : 48, shadow > 0.5 ? 3 : 7);
    float3 p = adSilk(j, g.x, g.y, u.st), pa = adSilk(j, g.x + 0.004, g.y, u.st), pv = adSilk(j, g.x, g.y + 0.01, u.st);
    float3 nn = cross(pv - p, pa - p); nn = dot(nn, nn) > 1e-12 ? normalize(nn) : float3(0.0, 1.0, 0.0); if (dot(nn, float3(p.x, p.y + 1.0, p.z)) < 0.0) nn = -nn;
    float3 lift = float3(0.0, 4.2 * j.sc, 0.0), root = j.man + float3(0.0, 1.7 * j.sc, 0.0), w = root + adHang(j, p + lift) * (1.0 - 0.999 * j.gone);
    w.y = max(w.y, 0.04); float gore = floor(g.x * 16.0 - 0.001);
    float3 col = gmod(gore, 2.0) < 0.5 ? (j.red ? RED * 1.3 : PAPER * 0.98) : (j.red ? PAPER * 0.85 : PAPER * 0.66);
    return adOut(c, u, w, adHang(j, nn), col, float2(g.x * 16.0, g.y), 1.0, shadow);
}

// Fourteen pieces to a man: trunk, head, helmet, pack, reserve, thighs, shins, boots, upper arms, forearms.
vertex AdV vs_ad_man(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant AdJ* js [[buffer(9)]], constant AdCam* cam [[buffer(10)]], TRACK_ARGS, constant float& shadow [[buffer(8)]]) {
    int part = int(iid) % 15; AdJ j = js[iid / 15]; if (!j.on) return adNone();
    AdCam c = cam[0]; float open = clamp(j.open, 0.0, 1.0), crouch = clamp(j.down * 3.0, 0.0, 1.0) * (1.0 - clamp((j.down - 0.4) * 2.0, 0.0, 1.0)), stood = clamp(j.down * 3.0, 0.0, 1.0);
    float side = part > 4 ? ((part & 1) == 1 ? -1.0 : 1.0) : 0.0, kick = sin(j.a * 3.1 + j.hs * 11.0 + side * 1.4) * (1.0 - stood);
    float3 A = float3(0.0), B = float3(0.0); float ra = 0.1, rb = 0.1; float3 cloth = INK * 5.5, col = cloth;
    float3 hip = float3(side * 0.13, 0.92 - 0.35 * crouch, 0.0), knee = float3(side * 0.20, 0.50 - 0.10 * crouch, -0.08 - 0.10 * kick - 0.35 * crouch), foot = float3(side * 0.22, 0.08, 0.02 + 0.16 * kick);
    float3 sho = float3(side * 0.27, 1.50 - 0.35 * crouch, 0.0), elb = float3(side * 0.52, 1.66, -0.04), hand = float3(side * 0.34, 2.02, -0.02);
    if (stood > 0.0) { elb = mix(elb, float3(side * 0.42, 1.14, 0.0), stood); hand = mix(hand, float3(side * 0.45, 0.82, -0.10), stood); }
    if (open < 1.0) {                                                                                   // free fall: arms wide, knees bent back
        float w = 1.0 - open; elb = mix(elb, float3(side * 0.66, 1.46, -0.12), w); hand = mix(hand, float3(side * 0.90, 1.66 + 0.06 * sin(u.st * 17.0 + j.hs * 9.0), -0.22), w);
        knee = mix(knee, float3(side * 0.34, 0.52, -0.06), w); foot = mix(foot, float3(side * 0.42, 0.42, 0.42), w);
    }
    if (part == 0) { A = float3(0.0, 0.98 - 0.35 * crouch, 0.0); B = float3(0.0, 1.45 - 0.35 * crouch, 0.0); ra = 0.19; rb = 0.25; }
    else if (part == 1) { A = float3(0.0, 1.76 - 0.35 * crouch, -0.02); B = A + float3(0.0, 0.05, 0.0); ra = rb = 0.135; col = PAPER * 0.62; }
    else if (part == 2) { A = float3(0.0, 1.85 - 0.35 * crouch, 0.0); B = A + float3(0.0, 0.03, 0.0); ra = rb = 0.165; col = j.red ? RED * 1.3 : INK * 9.0; }
    else if (part == 3) { A = float3(0.0, 1.05 - 0.35 * crouch, 0.24); B = float3(0.0, 1.48 - 0.35 * crouch, 0.24); ra = 0.19; rb = 0.17; col = float3(0.20, 0.195, 0.175); }
    else if (part == 4) { A = float3(-0.10, 1.10 - 0.35 * crouch, -0.23); B = float3(0.10, 1.10 - 0.35 * crouch, -0.23); ra = rb = 0.11; col = float3(0.28, 0.27, 0.245); }
    else if (part < 7) { A = hip; B = knee; ra = 0.135; rb = 0.10; }
    else if (part < 9) { A = knee; B = foot; ra = 0.10; rb = 0.075; }
    else if (part < 11) { A = foot; B = foot + float3(0.0, -0.03, -0.17); ra = 0.095; rb = 0.075; col = INK * 1.5; }
    else if (part < 13) { A = sho; B = elb; ra = 0.11; rb = 0.08; }
    else { A = elb; B = hand; ra = 0.078; rb = 0.055; }
    float3 n; float3 p = adLimb(adGrid(vid, shadow > 0.5 ? 5 : 6, shadow > 0.5 ? 3 : 5), A, B, ra, rb, n);
    // body frame: leaning forward and tumbling a little until the silk takes him
    float lean = -1.15 * (1.0 - open); float2x2 lm = rot2(lean), ym = rot2(j.yaw);
    float2 q = lm * float2(p.z, p.y - 1.1); p = float3(p.x, q.y + 1.1, q.x); q = lm * float2(n.z, n.y); n = float3(n.x, q.y, q.x);
    q = ym * float2(p.x, p.z); p = float3(q.x, p.y, q.y); q = ym * float2(n.x, n.z); n = float3(q.x, n.y, q.y);
    float s = 1.45 * j.sc * (1.0 - j.gone); float3 root = float3(0.0, 1.7 * j.sc, 0.0);
    float3 w = j.man + root + adHang(j, p * s - root); w.y = max(w.y, 0.04);
    return adOut(c, u, w, adHang(j, n), col, float2(0.0), 2.0, shadow);
}

// Sixteen lines from the seams to two risers, and the two risers: flat ribbons never thinner than a pixel and a quarter.
vertex AdV vs_ad_lines(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant AdJ* js [[buffer(9)]], constant AdCam* cam [[buffer(10)]], TRACK_ARGS, constant float& shadow [[buffer(8)]]) {
    AdJ j = js[iid]; if (!j.on || j.a < 0.02 || j.down > 1.0) return adNone();
    AdCam c = cam[0]; int line = int(vid) / 6, co = int(vid) % 6; float3 root = j.man + float3(0.0, 1.7 * j.sc, 0.0), lift = float3(0.0, 4.2 * j.sc, 0.0), a, b; float wide = 0.018;
    float side = line >= 16 ? (line == 16 ? -1.0 : 1.0) : (cos((float(line) + 0.02) / 16.0 * TAU) < 0.0 ? -1.0 : 1.0);
    float3 riser = root + adHang(j, float3(side * 0.42 * j.sc, 1.15 * j.sc, 0.0));
    if (line < 16) { a = riser; b = root + adHang(j, adSilk(j, float(line) / 16.0, 1.0, u.st) + lift); }
    else { a = root + adHang(j, float3(side * 0.34 * j.sc, -0.25 * j.sc, 0.0)); b = riser; wide = 0.05; }
    a.y = max(a.y, 0.05); b.y = max(b.y, 0.05);
    bool end1 = co == 1 || co == 4 || co == 5; float s = co == 2 || co == 3 || co == 5 ? 1.0 : -1.0; float3 p = end1 ? b : a;
    float3 across = cross(b - a, p - c.ro); across = dot(across, across) > 1e-10 ? normalize(across) : float3(1.0, 0.0, 0.0);
    float px = max(dot(p - c.ro, c.f), 1.0) * 2.0 / (c.zoom * u.res.y); p += across * s * max(wide, 0.62 * px);
    return adOut(c, u, p, float3(0.0, 1.0, 0.0), INK * 2.2, float2(0.0), 3.0, shadow);
}

// An aeroplane: hull, two wings, two tail planes, a fin, four engines and their three-bladed screws.
static float3 adHull(float a, float v, thread float3& n) {
    float x = mix(-9.0, 8.5, v), nose = sqrt(max(1.0 - pow(clamp((x - 5.0) / 3.5, 0.0, 1.0), 2.0), 0.0)), tail = mix(0.16, 1.0, smoothstep(-9.0, -2.5, x)), r = 1.55 * nose * tail;
    float an = a * TAU, lift = 1.05 * smoothstep(-2.0, -9.0, x);
    n = normalize(float3(0.35 * smoothstep(5.0, 8.5, x) - 0.15 * smoothstep(-3.0, -9.0, x), cos(an), sin(an)));
    return float3(x, r * cos(an) + lift, r * sin(an));
}
static float3 adWing(float a, float s, float3 root, float3 tip, float3 chord, float3 thick, float c0, float c1, thread float3& n) {
    float an = a * TAU, x = 0.5 + 0.5 * cos(an), th = 0.11 * sin(an) * (1.0 - 0.65 * x); float len = mix(c0, c1, s), cap = sqrt(max(1.0 - pow(max(s - 0.93, 0.0) / 0.07, 2.0), 0.02));
    n = normalize(thick * sin(an) + chord * cos(an) * 0.12);
    return mix(root, tip, s) + chord * (x - 0.55) * len * cap + thick * th * len * cap;
}
vertex AdV vs_ad_plane(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant AdJ* js [[buffer(9)]], constant AdCam* cam [[buffer(10)]], TRACK_ARGS, constant float& shadow [[buffer(8)]]) {
    AdCam c = cam[0]; int part = int(iid) % 22, pl = int(iid) / 22; float2 g = adGrid(vid, 24, 24); float3 n = float3(0.0, 1.0, 0.0), p = float3(0.0), col = float3(0.150, 0.147, 0.136); float kind = 4.0;
    float3 X = float3(-1.0, 0.0, 0.0), Y = float3(0.0, 1.0, 0.0), Z = float3(0.0, 0.0, 1.0); float2 q = float2(0.0);
    if (part == 0) { p = adHull(g.x, g.y, n); q = float2(p.x, g.x); kind = 5.0; }
    else if (part < 3) { float s = part == 1 ? 1.0 : -1.0; p = adWing(g.x, g.y, float3(1.2, 1.35, s * 0.6), float3(0.2, 2.15, s * 12.5), X, Y, 4.2, 1.7, n); q = float2(g.y, 0.0); kind = 6.0; }
    else if (part < 5) { float s = part == 3 ? 1.0 : -1.0; p = adWing(g.x, g.y, float3(-7.6, 1.2, s * 0.3), float3(-8.6, 1.5, s * 5.0), X, Y, 2.3, 1.0, n); q = float2(g.y, 0.0); kind = 6.0; }
    else if (part == 5) { p = adWing(g.x, g.y, float3(-7.2, 1.4, 0.0), float3(-9.3, 6.0, 0.0), X, Z, 3.4, 1.3, n); q = float2(g.y, 1.0); kind = 6.0; }
    else {
        int e = part < 10 ? part - 6 : (part - 10) / 3; float ez = e == 0 ? -7.4 : e == 1 ? -3.9 : e == 2 ? 3.9 : 7.4; float3 at = float3(2.3 - abs(ez) * 0.08, 1.05 + abs(ez) * 0.07, ez);
        if (part < 10) { p = adLimb(g, at - float3(1.9, 0.0, 0.0), at + float3(1.3, 0.0, 0.0), 0.36, 0.55, n); col = float3(0.085, 0.082, 0.078); }
        else {
            float an = u.st * 31.0 + float((part - 10) % 3) * TAU / 3.0 + float(e) * 0.7; float3 dir = float3(0.0, cos(an), sin(an)), hub = at + float3(1.95, 0.0, 0.0);
            p = adWing(g.x, g.y, hub, hub + dir * 1.75, float3(0.0, -sin(an), cos(an)), float3(1.0, 0.0, 0.0), 0.42, 0.26, n); col = g.y > 0.82 ? RED * 1.5 : INK * 2.0;
        }
    }
    float3 w = p + float3(adPlaneX(pl, u.st), AD_PLANE_Y + 0.15 * sin(u.st * 1.7 + float(pl) * 2.0), adPlaneZ(pl));
    return adOut(c, u, w, n, col, q, kind, shadow);
}

// Trees stand in the hedges; three pieces each.
vertex AdV vs_ad_tree(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant AdJ* js [[buffer(9)]], constant AdCam* cam [[buffer(10)]], TRACK_ARGS, constant float& shadow [[buffer(8)]]) {
    AdCam c = cam[0]; int part = int(iid) % 3, t = int(iid) / 3, cell = t / 12, e = t % 12; float cx = float(cell % 9) - 4.0, cz = float(cell / 9) - 1.0;
    float h = hash11(float(t) * 0.731 + 5.0), h2 = hash11(h * 57.0 + 1.0); float gx = e < 7 ? cx + (float(e) + 0.2 + 0.6 * h) / 7.0 : cx, gz = e < 7 ? cz : cz + (float(e - 7) + 0.2 + 0.6 * h) / 5.0;
    float2 p2 = float2(gx * 46.0, gz * 33.0); for (int it = 0; it < 2; it++) p2 = float2((gx - 0.15 * sin(p2.y * 0.02)) * 46.0, (gz - 0.2 * sin(p2.x * 0.017)) * 33.0);
    if (h2 < 0.18 || abs(p2.y - adRiver(p2.x)) < 7.0 || abs(p2.y - 24.0 - 9.0 * sin(p2.x * 0.031)) < 2.6) return adNone();
    float s = 0.55 + 0.65 * h2; float3 base = float3(p2.x, 0.0, p2.y), A, B; float ra, rb; float3 col = INK * 4.0 + float3(0.028, 0.027, 0.023) * h;
    if (part == 0) { A = base; B = base + float3(0.0, 1.7 * s, 0.0); ra = 0.22 * s; rb = 0.14 * s; col = INK * 2.0; }
    else if (part == 1) { A = base + float3(0.0, 2.1 * s, 0.0); B = A + float3(0.0, 0.9 * s, 0.0); ra = 1.25 * s; rb = 0.85 * s; }
    else { A = base + float3((h - 0.5) * 1.8 * s, 2.0 * s, (h2 - 0.5) * 1.6 * s); B = A + float3(0.0, 0.35 * s, 0.0); ra = 0.85 * s; rb = 0.70 * s; }
    float2 g = adGrid(vid, shadow > 0.5 ? 6 : 8, shadow > 0.5 ? 4 : 6); float3 n; float3 p = adLimb(g, A, B, ra, rb, n);
    if (part > 0) p += n * s * 0.75 * (vnoise(n * 2.6 + h * 30.0 + float(part) * 7.0) - 0.42);
    return adOut(c, u, p, n, col, float2(0.0), part > 0 ? 8.0 : 2.0, shadow);
}

// Farms: walls and a pitched roof, in threes and fours beside the road.
vertex AdV vs_ad_house(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant AdJ* js [[buffer(9)]], constant AdCam* cam [[buffer(10)]], TRACK_ARGS, constant float& shadow [[buffer(8)]]) {
    AdCam c = cam[0]; int h0 = int(iid) / 4, m = int(iid) % 4; float h = hash11(float(iid) * 3.17 + 2.0), h2 = hash11(h * 77.0);
    float fx = (float(h0) - 6.0) * 31.0 + 9.0 * hash11(float(h0) + 0.5), fz = 24.0 + 9.0 * sin(fx * 0.031) + (h0 % 2 == 0 ? 7.0 : -7.0);
    float3 at = float3(fx + float(m % 2) * 6.5 - 3.0 + 2.0 * h, 0.0, fz + float(m / 2) * 5.0 * (h0 % 2 == 0 ? 1.0 : -1.0)), ext = float3(1.5 + 1.3 * h, 1.5 + 0.9 * h2, 1.2 + 0.5 * h);
    int v = int(vid); float3 p, n, col = float3(0.40, 0.385, 0.345) * (0.75 + 0.4 * h2); float kind = 7.0; float2 q = float2(0.0);
    if (v < 30) {                                                                                       // four walls and the ceiling
        int face = v / 6; float2 g = adGrid(uint(v % 6), 1, 1) * 2.0 - 1.0;
        n = face == 0 ? float3(1, 0, 0) : face == 1 ? float3(-1, 0, 0) : face == 2 ? float3(0, 0, 1) : face == 3 ? float3(0, 0, -1) : float3(0, 1, 0);
        float3 s = face < 2 ? float3(0, 0, 1) : float3(1, 0, 0), t = face == 4 ? float3(0, 0, 1) : float3(0, 1, 0);
        float3 local = n + s * g.x + t * g.y; p = at + float3(local.x * ext.x, (local.y * 0.5 + 0.5) * ext.y, local.z * ext.z); q = float2(dot(local * ext, s), p.y);
    } else if (v < 42) {                                                                                // two slopes of roof
        int face = (v - 30) / 6; float2 g = adGrid(uint((v - 30) % 6), 1, 1); float sd = face == 0 ? 1.0 : -1.0, rise = ext.z * 0.85;
        p = at + float3((g.x * 2.0 - 1.0) * (ext.x + 0.25), ext.y + rise * g.y, sd * (ext.z + 0.25) * (1.0 - g.y)); n = normalize(float3(0.0, ext.z, sd * rise)); col = h2 > 0.82 ? RED * 0.9 : INK * 6.0; kind = 2.0;
    } else {                                                                                            // gables
        int w = v - 42; float sd = w < 3 ? 1.0 : -1.0; int cv = w % 3; n = float3(sd, 0.0, 0.0);
        p = at + float3(sd * ext.x, cv == 2 ? ext.y + ext.z * 0.85 : ext.y, cv == 0 ? -ext.z : cv == 1 ? ext.z : 0.0); kind = 2.0;
    }
    return adOut(c, u, p, n, col, q, kind, shadow);
}

fragment float4 fs_ad_mesh(AdV in [[stage_in]], constant U& u [[buffer(0)]], constant AdCam* cam [[buffer(10)]]) {
    AdCam c = cam[0]; float dist = length(in.w - c.ro);
    if (in.kind < 0.0) return epOut(adFog(adGround(in.w.xz, 0.0, dist), in.w, c.ro, u.beat));       // a shadow: the ground without its sun
    float3 l = normalize(AD_L), n = normalize(in.n), view = (c.ro - in.w) / max(dist, 1e-3), col = in.col; float back = 0.0, ao = 0.9;
    if (dot(n, view) < 0.0) { n = -n; back = 1.0; }
    if (in.kind > 0.5 && in.kind < 1.5) {                                                               // silk
        float seam = min(fract(in.q.x), 1.0 - fract(in.q.x)); col *= 1.0 - 0.45 * smoothstep(0.07, 0.02, seam);
        col *= 1.0 - 0.10 * smoothstep(0.02, 0.0, abs(fract(in.q.y * 4.0) - 0.5));                      // reinforcing tapes
        if (in.q.y > 0.94) col *= 0.55; if (in.q.y < 0.05) col = INK * 3.0;
        ao = back > 0.5 ? 0.55 + 0.45 * in.q.y : 0.95;
        float through = back * max(dot(-n, l), 0.0); return epOut(adFog(clLit(col * (back > 0.5 ? 0.62 : 1.0), n, l, 1.0, ao, 0.85) + col * through * 0.55, in.w, c.ro, u.beat));
    }
    if (in.kind > 4.5 && in.kind < 5.5) {                                                               // hull: glazing, frames, the open door, a band
        float x = in.q.x, an = in.q.y * TAU;
        col *= 1.0 - 0.35 * smoothstep(0.035, 0.0, abs(fract(x * 0.55) - 0.5) - 0.47);
        if (x > 6.1 && x < 7.2 && cos(an) > 0.25) col = INK * (1.5 + 14.0 * step(0.5, fract(an * 3.0)) * step(x, 6.35));
        if (x > -3.1 && x < -1.6 && sin(an) < -0.72 && cos(an) < 0.45) col = INK * 0.6;
        if (x > -0.4 && x < 3.6 && abs(cos(an) - 0.20) < 0.09 && fract(x * 1.25) < 0.45) col = INK * 1.4;
        if (x > -6.2 && x < -4.9) col = RED * 1.15;
    }
    if (in.kind > 5.5 && in.kind < 6.5) { col *= 1.0 - 0.30 * smoothstep(0.012, 0.0, abs(fract(in.q.x * 6.0) - 0.5) - 0.48); if (in.q.x > 0.80 && in.q.x < 0.87) col = in.q.y > 0.5 ? RED * 1.15 : PAPER * 0.9; }
    if (in.kind > 6.5) { float2 w = float2(fract(in.q.x * 0.9) - 0.5, in.q.y - 0.85); if (abs(w.x) < 0.17 && abs(w.y) < 0.30) col = INK * 2.0; }
    if (in.kind > 7.5) {                                                                                // foliage: broken into leaf clumps, darker underneath
        float leaf = vnoise(in.w * 3.2), fine = vnoise(in.w * 9.0); n = normalize(n + float3(leaf - 0.5, fine - 0.5, vnoise(in.w * 3.2 + 9.0) - 0.5) * 1.5); col *= 0.55 + 1.1 * leaf * fine + 0.35 * fine; ao = clamp(0.62 + 0.5 * n.y, 0.3, 1.0);
    }
    if (in.kind > 1.5 && in.kind < 2.5) ao = clamp(0.55 + 0.45 * n.y + 0.2, 0.45, 1.0);
    float3 lit = clLit(col, n, l, 1.0, ao, 0.88);
    if (in.kind > 3.5 && in.kind < 6.5) lit += float3(0.35, 0.34, 0.31) * pow(max(dot(reflect(-view, n), l), 0.0), 24.0);   // paint over aluminium
    lit += float3(0.10, 0.097, 0.09) * pow(1.0 - max(dot(n, view), 0.0), 4.0) * (in.kind < 2.5 ? 1.0 : 0.4);
    return epOut(adFog(lit, in.w, c.ro, u.beat));
}
