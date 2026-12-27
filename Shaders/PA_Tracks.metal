// 123. FIREWORKS - each note is a shell. It is fired early, climbs for as long as it has, and opens when the note is due. On
// black, in paper and one red, twice: once in the air and once in the river.
static float3 fwShells(float2 p, thread const Trk& k, float now, float px, float dim) {
    float3 sum = float3(0.0); int h = int(k.head(now).y);
    for (int i = h - 24; i < h + 9; i++) {
        float4 n = k.note(i); if (n.x < -9.0) continue; float a = now - n.x; int r = tkRole(n); float hs = hash11(float(i) * 1.37 + 0.5), big = r == 1 ? 0.0 : r == 2 ? 0.48 : r == 3 ? 0.12 : r == 4 ? 0.20 : r == 5 ? 0.34 : r == 6 ? 0.44 : 0.62; if (a > 2.6 || a < -1.15) continue;
        float2 c = float2((hs - 0.5) * 2.9 + 0.12 * (n.y - 3.5), r == 3 || r == 4 ? 0.05 + 0.25 * hash11(hs * 77.0) : -0.06 + clamp((n.z - 45.0) / 42.0, 0.0, 1.0) * 0.82); if (r == 1) c = float2(-1.45 + 0.42 * float(i % 8), -0.50); float3 ink = r > 6 || r == 0 ? RED * 3.4 : r == 6 ? float3(0.95, 0.90, 0.78) : float3(1.0, 0.98, 0.92);
        if (a < 0.0) {                                                                                   // climbing: decelerates to a stop exactly at the note
            if (r == 1 || r == 3) continue; float q = 1.0 + a / 1.15; float y0 = -0.56, y = y0 + (c.y - y0) * (1.0 - (1.0 - q) * (1.0 - q)); float x = c.x - 0.10 * (hs - 0.5) * (1.0 - q); float2 d = p - float2(x, y); float tail = d.y < 0.0 ? exp(d.y * 16.0) : 0.0; sum += float3(0.95, 0.88, 0.74) * dim * (0.55 * exp(-dot(d, d) / (px * px * 5.0 + 4e-6)) + 0.30 * tail * smoothstep(px * 1.6 + 0.0015, 0.0, abs(d.x + 0.002 * sin(d.y * 90.0 + now * 30.0)))); continue;
        }
        if (r == 1) { float2 d = p - c; float g = max(d.y, 0.0), w = 0.012 + 0.10 * g, fall = 0.34 * (1.0 - exp(-a * 5.0)); if (d.y > -0.02 && g < fall + 0.05) { float sp = vnoise2(float2(d.x / w * 3.0 + float(i), g * 24.0 - a * 26.0)); sum += float3(1.0, 0.95, 0.84) * dim * exp(-a * 3.4) * exp(-d.x * d.x / (w * w)) * smoothstep(fall + 0.04, fall - 0.10, g) * smoothstep(0.45, 0.85, sp) * 2.6; } continue; }
        float R = big * (0.85 + 0.3 * hash11(hs * 31.0)) * 0.72 * (1.0 - exp(-a * 3.1)); float2 d = p - c; d.y += 0.075 * a * a; float rr = length(d), life = exp(-a * (r == 3 ? 7.0 : r == 4 ? 3.2 : 1.55)); if (rr > R + 0.10) { sum += ink * dim * 0.05 * life * exp(-(rr - R) * 9.0); continue; }
        float an = atan2(d.x, d.y + 1e-6), N = r == 3 ? 9.0 : r == 4 ? 14.0 : r == 5 ? 11.0 : 26.0; sum += ink * dim * 0.10 * life * exp(-rr * 4.0);
        for (int q = 0; q < 3; q++) {                                                                    // three latitudes of the sphere
            float lat = q == 0 ? 1.0 : q == 1 ? 0.74 : 0.40, w = TAU / N, z = an + float(q) * 0.37 * w + hs * 6.0, id = floor(z / w), f = (z - (id + 0.5) * w), j = hash21(float2(id, float(i) * 3.0 + float(q))), L = R * lat * (0.84 + 0.22 * j), s1 = rr * f - (j - 0.5) * 0.25 * w * rr, len = L * (0.20 + 0.42 * exp(-a * 1.6)), wd = px * 1.1 + 0.0016 + 0.0022 * exp(-a * 3.0); float u1 = (L - rr) / max(len, 1e-3);
            float head = exp(-(s1 * s1 + (rr - L) * (rr - L)) / (wd * wd * 3.0)), trail = u1 > 0.0 && u1 < 1.0 ? (1.0 - u1) * (1.0 - u1) * exp(-s1 * s1 / (wd * wd)) : 0.0, tw = a > 1.0 ? 0.35 + 0.65 * step(0.5, hash21(float2(id + 40.0 * float(q), floor(now * 22.0) + float(i)))) : 1.0; sum += ink * dim * life * tw * (1.9 * head + 0.75 * trail);
        }
        sum += float3(1.0, 0.97, 0.90) * dim * 3.0 * exp(-a * 16.0) * exp(-rr * rr * 260.0);
    }
    return sum;
}
fragment float4 fs_fireworks(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res) * 1.02 - 0.12 * u.mouse; Trk k = trkOf(cw, ci, ce); float hz0 = -0.56, px = 1.6 / u.res.y; float2 p = uv; float wet = 0.0;
    if (p.y < hz0) { float dp = hz0 - p.y, w = dp * 22.0; wet = 1.0; p.y = hz0 + dp * 1.25; p.x += (vnoise2(float2(uv.x * 7.0 / (0.12 + dp), 3.0 / (0.03 + dp) + u.beat * 0.8)) - 0.5) * 0.11 * dp * 2.2; p.y += (vnoise2(float2(uv.x * 5.0 / (0.12 + dp) + 9.0, 5.0 / (0.03 + dp) - u.beat * 0.7)) - 0.5) * 0.24 * dp; (void)w; }
    float lvl = k.head(u.st).z, flash = 0.0; int h = int(k.head(u.st).y); for (int i = h - 6; i < h; i++) { float4 n = k.note(i); int r = tkRole(n); if (n.x > -9.0 && r != 3) flash += exp(-(u.st - n.x) * 4.0) * (r == 2 || r > 5 ? 1.0 : 0.45); } (void)lvl;
    float smoke = epFbm(p * float2(1.5, 2.4) + float2(0.06 * u.beat, 0.0)) * epFbm(p * 3.1 - 0.03 * u.beat + 5.0); float3 col = float3(0.0095, 0.0094, 0.0092) + float3(0.034, 0.033, 0.031) * exp(-(p.y - hz0) * 2.2) + float3(0.34, 0.32, 0.28) * flash * smoke * 0.20;
    col += fwShells(p, k, u.st, px * (1.0 + 2.0 * wet), 1.0);
    float sx = p.x * 13.0, id = floor(sx), hh = hash11(id * 3.7 + 2.0), top = hz0 + 0.035 + 0.115 * hh * hh + (hash11(id + 60.0) > 0.88 ? 0.07 * smoothstep(0.12, 0.06, abs(fract(sx) - 0.5)) : 0.0) + 0.012 * step(0.5, hash11(floor(sx * 3.0) + 9.0)); if (p.y < top) { float2 w = float2(fract(sx * 5.0), fract((p.y - hz0) * 90.0)); float lit = step(0.80, hash21(float2(floor(sx * 5.0), floor((p.y - hz0) * 90.0)))) * step(0.25, w.x) * step(0.35, w.y); col = float3(0.0075) + float3(0.055, 0.052, 0.046) * flash * 0.35 + lit * float3(0.30, 0.27, 0.21); }
    if (wet > 0.5) col = col * 0.72 + float3(0.018, 0.0175, 0.0165) * smoothstep(-0.70, -1.0, uv.y) + float3(0.004);
    float x = uv.x * 11.0, i1 = floor(x), hs = hash11(i1 * 1.9), dn = 1.0; float2 q = float2(x - i1 - 0.5 + 0.35 * (hs - 0.5), (uv.y + 1.05 - 0.02 * u.kick * hs) * 11.0) / 3.1; dn = clMan(float3(q, 0.0), 0.75 + 0.28 * hs); if (hs > 0.55) dn = min(dn, hzSeg(q, float2(0.08, 0.55), float2(0.26, 0.98 + 0.05 * u.snare)) - 0.035); col = mix(col, float3(0.0035) + float3(0.10, 0.096, 0.085) * flash * 0.12, smoothstep(2.0 * 11.0 / 3.1 / u.res.y, -2.0 * 11.0 / 3.1 / u.res.y, dn));
    return epOut(col);
}

// 124. STRIP CHART - the paper comes out from under the pens and runs to the horizon. What is on it is not a drawing of the
// sound: the trace at any distance is the wave that voice had when that piece of paper was under its pen.
fragment float4 fs_chart(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); int V = min(k.voices(), 10); float now = u.st, vel = 13.0, W = 40.0, lw = W / float(V);
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-14.0 + 0.7 * b, 13.0, -20.0) : cut < 1.5 ? float3(21.0 - 0.8 * b, 2.4, 20.0) : float3(-6.0 + 0.3 * b, 30.0, -8.0), ta = cut < 0.5 ? float3(1.0, 0.0, 12.0) : cut < 1.5 ? float3(-2.0, 2.2, -4.0) : float3(2.0, 0.0, 20.0);
    ro += float3(9.0 * u.mouse.x, 4.0 * max(u.mouse.y, -0.3), 0.0); float3 rd = camRay(uv, ro, ta, 0.0, 1.1), l = normalize(float3(-0.55, 0.62, -0.46)), sky = clSky(rd.y, 1.15), col = sky; float t = rd.y < -0.0005 ? -ro.y / rd.y : 1e5; float3 n = float3(0.0, 1.0, 0.0), base = float3(0.0); int what = t < 1e4 ? 1 : 0; float3 x = ro + rd * min(t, 1e4); float tip[10];
    for (int v = 0; v < V; v++) { float4 a = k.now(v, now); tip[v] = -0.5 * W + lw * (float(v) + 0.5) + lw * 0.95 * a.y * k.wave(v, now, now * vel * 0.115); }
    for (int v = 0; v < V; v++) {                                                                        // pens: a long arm from the bridge, a needle, ink
        float px0 = -0.5 * W + lw * (float(v) + 0.5); float3 A = float3(px0, 3.4, -12.0), E = float3(tip[v], 1.5, -0.4), T = float3(tip[v], 0.05, 0.0); float q = mrCap(ro, rd, A, E, 0.13); if (q < t) { t = q; float3 y = ro + rd * q, d = E - A; n = normalize(y - A - d * clamp(dot(y - A, d) / dot(d, d), 0.0, 1.0)); what = 2; base = v == V - 3 || (V < 6 && v == V - 1) ? RED * 1.3 : float3(0.30, 0.292, 0.275); }
        q = mrCap(ro, rd, E, T, 0.07); if (q < t) { t = q; float3 y = ro + rd * q; n = normalize(y - E - (T - E) * clamp(dot(y - E, T - E) / dot(T - E, T - E), 0.0, 1.0)); what = 2; base = INK * 2.0; }
        q = mrCap(ro, rd, A + float3(0.0, 0.0, 1.8), A + float3(0.0, 0.0, 3.4), 0.42); if (q < t) { t = q; float3 y = ro + rd * q - A; n = normalize(float3(y.x, y.y, 0.001)); what = 2; base = INK * 3.0; } }
    float3 m; float q = wkBox(ro, rd, float3(-23.0, 1.6, -14.2), float3(23.0, 4.6, -11.6), m); if (q < t) { t = q; n = m; what = 3; base = INK * 3.2; } for (int s = 0; s < 2; s++) { float X = s == 0 ? -23.6 : 22.2; q = wkBox(ro, rd, float3(X, 0.0, -15.0), float3(X + 1.4, 5.4, -10.8), m); if (q < t) { t = q; n = m; what = 3; base = INK * 2.6; } }
    if (what > 0) {
        x = ro + rd * t; float sh = 1.0;
        if (what == 1) {
            base = float3(0.055, 0.054, 0.051);
            if (abs(x.x) < 0.5 * W + 1.4 && x.z > -40.0) {
                base = PAPER * 0.80; float tp = now - x.z / vel, fz = max(t * 1.2 / u.res.y / max(-rd.y, 0.02), 0.004), fx = max(t * 1.2 / u.res.y, 0.004); float2 g = abs(fract(float2(x.x, x.z - now * vel) / 1.0 + 0.5) - 0.5), G = abs(fract(float2(x.x, x.z - now * vel) / 5.0 + 0.5) - 0.5) * 5.0; float fine = max(smoothstep(0.02 + fx, 0.02, g.x), smoothstep(0.02 + fz, 0.02, g.y)) * exp(-t * 0.035), bold = max(smoothstep(0.035 + fx, 0.03, G.x), smoothstep(0.035 + fz, 0.03, G.y)) * exp(-t * 0.012); base = mix(base, float3(0.50, 0.42, 0.37), 0.35 * fine + 0.45 * bold);
                float hole = length(float2(abs(x.x) - 0.5 * W - 0.75, (fract((x.z - now * vel) / 1.6) - 0.5) * 1.6)); base *= smoothstep(0.26, 0.34, hole) * 0.92 + 0.08;
                if (x.z > 0.0 && tp > 0.0) { float v0 = floor((x.x + 0.5 * W) / lw), ink = 0.0, redi = 0.0; for (int o = -1; o <= 1; o++) { float vv = v0 + float(o); if (vv < 0.0 || vv >= float(V)) continue; int v = int(vv); float c = -0.5 * W + lw * (vv + 0.5), lo = 1e4, hi = -1e4; for (int j = 0; j < 5; j++) { float z = x.z + fz * (float(j) - 2.0) * 0.5, tq = now - z / vel; if (tq < 0.0) continue; float f = c + lw * 0.95 * k.now(v, tq).y * k.wave(v, tq, tq * vel * 0.115); lo = min(lo, f); hi = max(hi, f); } float d = max(lo - x.x, x.x - hi), w = 0.060, a = smoothstep(w + fx, w - 0.02, d) * clamp(1.6 * (w * 2.0 + fx) / max(hi - lo, 0.05) + 0.30, 0.30, 1.0); if (v == V - 3 || (V < 6 && v == V - 1)) redi = max(redi, a); else ink = max(ink, a); } base = mix(base, INK * 1.5, ink); base = mix(base, RED * 1.15, redi); }
                for (int v = 0; v < V; v++) { float2 e = float2(x.x - tip[v], x.z); float3 A = float3(-0.5 * W + lw * (float(v) + 0.5), 3.4, -12.0); float2 s0 = A.xz - l.xz / l.y * A.y, s1 = float2(tip[v], -0.4) - l.xz / l.y * 1.5, s2 = float2(tip[v], 0.0); sh = min(sh, min(smoothstep(0.10, 0.24, hzSeg(x.xz, s0, s1)), smoothstep(0.05, 0.14, hzSeg(x.xz, s1, s2)))); (void)e; }
                if (x.z < -11.0 + 2.6 && x.z > -14.0) sh *= 0.35;
            }
        }
        col = clLit(base, n, l, sh, 1.0, 0.95) + (what > 1 ? float3(0.20) * pow(max(dot(n, normalize(l - rd)), 0.0), 26.0) : float3(0.0)); col = mix(sky, col, exp(-pow(t * 0.0088, 2.2)));
    }
    for (int i = 0; i < 7; i++) { float z0 = 6.0 + 13.0 * float(i) , sd = i % 2 == 0 ? -1.0 : 1.0; float3 c = float3(sd * (0.5 * W + 3.2), 0.0, z0 + 1.5 * sin(now * 0.3 + float(i))), o = c - ro; float z = dot(o, rd); float3 y = ro + rd * z - c; float dx = dot(y, normalize(cross(rd, float3(0.0, 1.0, 0.0)))), px = 0.0013 * z; if (z > 0.0 && z < t + 0.8) col = mix(col, INK, smoothstep(px, -px, clMan(float3(dx, y.y, 0.0), 1.8))); }
    return epOut(col);
}

// 125. LIFTS - a building cut open. Each voice is a lift and each note a floor; it leaves in time to be there when the note is.
// The rooms are really behind the front: every ray goes in and finds its own back wall.
fragment float4 fs_lifts(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); int V = min(k.voices(), 12); float now = u.st, FL = 3.2, SW = 9.0, WD = SW * float(V), HT = FL * 42.0, x0 = -0.5 * WD; float lift[12], arr[12], mid = 0.0, wsum = 0.01;
    for (int i = 0; i < 12; i++) { int v = i < V ? i : 0; float4 a = k.now(v, now), f = k.next(v, now); float A = clamp(f.z - 43.0, 0.0, 41.0), B = f.y > 0.5 ? clamp(f.y - 43.0, 0.0, 41.0) : A; if (f.z < 0.5) A = B; float go = min(0.45, 0.75 * (a.w + f.x)), q = f.x < go ? 1.0 - f.x / max(go, 0.02) : 0.0; q = q * q * (3.0 - 2.0 * q); lift[i] = mix(A, B, q); arr[i] = f.z > 0.5 ? exp(-a.w * 3.5) : 0.0; if (i < V) { mid += lift[i]; wsum += 1.0; } }
    mid /= wsum; float cut = gmod(floor(u.beat / 16.0), 4.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-24.0 + 2.0 * b, 40.0, -38.0) : cut < 1.5 ? float3(34.0, 5.0, -44.0) : cut < 2.5 ? float3(-24.0 + 1.6 * b, 26.0 + 0.6 * b, -27.0) : float3(-34.0, 88.0 - 1.6 * b, -36.0), ta = cut < 0.5 ? float3(-16.0 + 2.0 * b, 46.0, 0.0) : cut < 1.5 ? float3(-2.0, 52.0, 0.0) : cut < 2.5 ? float3(-14.0 + 1.6 * b, 36.0, 0.0) : float3(2.0, 62.0 - 1.0 * b, 0.0);
    ro += float3(18.0 * u.mouse.x, 14.0 * max(u.mouse.y, -0.3), 0.0); ro.y = max(ro.y, 1.5); float3 rd = camRay(uv, ro, ta, 0.0, 1.1), l = normalize(float3(-0.55, 0.58, -0.60)), sky = clSky(rd.y, 0.85), col = sky, n; float t = wkBox(ro, rd, float3(x0 - 1.2, 0.0, 0.0), float3(-x0 + 1.2, HT + 1.2, 26.0), n);
    if (t > 1e4) { if (rd.y < -0.001) { t = -ro.y / rd.y; float3 x = ro + rd * t; float sh = 1.0; float3 e; if (wkBox(x + float3(0.0, 0.01, 0.0), l, float3(x0, 0.0, 0.0), float3(-x0, HT, 26.0), e) < 1e4) sh = 0.0; float2 g = abs(fract(x.xz / 4.0) - 0.5); float3 base = float3(0.26, 0.253, 0.235) * (1.0 - 0.3 * smoothstep(0.48, 0.495, max(g.x, g.y))); col = mix(sky, clLit(base, float3(0.0, 1.0, 0.0), l, sh, 1.0, 0.9), exp(-pow(t * 0.006, 2.0))); } }
    else {
        float3 x = ro + rd * t; float3 wall = float3(0.42, 0.41, 0.38); if (n.z > -0.5) { col = clLit(wall * (0.9 + 0.1 * step(0.5, fract(x.y / FL))), n, l, 1.0, 1.0, 0.95); if (n.y < 0.5) { float2 w = abs(fract(float2(x.z / 3.2, x.y / FL)) - 0.5); if (w.x < 0.28 && w.y < 0.26) col *= 0.18; } }
        else {
            float g = (x.x - x0) / SW, v = floor(g), f = (g - v) * SW, fy = floor(x.y / FL), y = x.y - fy * FL; bool out1 = v < 0.0 || v >= float(V) || fy > 41.0; bool shaft = f < 3.4; float a0 = shaft ? 0.22 : 3.62, a1 = shaft ? 3.18 : SW - 0.22; float jamb = min(f - a0, a1 - f), sl = shaft ? 1.0 : min(y - 0.16, FL - 0.16 - y);
            if (out1 || jamb < 0.0 || sl < 0.0) col = clLit(wall * (out1 ? 1.0 : 0.95), n, l, 1.0, 1.0, 0.92);
            else {                                                                                       // inside
                float D = shaft ? 3.0 : 4.6; int vi = int(clamp(v, 0.0, float(V) - 1.0)); float3 p = float3(f, y, 0.0), iv = 1.0 / (rd + float3(1e-6)); float tx = ((rd.x > 0.0 ? a1 : a0) - p.x) * iv.x, tz = D * iv.z, ty = shaft ? 1e5 : ((rd.y > 0.0 ? FL - 0.16 : 0.16) - p.y) * iv.y, ti = min(tx, min(ty, tz)); float3 q = p + rd * ti, m = ti == tx ? float3(-sign(rd.x), 0.0, 0.0) : ti == ty ? float3(0.0, -sign(rd.y), 0.0) : float3(0.0, 0.0, -1.0);
                float here = floor(lift[vi] + 0.5), on = !shaft && here == fy ? arr[vi] : 0.0, h = hash21(float2(v * 3.0 + 1.0, fy)), amb = shaft ? 0.10 : h > 0.72 ? 0.75 : 0.13; float3 base = shaft ? float3(0.10, 0.098, 0.092) : ti == tz ? PAPER * (h < 0.4 ? 0.55 : 0.75) : PAPER * 0.6; float dep = q.z / D;
                float3 c = base * (amb * (1.0 - 0.45 * dep) + 2.4 * on) ; float sun = max(dot(m, l), 0.0); float3 s0 = q - l * (q.z / l.z); if (s0.x > a0 && s0.x < a1 && s0.y > 0.16 && s0.y < FL - 0.16 && !shaft) c += base * 1.7 * sun; (void)hist;
                if (shaft) {                                                                             // the car, its rope, and who is in it
                    float cy = lift[vi] * FL; float3 P = float3(f, x.y, 0.0), e; float tc = wkBox(P - float3(0.0, 0.0, 0.01), rd, float3(0.36, cy + 0.12, 0.35), float3(3.04, cy + 2.9, 2.7), e); if (tc < ti) { float3 y1 = P + rd * tc; float2 w = float2(y1.x - 1.7, y1.y - cy); bool tune = v == 3.0 || v == 5.0 || (V < 6 && vi == V - 1); if (e.z < -0.5 && abs(w.x) < 1.10 && w.y > 0.30 && w.y < 2.55) { c = float3(0.95, 0.90, 0.78) * (0.55 + 0.9 * arr[vi]); for (int j = 0; j < 3; j++) { if (hash11(v * 5.0 + float(j)) < 0.35) continue; c = mix(c, INK, smoothstep(0.03, -0.03, clMan(float3(w.x + 0.6 - 0.6 * float(j), w.y - 0.30, 0.0), 1.65))); } } else c = clLit(tune ? RED * 1.2 : PAPER * 0.45, e, l, e.z < -0.5 ? 0.8 : 0.2, 0.7, 0.8); }
                    else { float r = (1.5 - 0.0) / max(rd.z, 1e-3); float3 y2 = P + rd * r; if (r < ti && y2.y > cy + 2.9 && min(abs(y2.x - 1.5), abs(y2.x - 1.9)) < 0.03 + 0.0009 * t) c = INK * 2.0; } }
                else { float r = 2.4 / max(rd.z, 1e-3); float3 y2 = p + rd * r; if (r < ti && h > 0.45) { float w = a0 + 1.0 + 3.0 * hash11(h * 37.0); float md = clMan(float3(y2.x - w, y2.y - 0.16, 0.0), 1.65); c = mix(c, on > 0.3 && h > 0.8 ? RED : INK * 1.3, smoothstep(0.02 + 0.0008 * t, -0.02, md)); } }
                col = c;
            }
        }
        col = mix(sky, col, exp(-pow(t * 0.0058, 2.4)));
    }
    return epOut(col);
}

// 126. STILL WATER - a cistern under a city. Each note is a drop; its ring goes on after the voice has gone on to something
// else, and they all cross. The columns are in it twice.
struct CisternScene {
    float map(float3 p) const {
        float2 c = float2(9.0, 9.0), q = p.xz - c * floor(p.xz / c) - 0.5 * c; float r = length(q), y = p.y; float col1 = max(r - 0.78 - 0.05 * cos(atan2(q.x, q.y) * 12.0), y - 8.2); col1 = min(col1, max(max(abs(q.x), abs(q.y)) - 1.25, abs(y - 0.35) - 0.75)); float cap = mix(0.9, 1.65, clamp((y - 7.4) / 1.4, 0.0, 1.0)); col1 = min(col1, max(max(abs(q.x), abs(q.y)) - cap, abs(y - 8.1) - 0.7) * 0.85); col1 = min(col1, max(max(abs(q.x), abs(q.y)) - 1.75, abs(y - 9.05) - 0.28));
        float2 h = 0.5 * c - abs(q); float arch = max(length(float2(h.x - 0.0, max(y - 9.2, 0.0))) , 0.0), ax = min(max(abs(q.y) - 1.15, 3.25 - length(float2(h.x, max(y - 9.3, 0.0)))), max(abs(q.x) - 1.15, 3.25 - length(float2(h.y, max(y - 9.3, 0.0))))); (void)arch; if (y > 9.2) col1 = min(col1, ax * 0.9); float v = 5.3 - length(float2(min(h.x, h.y), max(y - 9.3, 0.0))); return min(col1, max(v, 0.0) + max(12.6 - y, 0.0) * 0.6);
    }
};
fragment float4 fs_cistern(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); CisternScene s; float now = u.st, cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); int h = int(k.head(now).y); float3 ro = cut < 0.5 ? float3(0.0, 2.6, -20.0 + 0.35 * b) : cut < 1.5 ? float3(9.0 - 0.2 * b, 6.6, -9.0) : float3(-18.0 + 0.15 * b, 1.3, -18.0), ta = cut < 0.5 ? float3(0.0, 3.4, 10.0) : cut < 1.5 ? float3(1.0, -1.0, 9.0) : float3(4.0, 3.2, 16.0);
    ro.xy += float2(3.0 * u.mouse.x, 1.5 * max(u.mouse.y, -0.5)); float3 rd = camRay(uv, ro, ta, 0.0, 1.0), fog = float3(0.016, 0.0158, 0.0152), col = fog, R = rd, X = ro; float mul = 1.0, far = 0.0, t = hzMarch(s, ro, rd, 0.05, 110.0, 74, 0.92), tw = rd.y < -0.0005 ? -ro.y / rd.y : 1e5; bool wet = tw < 1e4 && (t < 0.0 || t > tw), seen = t > 0.0 && !wet; float ring = 0.0; float3 rip = float3(0.0, 1.0, 0.0);
    if (wet) {
        X = ro + rd * tw; far = tw; float2 g = float2(0.0); for (int i = h - 22; i < h; i++) { float4 n = k.note(i); if (n.x < -9.0) continue; int r = tkRole(n); float a = now - n.x, amp = r == 3 || r == 4 ? 0.25 : r == 1 ? 1.5 : r == 5 ? 1.2 : 0.85; float2 c = float2((hash11(n.y * 7.0 + 1.0) - 0.5) * 16.0 + (n.z - 64.0) * 0.32, 4.5 + 13.0 * hash11(n.y * 3.0 + 0.3 + floor(n.z) * 0.71)); float2 d = X.xz - c; float L = max(length(d), 0.05), kn = 5.5 - 0.035 * (90.0 - n.z) * 1.0, front = 3.4 * a, z = L - front, en = exp(-z * z * 0.55) * exp(-a * 0.55) * amp / (1.0 + 0.22 * L) * smoothstep(0.0, 0.05, a); g += d / L * en * cos(kn * z) * kn * 0.075; ring += en * max(cos(kn * z), 0.0); }
        g += 0.006 * float2(vnoise2(X.xz * 1.7 + u.beat * 0.1) - 0.5, vnoise2(X.zx * 1.7 - u.beat * 0.1) - 0.5); float soft = 1.0 / (1.0 + 0.0009 * tw * tw); rip = normalize(float3(-g.x * soft, 1.0, -g.y * soft)); R = reflect(rd, rip); R.y = abs(R.y) + 0.002; mul = 0.05 + 0.95 * pow(1.0 - max(dot(rip, -rd), 0.0), 3.5); float t2 = hzMarch(s, X + float3(0.0, 0.02, 0.0), R, 0.05, 90.0, 54, 0.95); seen = t2 > 0.0; if (seen) { X += R * t2; far += t2; }
    }
    if (!wet && seen) { X = ro + rd * t; far = t; }
    if (seen) {
        float3 n = hzNormal(s, X, 0.012), acc = float3(0.0); float ao = wet ? 0.85 : hzOcc(s, X, n, 0.7); float3 base = float3(0.44, 0.43, 0.395) * (0.72 + 0.45 * vnoise(X * float3(1.3, 2.2, 1.3))); base *= 1.0 - 0.45 * smoothstep(1.5, 0.2, X.y); if (X.y > 9.4) { float2 g = abs(fract(float2(X.x + X.z, X.y * 2.0) * 0.9) - 0.5); base *= 0.82 * (1.0 - 0.35 * smoothstep(0.45, 0.48, max(g.x, g.y))); }
        for (int j = 0; j < 3; j++) { float3 lp = j == 0 ? float3(4.5 * 0.0, 5.6, 9.0) : j == 1 ? float3(-18.0, 4.8, 27.0) : float3(18.0, 4.8, 18.0), d = lp - X; float d2 = dot(d, d); d /= sqrt(d2); float sh = wet ? 1.0 : hzShadow(s, X + n * 0.05, d, 0.1, sqrt(d2) - 0.2, 12, 10.0); acc += float3(58.0, 55.5, 49.0) * max(dot(n, d), 0.0) * sh / (5.0 + d2); }
        float ca = X.y < 9.0 || n.y < 0.0 ? smoothstep(0.35, 1.0, vnoise(float3(X.xz * 0.9 + X.y * 0.4, now * 0.8))) * (0.25 + 1.2 * u.lead) * exp(-X.y * 0.10) : 0.0; col = base * (acc + 0.10 * ao + 0.16 * ca); col = mix(fog, col, exp(-pow(far * 0.0215, 1.7)));
    }
    for (int j = 0; j < 3; j++) { float3 lp = j == 0 ? float3(0.0, 5.6, 9.0) : j == 1 ? float3(-18.0, 4.8, 27.0) : float3(18.0, 4.8, 18.0); float3 o0 = wet ? ro + rd * tw : ro; float3 o = lp - o0; float q = dot(o, R), g = length(o - R * q), tl = wet ? length(X - o0) : t < 0.0 ? 1e5 : t; if (q > 0.0 && q < tl + 0.3) col += float3(1.0, 0.95, 0.82) * (3.0 * smoothstep(0.24, 0.18, g) + 0.09 / (0.12 + g * g)) * 0.5; }
    if (wet) { col = float3(0.0035) + col * mul; col += float3(0.17, 0.165, 0.15) * ring * exp(-tw * 0.05); }
    for (int i = h; i < h + 6; i++) { float4 n = k.note(i); float w = n.x - now; if (n.x < -9.0 || w > 0.75) continue; float2 c = float2((hash11(n.y * 7.0 + 1.0) - 0.5) * 16.0 + (n.z - 64.0) * 0.32, 4.5 + 13.0 * hash11(n.y * 3.0 + 0.3 + floor(n.z) * 0.71)); float3 p = float3(c.x, 11.0 * (1.0 - pow(1.0 - w / 0.75, 2.0)), c.y), o = p - ro; float z = dot(o, rd); if (z < 0.0 || (z > t && t > 0.0)) continue; float3 q = ro + rd * z - p; float px = 0.0012 * z, g = hzSeg(float2(length(q.xz), q.y), float2(0.0), float2(0.0, 0.5)) - 0.05; col = mix(col, tkRole(n) > 6 ? RED * 3.0 : float3(0.9, 0.87, 0.79), smoothstep(px, -px, g)); }
    return epOut(col);
}

// 127. TYPEWRITER - every note is a key. The bar is on its way up before the note and hits the paper on it; the sheet is what
// has been played so far, in words.
constant uchar kTyped[] = "every note in this file is one    letter on this page. nobody wrote the page by hand. the kick drum   has a letter and so has the hat,  the bass presses hard, and only   the tune is allowed to use the    red half of the ribbon. there is  no undo. when the song is over    the sheet is full, a small bell   rings, the carriage goes home,    and somebody begins again at the  top.                              ";
struct BarScene {
    float swing[7], lane[7];
    float bar(float3 p, float a, float up) const {                                 // a bar lies back in the basket and swings up to the same point of the paper
        float2 d = float2(sin(a), cos(a)); float3 pv = float3(7.5 * d.x, -8.8, -3.0 - 7.5 * d.y), hit1 = float3(0.0, 0.0, -0.42), rest = float3(16.0 * d.x, -8.2, -3.0 - 16.0 * d.y); float3 e = mix(rest, hit1, up); e.y += 5.0 * up * (1.0 - up); e.z -= 7.0 * up * (1.0 - up); float r = ffCone(p, pv, e, 0.20, 0.15); float3 q = p - e; return min(r, hzBox(q, float3(0.50, 0.62, 0.34), 0.08));
    }
    float map(float3 p) const { float d = 1e3; float bx = max(max(abs(p.x) - 18.0, p.y - 6.0), max(p.z - 0.6, -p.z - 20.0)); if (bx > 1.5) d = bx; else { for (int i = 0; i < 7; i++) if (swing[i] > 0.001) d = min(d, bar(p, lane[i], swing[i])); float2 v = float2(p.x, -(p.z + 3.0)); float a = atan2(v.x, v.y), w = 0.0785, k = clamp(floor(a / w + 0.5), -17.0, 17.0); d = min(d, bar(p, k * w, 0.0)); d = min(d, hzBox(float3(p.x, p.y + 2.05, p.z + 0.28), float3(7.0, 0.55, 0.05), 0.02)); }
        float r = length(float2(p.y + 6.6, p.z - 3.9)); d = min(d, max(r - 3.55, abs(p.x) - 34.0)); d = min(d, max(length(float2(p.y - 4.0, p.z + 0.30)) - 0.20, abs(p.x) - 25.0)); return min(d, max(p.y + 11.2, p.z - 9.0)); }
};
fragment float4 fs_typewriter(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); float now = u.st; int h = int(k.head(now).y); BarScene s; for (int i = 0; i < 7; i++) { float4 n = k.note(h - 3 + i); float w = n.x - now; s.swing[i] = n.x < -9.0 ? 0.0 : w > 0.0 ? pow(clamp(1.0 - w / 0.12, 0.0, 1.0), 2.0) : 1.0 - smoothstep(0.0, 0.14, -w); s.lane[i] = (hash11(float(h - 3 + i) * 1.7 + 0.3) - 0.5) * 2.5; }
    float NC = 34.0, CW = 1.44, LH = 2.7, nk = max(float(h) - 1.0, 0.0), cx = nk - NC * floor(nk / NC), ln = floor(nk / NC), e = exp(-max(now - k.note(h - 1).x, 0.0) * 30.0); float nl = ln + 1.0; float back = cx < 1.0 && ln > 0.0 ? smoothstep(0.0, 0.16, now - k.note(h - 1).x) : 1.0, sx = -(cx + 0.5 - 0.5 * NC) * CW + 0.0; sx = mix(sx - (NC - 1.0) * CW, sx, back) + CW * e * 0.6; float ly = mix(ln - 1.0, ln, back) * LH; (void)nl;     // the sheet moves, the type does not
    float cut = gmod(floor(u.beat / 16.0), 3.0), b = gmod(u.beat, 16.0); float3 ro = cut < 0.5 ? float3(-7.0 + 0.4 * b, 5.0, -27.0) : cut < 1.5 ? float3(13.0, 1.6, -13.0 + 0.1 * b) : float3(-3.0 + 0.3 * b, 24.0, -33.0), ta = cut < 0.5 ? float3(0.0, 2.6, 0.0) : cut < 1.5 ? float3(-2.0, 1.4, 0.0) : float3(0.0, 7.0, 0.0); ro += float3(8.0 * u.mouse.x, 5.0 * u.mouse.y, 0.0); ro.y += 0.05 * e;
    float3 rd = camRay(uv, ro, ta, 0.0, 1.15), l = normalize(float3(-0.58, 0.62, -0.62)), sky = clSky(rd.y, 0.55), col = sky; float t = hzMarch(s, ro, rd, 0.2, 110.0, 84, 0.94), tp = rd.z > 0.0 ? -ro.z / rd.z : 1e5; float3 x = ro + rd * tp; bool sheet = tp < 1e4 && (t < 0.0 || tp < t) && abs(x.x - sx) < 0.5 * NC * CW + 4.0 && x.y > -4.4 && x.y < 46.0;
    if (sheet) {
        float px = tp * 1.1 / u.res.y; float3 base = PAPER * 0.92 * (0.96 + 0.05 * epFbm(x.xy * 1.4 + float2(-sx, ly))); float2 q = float2((x.x - sx) / CW + 0.5 * NC, (ly - x.y + 0.95) / LH); float c = floor(q.x), r = floor(q.y); float id = r * NC + c; if (c >= 0.0 && c < NC && r >= 0.0 && id <= nk && nk > 0.0 - 0.5) { uint ch = uint(kTyped[int(gmod(id, 408.0))]); if (ch > 96u && ch < 123u) ch -= 32u; float4 n = k.note(int(id)); float2 g = float2((q.x - c) * 6.4 - 0.4, (q.y - r) * 11.5 - 1.2 + 0.5 * (hash11(id * 1.3) - 0.5)); float ink = 0.0; for (int j = 0; j < 4; j++) { float2 o = g + (float2(float(j & 1), float(j >> 1)) - 0.5) * min(px * 5.0, 0.6); if (o.x >= 0.0 && o.x < 6.0 && o.y >= 0.0 && o.y < 8.0) ink += 0.25 * glyphBit(ch, o); } ink *= 0.80 + 0.2 * hash21(floor(g * 5.0) + id); base = mix(base, tkRole(n) > 6 ? RED * 1.05 : INK * 1.6, ink * 0.94); }
        float3 X = x + float3(0.0, 0.0, -0.04); float sh = hzShadow(s, X, l, 0.06, 18.0, 16, 9.0); col = clLit(base, float3(0.0, 0.0, -1.0), l, sh, 1.0, 0.92); if (abs(x.x - sx) > 0.5 * NC * CW + 3.9) col *= 0.6; col = mix(sky, col, exp(-pow(tp * 0.0105, 2.4)));
    } else if (t > 0.0) {
        x = ro + rd * t; float3 n = hzNormal(s, x, 0.012); float sh = hzShadow(s, x + n * 0.04, l, 0.08, 16.0, 12, 12.0), ao = hzOcc(s, x, n, 0.5); bool rib = abs(x.y + 2.05) < 0.57 && x.z > -0.40 && x.z < -0.15 && abs(x.x) < 7.05, roll = length(float2(x.y + 6.6, x.z - 3.9)) < 3.6 && x.z > 0.2; float3 base = rib ? (x.y < -2.05 ? RED * 1.2 : INK * 1.8) : roll ? INK * 2.2 : x.y < -11.1 ? INK * 2.6 : float3(0.36, 0.35, 0.33); col = clLit(base, n, l, sh, ao, 0.95) + (rib || roll ? 0.02 : 0.5) * float3(0.6, 0.59, 0.55) * pow(max(dot(n, normalize(l - rd)), 0.0), 26.0) * sh; col = mix(sky, col, exp(-pow(t * 0.0120, 2.2)));
    }
    return epOut(col);
}
