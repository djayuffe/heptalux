// 115. CHAIROPLANE - three crowns turning against each other. The angle of every chain is the real one: the seat hangs
// where gravity and the turn agree, tan(angle) = r w w / g, so the whole ride opens as it gathers speed.
struct SwingScene {
    float turn, high[3], rim[3], len[3], num[3], sn[3], cs[3], dir[3];
    float map(float3 p) const {
        float r = length(p.xz), d = p.y, mast = max(r - mix(3.2, 1.35, clamp(p.y / 30.0, 0.0, 1.0)), p.y - 58.0); float py = p.y - 4.0 * floor(p.y / 4.0); mast = max(mast, -max(abs(py - 2.0) - 1.45, -(p.y - 3.0)) - 0.0) ;
        float a0 = p.y > 3.0 ? atan2(p.x, p.z) * 6.0 / TAU : 0.0, post = p.y > 3.0 && p.y < 58.0 ? max(abs(fract(a0) - 0.5) * r * TAU / 6.0 - 0.22, r - mix(3.2, 1.35, clamp(p.y / 30.0, 0.0, 1.0))) : 1e3; d = min(d, min(mast, max(post, 0.0) + min(post, 0.0)) * 0.9);
        d = min(d, max(r - 9.0, p.y - 0.8));
        for (int i = 0; i < 3; i++) {
            float y = p.y - high[i], R = rim[i], hat = max(abs(y + 0.16 * (r - 2.0) - 1.6) - 0.35, r - R - 0.5); hat = min(hat, max(abs(r - R) - 0.30, abs(y + 0.05 + 0.0) - 0.75)); d = min(d, hat * 0.95);
            float reach = R + len[i] * sn[i] + 2.0, box = max(r - reach, max(y - 1.0, -y - len[i] - 2.4)); if (box > 1.2) { d = min(d, box); continue; }
            float w = TAU / num[i], a = atan2(p.x, p.z) - turn * dir[i], k = a - w * floor(a / w + 0.5); float2 q = float2(sin(k) * r, cos(k) * r - R); float3 v = float3(q.x, dot(float2(q.y, -y), float2(sn[i], cs[i])), dot(float2(q.y, -y), float2(cs[i], -sn[i])));       // along the chain, and out of it
            float L = len[i], u0 = clamp(v.y, 0.0, L); float ch = length(float3(abs(v.x) - 0.30, v.y - u0, v.z)) - 0.040; d = min(d, ch);
            float3 s = float3(v.x, v.y - L, v.z); d = min(d, hzBox(s - float3(0.0, 0.15, 0.0), float3(0.42, 0.07, 0.34), 0.03)); d = min(d, hzBox(s - float3(0.0, -0.30, 0.34), float3(0.42, 0.42, 0.05), 0.03));
            float man = ffCone(s, float3(0.0, -0.08, 0.10), float3(0.0, -0.80, 0.16), 0.20, 0.24); man = min(man, length(s - float3(0.0, -1.22, 0.14)) - 0.19); man = min(man, ffCone(float3(abs(s.x) - 0.14, s.y, s.z), float3(0.0, 0.0, -0.1), float3(0.0, 0.10, -0.55), 0.12, 0.10)); man = min(man, ffCone(float3(abs(s.x) - 0.14, s.y, s.z), float3(0.0, 0.10, -0.55), float3(0.0, 0.72, -0.80), 0.10, 0.08));
            man = min(man, ffCone(float3(abs(s.x), s.y, s.z), float3(0.22, -0.78, 0.14), float3(0.46, -1.42, -0.05), 0.075, 0.06)); d = min(d, man);
        }
        return d;
    }
};
fragment float4 fs_swings(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    SwingScene s; float ph = clamp(u.phase, 0.0, 1.0), T = u.beat / max(ph, 1e-3), W = 0.155 * TAU / 2.0; float x2 = TAU * ph, w = W * (0.62 - 0.62 * cos(x2)) ; s.turn = W * 0.62 * (u.beat - T * sin(x2) / TAU); if (ph < 2e-3) s.turn = 0.0;
    s.high[0] = 30.0; s.high[1] = 42.0; s.high[2] = 53.0; s.rim[0] = 15.0; s.rim[1] = 10.5; s.rim[2] = 6.5; s.len[0] = 17.0; s.len[1] = 12.0; s.len[2] = 8.0; s.num[0] = 26.0; s.num[1] = 18.0; s.num[2] = 11.0; s.dir[0] = 1.0; s.dir[1] = -1.15; s.dir[2] = 1.35;
    for (int i = 0; i < 3; i++) { float a = 0.0, g = 3.4 * w * w * s.dir[i] * s.dir[i] / 3.6; for (int k = 0; k < 9; k++) a = mix(a, atan((s.rim[i] + s.len[i] * sin(a)) * g), 0.7); a += 0.03 * sin(u.beat * PI / 2.0 + float(i)); s.sn[i] = sin(a); s.cs[i] = cos(a); }
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = gmod(u.beat, 16.0), a = u.beat * 0.02 + 0.6; float3 ro, ta;
    if (cut < 0.5) { ro = float3(44.0 * sin(a), 2.0, -50.0 * cos(a)); ta = float3(0.0, 31.0, 0.0); }
    else if (cut < 1.5) { ro = float3(9.0, 1.4 + 0.1 * b, -13.0); ta = float3(-1.0, 33.0, 3.0); }
    else if (cut < 2.5) { ro = float3(16.0 * sin(a), 76.0, -16.0 * cos(a)); ta = float3(3.0, 0.0, 4.0); }
    else { ro = float3(-37.0 + 0.4 * b, 21.0, -30.0); ta = float3(4.0, 28.0, 4.0); }
    ro += float3(9.0 * u.mouse.x, 6.0 * max(u.mouse.y, -0.2), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, cut < 0.5 ? 1.45 : cut > 1.5 && cut < 2.5 ? 1.25 : 1.0), l = normalize(float3(-0.46, 0.78, -0.36)), sky = clSky(rd.y, 1.25), col = sky;
    float t = hzMarch(s, ro, rd, 0.3, 190.0, 90, 0.90); if (t < 0.0 && rd.y < -0.002) t = min(-ro.y / rd.y, 700.0);
    if (t > 0.0) {
        float3 x = ro + rd * t; bool fl = x.y < 0.02 + 0.001 * t; float3 n = fl ? float3(0.0, 1.0, 0.0) : hzNormal(s, x, 0.012 + 0.0002 * t); float r = length(x.xz), sh = ffShadow(s, x + n * 0.06, l, 0.15, 90.0, fl ? 44 : 14, 26.0), ao = hzOcc(s, x, n, 0.7); float3 base = PAPER * 0.60; bool man = false;
        if (fl) { float ring = fract(r / 4.6), sp = abs(fract(atan2(x.x, x.z) * 48.0 / TAU + 0.5 * gmod(floor(r / 4.6), 2.0)) - 0.5); base *= (0.94 + 0.10 * hash11(floor(r / 4.6))) * (1.0 - 0.45 * exp(-t * 0.006) * smoothstep(0.46, 0.485, max(abs(ring - 0.5), sp))); }
        else {
            base = INK * 3.0;
            bool hat = false; for (int i = 0; i < 3 && !hat; i++) { float y = x.y - s.high[i], R = s.rim[i]; if (y > -1.0 && y < 2.4 && r < R + 0.8) { hat = true; float g = (atan2(x.x, x.z) - s.turn * s.dir[i]) * s.num[i] / TAU; base = r > R - 0.4 && n.y < 0.7 ? (fract(g + 0.5) < 0.5 ? RED * 1.1 : PAPER * 0.85) : (fract(g * 0.5) < 0.5 ? RED : PAPER * 0.8); if (r > R - 0.5 && abs(y - 0.25) < 0.22 && length(float2((fract(g * 2.0) - 0.5) * r * TAU / s.num[i] * 0.5, y - 0.25)) < 0.17) base = float3(1.6, 1.5, 1.3) * (0.7 + 1.4 * u.snare * step(0.5, fract(floor(g * 2.0) * 0.5 + 0.25))); }
                else if (r > R + s.len[i] * s.sn[i] - 0.8 && y < -1.0 && y > -s.len[i] - 2.3) { float g = floor((atan2(x.x, x.z) - s.turn * s.dir[i]) * s.num[i] / TAU + 0.5); man = true; base = hash11(gmod(g, s.num[i]) + 20.0 * float(i)) > 0.90 ? RED * 1.25 : INK * 2.2; } }
        }
        (void)man; col = clLit(base, n, l, sh, ao, 0.95); col = mix(sky, col, exp(-pow(t * 0.0068, 2.4)));
    }
    return epOut(col);
}

// 116. CANTILEVER - two halves of a bridge, begun from two shores by people who have only ever written to each other. A
// bay flies up into its place on every second beat; they meet in the middle, or they had better.
struct BridgeScene {
    float beat, train;
    float depth(float x) const { float a = abs(abs(x) - 60.0) / 60.0; return mix(27.0, 5.0, 1.0 - (1.0 - a) * (1.0 - a)); }
    float truss(float2 p, float z) const {                                                               // one plane of it, p in bridge coordinates
        float s = abs(p.x), o = s - 60.0, k = clamp(floor(abs(o) / 4.0), 0.0, 14.0), sg = o < 0.0 ? -1.0 : 1.0;
        float age = (beat - 6.0 - 2.0 * k) * 0.5; if (age <= 0.0) return 1e3; p.y += 34.0 * (1.0 - hzEase(age * 1.4)) * step(age, 1.6);
        float x0 = 60.0 + sg * 4.0 * k, x1 = x0 + sg * 4.0, d0 = depth(x0), d1 = depth(x1), f = (s - x0) / (x1 - x0), top = mix(d0, d1, f) * 0.62, bot = -mix(d0, d1, f) * 0.38;
        float2 q = float2(s, p.y); float r = min(abs(p.y - top), abs(p.y - bot)) * 0.96 - 0.42; r = min(r, abs(p.y) - 0.34);
        r = min(r, min(hzSeg(q, float2(x0, d0 * 0.62), float2(x0, -d0 * 0.38)), hzSeg(q, float2(x1, d1 * 0.62), float2(x1, -d1 * 0.38))) - 0.26);
        r = min(r, min(hzSeg(q, float2(x0, d0 * 0.62), float2(x1, -d1 * 0.38)), hzSeg(q, float2(x0, -d0 * 0.38), float2(x1, d1 * 0.62))) - 0.17);
        float hang = min(min(x0, x1) - s, s - max(x0, x1)); return length(max(float2(r, abs(z) - 0.26), float2(0.0))) + max(hang, 0.0) * 0.0 + min(max(r, abs(z) - 0.26), 0.0);
    }
    float map(float3 p) const {
        float3 q = p - float3(0.0, 40.0, 0.0); float side = abs(q.z), lean = 5.0 + 0.10 * q.y, d = 1e3;
        float bd = max(max(side - 8.5, abs(q.x) - 121.0), max(q.y - 18.0, -q.y - 46.0));
        if (bd > 4.0) d = bd; else {
            d = truss(q.xy, side - lean) * 0.95;
            float s = abs(q.x), k = clamp(floor(abs(s - 60.0) / 4.0), 0.0, 14.0); float age = (beat - 6.0 - 2.0 * k) * 0.5;
            if (age > 0.0) { float yy = q.y + 34.0 * (1.0 - hzEase(age * 1.4)) * step(age, 1.6), sx = s - 4.0 * floor(s / 4.0 + 0.5); d = min(d, max(max(abs(yy) - 0.16, side - 4.8), -(abs(sx) + 0.0) - 1.0)); float dp = depth(s); d = min(d, max(max(abs(sx) - 0.16, abs(yy - dp * 0.62) - 0.18), side - lean)); }
            float px = s - 60.0; d = min(d, max(hzBox(float3(px, q.y + 31.0, side - 6.2), float3(3.0 - 0.03 * (q.y + 45.0), 20.5, 2.6), 0.2), -1e3) * 0.97); d = min(d, hzBox(float3(px, q.y + 3.0, q.z), float3(0.7, 20.0, lean + 0.3), 0.1) > 0.0 ? max(abs(abs(px) - 0.0) - 0.6, max(abs(side - lean) - 0.55, max(q.y - 17.6, -11.0 - q.y))) : max(abs(px) - 0.6, max(abs(side - lean) - 0.55, max(q.y - 17.6, -11.0 - q.y))));
            float tx = q.x - train, lx = tx - 9.4 * floor(tx / 9.4 + 0.5), id = floor(tx / 9.4 + 0.5); if (abs(id) < 5.5) d = min(d, hzBox(float3(lx, q.y - 2.35, q.z), float3(4.4, 1.6, 1.6), 0.25)); else d = min(d, max(abs(tx) - 50.0, 1.0));
        }
        float bank = 121.0 - abs(p.x) + 9.0 * (vnoise(float3(p.x * 0.05, p.y * 0.09, p.z * 0.05)) - 0.4) - 0.42 * max(38.0 - p.y, 0.0) * 1.1; bank = max(bank, p.y - 39.4 - 4.0 * vnoise2(p.xz * 0.04) * smoothstep(7.0, 22.0, side)); d = min(d, bank * 0.72);
        return d;
    }
};
fragment float4 fs_bridge(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    BridgeScene s; s.beat = u.beat; s.train = -230.0 + 12.0 * max(u.beat - 38.0, 0.0);
    float cut = gmod(floor(u.beat / 16.0), 4.0), b = gmod(u.beat, 16.0); float3 ro, ta;
    if (cut < 0.5) { ro = float3(-26.0 + 0.7 * b, 9.0, -88.0); ta = float3(-16.0 + 0.7 * b, 33.0, 0.0); }
    else if (cut < 1.5) { ro = float3(30.0 - 0.5 * b, 5.0, -24.0); ta = float3(48.0 - 0.6 * b, 42.0, 0.0); }
    else if (cut < 2.5) { ro = float3(6.0, 62.0 - 0.8 * b, -84.0); ta = float3(0.0, 38.0, 0.0); }
    else { ro = float3(-64.0 + 1.0 * b, 47.0, -26.0); ta = float3(20.0, 41.0, 4.0); }
    ro += float3(14.0 * u.mouse.x, 8.0 * max(u.mouse.y, -0.3), 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, cut > 1.5 && cut < 2.5 ? 1.25 : 1.0), l = normalize(float3(0.56, 0.52, -0.62)), sky = clSky(rd.y, 1.25), col = sky; float sd = length(cross(rd, normalize(float3(-0.12, 0.20, 1.0)))); if (rd.z > 0.05) { float px = 1.6 / u.res.y; col = mix(col, float3(0.86, 0.83, 0.76), smoothstep(px, -px, sd - 0.17)); } sky = col;
    float t = hzMarch(s, ro, rd, 0.5, 330.0, 104, 0.95), tw = rd.y < -0.001 ? -ro.y / rd.y : 1e5; bool sea = tw < 1e4 && (t < 0.0 || t > tw); float3 R = rd, X = ro + rd * max(t, 0.0); float mul = 1.0; bool seen = t > 0.0 && !sea; float foam = 0.0;
    if (sea) {                                                                                           // the river gives it back upside down
        X = ro + rd * tw; float2 q = X.xz * float2(0.35, 0.8); float k = 0.9 / (1.0 + 0.03 * tw); float3 n = normalize(float3(0.13 * k * (vnoise2(q + u.beat * 0.25) - 0.5), 1.0, 0.24 * k * (vnoise2(q * 1.7 - u.beat * 0.2) - 0.5))); R = reflect(rd, n); R.y = abs(R.y) + 0.002; mul = 0.10 + 0.90 * pow(1.0 - max(dot(n, -rd), 0.0), 4.0);
        float3 y = X + float3(0.0, 0.05, 0.0); float t2 = hzMarch(s, y + R * 1.0, R, 0.5, 200.0, 56, 1.0); if (t2 > 0.0) { X = y + R * (t2 + 1.0); seen = true; } foam = 0.0;
    }
    float3 body = sea ? clSky(R.y, 1.1) : sky; float far = sea ? tw : max(t, 0.0);
    if (seen) {
        float3 q = X - float3(0.0, 40.0, 0.0), n = hzNormal(s, X, 0.02 + 0.0004 * far); float sh = sea ? 1.0 : ffShadow(s, X + n * 0.10, l, 0.3, 90.0, 18, 14.0), ao = sea ? 0.9 : hzOcc(s, X, n, 0.9), s1 = abs(q.x); bool train = abs(q.x - s.train) < 47.5 && abs(q.z) < 2.0 && q.y > 0.5 && q.y < 4.4, pier = abs(s1 - 60.0) < 5.0 && q.y < -10.6 && abs(q.z) < 10.0, bank = s1 > 96.0 && (abs(q.z) > 8.6 || q.y < -1.0) && !pier && (q.y < -0.5 || abs(q.z) > 8.6 || s1 > 122.0);
        float3 base = train ? RED * 1.15 : pier ? float3(0.42, 0.41, 0.38) * (0.85 + 0.20 * hash21(floor(X.xy / float2(2.4, 1.3)))) : bank ? float3(0.24, 0.233, 0.215) * (0.6 + 0.7 * vnoise(X * float3(0.2, 0.7, 0.2))) : INK * 2.6;
        if (train) { float lx = q.x - s.train; lx -= 9.4 * floor(lx / 9.4 + 0.5); if (abs(q.y - 2.75) < 0.42 && abs(lx) < 4.0 && abs(fract(lx / 1.5) - 0.5) < 0.34) base = float3(0.95, 0.90, 0.78); }
        body = clLit(base, n, l, sh, ao, 1.0) + (bank || pier ? float3(0.0) : float3(0.07) * pow(max(dot(n, normalize(l - R)), 0.0), 16.0) * sh); body = mix(clSky(R.y, 1.1), body, exp(-pow(length(X - ro) * 0.0050, 2.6)));
    }
    col = sea ? float3(0.020, 0.0198, 0.019) + body * mul : body; if (sea) col = mix(sky, col, exp(-pow(far * 0.0052, 2.0)));
    return epOut(col);
}

// 117. HOURGLASS - a town stands on the sand it is running out of. What sinks above is buried below, and when the last
// of it has gone the whole thing is turned over and the town has to begin again.
struct GlassScene {
    float f, stream, beat;                                                                               // f: share of the sand that has fallen
    float wall(float y) const { float a = clamp(abs(y) / 9.0, 0.0, 1.0); return 0.34 + 5.4 * pow(max(sin(PI * min(a * 0.80 + 0.02, 1.0)), 0.0), 1.35) * smoothstep(0.0, 0.10, a + 0.02); }
    float up(float r) const { return mix(5.6, 0.0, pow(f, 1.5)) - 1.7 * smoothstep(0.0, 0.25, f) * exp(-r * r * 0.35) + 0.16 * r * smoothstep(0.0, 0.3, f); }
    float low(float r) const { return -9.0 + 5.9 * pow(f, 0.62) + 1.1 * smoothstep(0.0, 0.1, f) * (1.0 - 0.32 * r); }
    float town(float3 p, bool top) const {
        float2 c = float2(0.98), id = clamp(floor(p.xz / c), float2(-6.0), float2(5.0)), q = p.xz - (id + 0.5) * c; float h = hash21(id + (top ? 3.0 : 40.0)), rc = length((id + 0.5) * c); if (h < 0.22) return 0.45;
        float g = top ? up(rc) : low(rc); if (top && rc > wall(max(g, 0.0)) - 0.55) return 0.45; float base = top ? g - 1.5 * smoothstep(3.6, 0.0, rc) * smoothstep(0.05, 0.6, f) : -9.0, tall = top ? 0.55 + 1.9 * h * h : 0.6 + 4.6 * h * h; float tilt = top ? 0.32 * smoothstep(0.05, 0.7, f) * (1.0 - rc / 6.0) : 0.0; float2 dir = (id + 0.5) * c / max(rc, 0.1); q += dir * (p.y - base) * tilt;
        float w = 0.24 + 0.12 * hash11(h * 77.0), b = hzBox(float3(q.x, p.y - base - tall * 0.5 + 0.6, q.y), float3(w, tall * 0.5 + 0.6, w), 0.01); float roof = h > 0.62 ? max(abs(q.x) + abs(q.y) - w * 1.3 + (p.y - base - tall) * 0.7, base + tall - p.y) * 0.7 : 1e3; return min(b, roof);
    }
    float map(float3 p) const {
        float r = length(p.xz), in0 = r - wall(p.y) + 0.14, d;
        if (p.y > 0.0) d = max(p.y - up(r), -0.02 - p.y) * 0.80; else d = (p.y - low(r)) * 0.85;
        if (r < 6.2 && abs(p.y) < 9.2) d = min(d, town(p, p.y > 0.0) * 0.90);
        d = max(d, in0 * 0.80); if (p.y < 0.4 && stream > 0.0) d = min(d, max(r - 0.085 - 0.022 * sin(p.y * 7.0 + beat * 25.0) - 0.010 * abs(p.y), max(p.y - 0.4, low(0.0) - p.y)) * 0.9);
        d = min(d, max(r - 7.4, abs(abs(p.y) - 9.75) - 0.62)); d = min(d, max(r - 6.6, abs(abs(p.y) - 9.0) - 0.22));
        float a = atan2(p.x, p.z), w = TAU / 3.0; a -= w * floor(a / w + 0.5); float2 q = float2(sin(a) * r, cos(a) * r - 6.75); float y = abs(p.y); d = min(d, (length(q) - 0.26 - 0.14 * cos(y * 2.1) * smoothstep(9.0, 6.0, y) - 0.10 * smoothstep(0.7, 0.3, y)) * 0.85);
        return d;
    }
};
struct GlassShell { GlassScene s; float map(float3 p) const { return max((length(p.xz) - s.wall(p.y)) * 0.62, abs(p.y) - 9.0); } };
fragment float4 fs_hourglass(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float c = gmod(u.beat, 32.0), cyc = floor(u.beat / 32.0), fl = smoothstep(29.6, 32.0, c), first = step(1.0, cyc); GlassScene s; s.f = clamp((c - 0.5) / 28.0, 0.0, 1.0); s.stream = c > 0.5 && c < 28.6 ? 1.0 : 0.0; s.beat = u.beat; float ang = PI * fl; if (fl > 0.5) { s.f = 0.0; ang -= PI; } (void)first;
    float a = 0.7 + u.beat * 0.045, cut = c < 12.0 ? 0.0 : c < 20.0 ? 1.0 : c < 28.0 ? 2.0 : 0.0; float3 ro = cut < 0.5 ? float3(0.0, 2.5, -22.5) : cut < 1.5 ? float3(0.0, 7.6, -14.5) : float3(0.0, -4.2, -14.0), ta = cut < 0.5 ? float3(0.0, -0.2, 0.0) : cut < 1.5 ? float3(0.0, 2.6, 0.0) : float3(0.0, -5.6, 0.0);
    ro.yz = rot2(0.5 * u.mouse.y) * ro.yz; ro.y = max(ro.y, -8.0); float3 rd = camRay(uv, ro, ta, 0.0, 1.22), l = normalize(float3(-0.55, 0.70, -0.46)); float fy = -10.4 - 0.0;
    float3 back = PAPER * mix(0.92, 0.60, smoothstep(-0.2, 0.9, length(uv) * 0.6)), col = back; float tf = rd.y < 0.0 && fl <= 0.0 ? (fy - ro.y) / rd.y : -1.0;
    float2x2 roll = rot2(ang), yaw = rot2(a + 2.4 * u.mouse.x); float3 o = ro, d = rd, L = l; o.xy = roll * o.xy; d.xy = roll * d.xy; L.xy = roll * L.xy; o.xz = yaw * o.xz; d.xz = yaw * d.xz; L.xz = yaw * L.xz;
    if (tf > 0.0) { float3 x = ro + rd * tf, xx = x; xx.xz = yaw * x.xz; float r = length(x.xz), sh = hzShadow(s, xx + float3(0.0, 0.03, 0.0), L, 0.10, 32.0, 26, 9.0); col = mix(back, PAPER * 0.90 * (0.30 + 0.72 * sh) * (1.0 - 0.45 * exp(-max(r - 7.2, 0.0) * 1.1)), exp(-r * r * 0.0011)); }
    float bnd = dot(o, d), bh = bnd * bnd - dot(o, o) + 156.0;
    if (bh > 0.0) {
        float t0 = max(-bnd - sqrt(bh), 0.05), t1 = -bnd + sqrt(bh), t = hzMarch(s, o, d, t0, t1, 88, 0.92);
        GlassShell g; g.s = s; float tg = hzMarch(g, o, d, t0, t1, 48, 1.0);
        if (t > 0.0) {
            float3 x = o + d * t, n = hzNormal(s, x, 0.008 + 0.0004 * t); float r = length(x.xz), sh = hzShadow(s, x + n * 0.03, L, 0.06, 16.0, 16, 12.0), ao = hzOcc(s, x, n, 0.35); bool frame = r > 5.95 || abs(x.y) > 8.76, inside = r < s.wall(x.y) - 0.05 && !frame; float3 base = INK * 2.4;
            if (inside || (!frame && r < 0.6)) {
                bool top = x.y > 0.0; float sand = x.y - (top ? s.up(r) : s.low(r)); bool grain = sand < 0.035 || r < 0.22;
                if (grain) base = RED * (0.95 + 0.35 * vnoise(x * 9.0)) * (0.90 + 0.10 * sin(x.y * 5.0 + 1.5 * vnoise(x * 0.9)));
                else { base = PAPER * 0.88; float2 w = abs(fract(float2((abs(n.x) > abs(n.z) ? x.z : x.x) * 6.0, x.y * 4.2)) - 0.5); if (abs(n.y) < 0.4 && max(w.x * 0.9, w.y) < 0.27) base = INK * 2.0; }
            } else base = INK * 2.4 + 0.012 * step(0.5, fract(x.y * 3.0));
            col = clLit(base, n, L, sh, ao, 0.95); if (frame) col += float3(0.10) * pow(max(dot(n, normalize(L - d)), 0.0), 40.0) * sh;
        }
        if (tg > 0.0 && (t < 0.0 || tg < t + 0.02)) {                                                    // thin glass bends nothing; it only shines
            float3 x = o + d * tg, n = hzNormal(g, x, 0.01), rr = reflect(d, n); float fr = 0.035 + 0.965 * pow(1.0 - max(dot(n, -d), 0.0), 4.0), k = dot(rr, L); float2 wn = float2(dot(rr, normalize(cross(L, float3(0.0, 1.0, 0.1)))), k); float win = smoothstep(0.80, 0.82, k) * step(0.02, abs(wn.x)) * 1.0;
            if (abs(x.y) < 8.9) { col *= 1.0 - 0.38 * smoothstep(0.12, 0.85, fr); col += float3(0.85, 0.83, 0.77) * (win * 0.42 + 0.20 * fr); }
        }
    }
    return epOut(col);
}
