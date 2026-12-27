// 144-153: ten rooms of one Berlin night. Each plays a ten-voice XM: 0 kick, 1 clap, 2 hats, 3 rumble, 4 stab, 5 sequence,
// 6 its echo, 7 drone, 8 ghost drum, 9 ride. The picture reads when each voice last struck and how often it has.
struct Bl {
    float kage, cage, hage, bage, sage, qage;      // seconds since kick, clap, hat, rumble, stab, sequence
    float kn, cn, sn, qn, qnote, per;              // strikes so far, the sequence's note, seconds per beat
    float k, c, h, s;                              // envelopes
};
static Bl blOf(thread const Trk& t, float now) {
    Bl b; float4 n0 = t.now(0, now), n1 = t.now(1, now), n5 = t.now(5, now);
    b.kage = n0.w; b.cage = n1.w; b.hage = t.now(2, now).w; b.bage = t.now(3, now).w; b.sage = t.now(4, now).w; b.qage = n5.w;
    b.kn = t.next(0, now).w; b.cn = t.next(1, now).w; b.sn = t.next(4, now).w; b.qn = t.next(5, now).w; b.qnote = t.next(5, now).z;
    b.per = 60.0 / max(t.head(now).w, 60.0);
    b.k = exp(-b.kage * 9.0); b.c = exp(-b.cage * 10.0); b.h = exp(-b.hage * 25.0); b.s = exp(-b.sage * 5.0); return b;
}
static float blLine(float x, float w, float px) { return 1.0 - smoothstep(w, w + px, abs(x)); }
static float3 blFog(float3 c, float3 fog, float t, float d) { return mix(fog, c, exp(-t * d)); }

// 144. TURBINE HALL - columns to the horizon and one lamp that jumps a bay on every kick. Its shadows are exact.
static float blHall(float3 ro, float3 rd, float tmax, thread float3& n) {       // walk the grid of columns, 8 apart
    float2 cell = floor(ro.xz / 8.0), st = sign(rd.xz), inv = 1.0 / max(abs(rd.xz), float2(1e-5));
    float2 side = float2(rd.x > 0.0 ? (cell.x + 1.0) * 8.0 - ro.x : ro.x - cell.x * 8.0, rd.z > 0.0 ? (cell.y + 1.0) * 8.0 - ro.z : ro.z - cell.y * 8.0) * inv;
    for (int i = 0; i < 16; i++) {
        float3 c = float3(cell.x * 8.0 + 4.0, 0.0, cell.y * 8.0 + 4.0), m;
        if (abs(c.x) > 5.0) { float t = wkBox(ro, rd, c - float3(0.9, 0.0, 0.9), c + float3(0.9, 14.0, 0.9), m); if (t < tmax) { n = m; return t; } }
        float t = wkBox(ro, rd, float3(c.x - 4.0, 11.0, c.z - 0.6), float3(c.x + 4.0, 12.4, c.z + 0.6), m); if (t < tmax) { n = m; return t; }
        if (side.x < side.y) { if (side.x > tmax) break; side.x += 8.0 * inv.x; cell.x += st.x; } else { if (side.y > tmax) break; side.y += 8.0 * inv.y; cell.y += st.y; }
    }
    return 1e5;
}
fragment float4 fs_bl_halle(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st);
    float cut = gmod(floor(u.beat / 16.0), 3.0), z = u.beat * 3.0;
    float3 ro = cut < 0.5 ? float3(0.6, 2.2, z) : cut < 1.5 ? float3(-2.5, 8.5, z) : float3(2.0, 0.9, z), ta = ro + (cut < 0.5 ? float3(-0.1, 0.1, 1.0) : cut < 1.5 ? float3(0.35, -0.32, 1.0) : float3(-0.15, 0.42, 1.0));
    float3 rd = camRay(uv, ro, ta, 0.04 * sin(u.beat * 0.25), 1.25), n = float3(0.0, 1.0, 0.0);
    float t = rd.y < 0.0 ? -ro.y / rd.y : (13.0 - ro.y) / max(rd.y, 1e-4); float3 pn = float3(0.0, rd.y < 0.0 ? 1.0 : -1.0, 0.0); float tb = blHall(ro, rd, min(t, 130.0), n); if (tb < t) t = tb; else n = pn;
    float3 x = ro + rd * t; float kb = gmod(b.kn, 4.0);
    float3 lamp = float3(gmod(b.kn, 2.0) < 1.0 ? -3.2 : 3.2, 9.6, floor(ro.z / 8.0) * 8.0 + 16.0 + 8.0 * kb);
    float3 lv = lamp - x; float ld = length(lv); float3 l = lv / ld; float3 sn; float lit = max(dot(n, l), 0.0) * (blHall(x + n * 0.03, l, ld, sn) < ld ? 0.0 : 1.0);
    float3 base = x.y < 0.05 ? float3(0.10, 0.097, 0.09) * (1.0 - 0.5 * blLine(fract(x.x / 2.0) - 0.5, 0.01, 0.01)) : PAPER * 0.42;
    base *= 0.78 + 0.34 * vnoise2(x.xz * 0.9 + x.y * 0.7);
    if (x.y < 0.05 && abs(abs(x.x) - 4.2) < 0.18) base = RED * (0.4 + 2.0 * step(0.5, fract(x.z / 4.0 - u.beat)));
    float3 col = base * (0.10 + lit * (1.2 + 6.0 * exp(-b.kage * 4.0)) * 90.0 / (30.0 + ld * ld));
    col = blFog(col, INK * 2.0, t, 0.018);
    float3 oc = lamp - ro; float tc = dot(oc, rd); float dl = length(oc - rd * tc); if (tc > 0.0 && tc < t) col += PAPER * (smoothstep(0.34, 0.24, dl) * 3.0 + 0.05 * exp(-b.kage * 4.0) / (0.2 + dl * dl * 0.3));
    return epOut(col);
}

// 145. UNTERGRUND - the tiled tunnel. Every kick is a lurch, every clap turns a ring of tiles.
fragment float4 fs_bl_tunnel(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st);
    float z = b.kn * 5.0 + 5.0 * (1.0 - exp(-b.kage * 7.0));
    float3 ro = float3(0.8 * sin(u.beat * 0.2), 0.2 * sin(u.beat * 0.33) - 0.3, z), rd = camRay(uv, ro, ro + float3(0.12 * sin(u.beat * 0.13), 0.0, 1.0), 0.18 * sin(u.beat * TAU / 32.0) + 0.05 * b.k, 0.95);
    float A = dot(rd.xy, rd.xy), B = dot(ro.xy, rd.xy), C = dot(ro.xy, ro.xy) - 17.0, t = (-B + sqrt(max(B * B - A * C, 0.0))) / max(A, 1e-5);
    bool floorHit = false; if (rd.y < 0.0) { float tf = (-2.5 - ro.y) / rd.y; if (tf < t) { t = tf; floorHit = true; } }
    float3 x = ro + rd * t; float a = atan2(x.x, x.y), px = 0.003 * t + 0.004; float3 col; float bay = floor(x.z / 12.0), inBay = x.z - bay * 12.0;
    float lamp = exp(-abs(inBay - 6.0) * 0.55) * (0.35 + 1.8 * exp(-gmod(b.kage * 30.0 + bay * 12.0 - z, 48.0) * 0.12) * step(b.kage, 0.5));
    if (floorHit) {
        col = float3(0.035, 0.034, 0.032) * (0.6 + 0.8 * vnoise2(x.xz * 2.5));
        float rail = blLine(abs(x.x) - 0.95, 0.05, px * 0.5), tie = step(fract(x.z * 0.9), 0.35) * step(abs(x.x), 1.5);
        col = mix(col, float3(0.09, 0.075, 0.06), tie); col = mix(col, PAPER * (0.3 + 1.6 * lamp), rail);
    } else {
        float2 q = float2(a * 4.1 / 0.55, x.z / 0.55), id = floor(q), f = abs(fract(q) - 0.5); float mortar = smoothstep(0.45 - px, 0.49, max(f.x, f.y));
        float ring = floor(x.z / 2.2), turned = step(0.78, hash11(ring * 3.7 + b.cn * 1.3)) * exp(-b.cage * 3.0);
        col = PAPER * (0.34 + 0.22 * hash21(id)); if (abs(abs(a) - 1.57) < 0.16) col = RED * (0.8 + 1.6 * turned); else col = mix(col, RED * 1.6, turned);
        col *= (1.0 - 0.8 * mortar) * (0.12 + 1.5 * lamp);
        if (abs(a) < 0.12) col = PAPER * (0.25 + 3.0 * lamp);
    }
    col = blFog(col, INK, t, 0.026);
    float away = 1.0 - fract(u.beat / 16.0); float3 tr = float3(-1.6, -0.9, z + 140.0 * away * away + 1.0);      // the train that never arrives
    for (int i = 0; i < 2; i++) { float3 o = tr + float3(float(i) * 1.1, 0.0, 0.0) - ro; float tc = dot(o, rd); float d = length(o - rd * tc); if (tc > 0.0 && tc < t) col += PAPER * (smoothstep(0.2, 0.1, d) * 2.5 + 0.03 / (0.08 + d * d)); }
    return epOut(col);
}

// 146. PLATTENBAU - the block is the drum machine: sixteen windows wide for a bar, one floor to a voice.
fragment float4 fs_bl_block(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st); float row = k.head(u.st).x, step16 = floor(gmod(row, 16.0));
    float cut = gmod(floor(u.beat / 8.0), 4.0), zoom = cut < 0.5 ? 6.0 : cut < 1.5 ? 4.3 : cut < 2.5 ? 7.4 : 5.0;
    float2 pan = cut < 1.5 ? float2(sin(u.beat * 0.11) * 2.0, 0.3) : float2(-2.0 + gmod(u.beat, 8.0) * 0.5, cut < 2.5 ? 0.0 : -1.2);
    float2 p = uv * zoom * (1.0 - 0.035 * b.k) + pan; p.x += 0.06 * p.y * sin(u.beat * 0.07);
    float3 col = mix(PAPER * 0.06, INK * 2.0, clamp(uv.y + 0.3, 0.0, 1.0)); float px = zoom * 2.0 / u.res.y;
    { float2 q = p * 1.9 + float2(pan.x * 0.9, 1.0), id = floor(q); if (q.y < 5.0 + 3.0 * hash11(floor(q.x / 5.0))) { col = INK * 3.0; float2 f = abs(fract(q) - 0.5); if (max(f.x, f.y * 1.2) < 0.22 && hash21(id + floor(u.beat / 4.0)) > 0.93) col = PAPER * 0.14; } }
    float2 g = float2(p.x + 8.0, p.y + 5.0); float floorN = floor(g.y), colN = floor(g.x);
    if (colN >= 0.0 && colN < 16.0 && floorN < 10.0 && g.y > -3.0) {
        float2 f = fract(g) - 0.5; float panel = max(abs(f.x), abs(f.y));
        col = PAPER * (0.16 + 0.05 * hash21(float2(colN, floorN) * 3.1)) * (0.8 + 0.35 * vnoise2(p * 6.0)) * (1.0 - 0.6 * blLine(panel - 0.5, 0.02, px)) * (0.7 + 0.9 * exp(-length(p - float2(step16 - 7.5, 6.0)) * 0.22));
        float win = max(abs(f.x) - 0.32, abs(f.y - 0.05) - 0.28);
        if (win < 0.0 && floorN >= 0.0) {
            int v = int(floorN); float on = 0.0; int h = int(k.head(u.st).y);
            for (int i = h - 1; i >= max(h - 64, 0); i--) { float4 e = k.note(i); if (int(e.y) != v) continue; float age = u.st - e.x; if (age > b.per * 3.9) break; if (floor(gmod(e.x / (b.per * 0.25) + 0.3, 16.0)) == colN) { on = max(on, exp(-age * 0.9)); } }
            float3 glass = INK * 2.5 + PAPER * 0.025 * step(0.0, f.x + f.y);
            float curtain = step(abs(f.x), 0.32 * (1.0 - hash21(float2(colN, floorN) + 7.0))), person = step(length((f - float2(0.1, -0.05)) * float2(1.0, 0.8)), 0.09) + step(abs(f.x - 0.1), 0.12) * step(f.y, -0.12);
            float3 lit = (v == 0 || v == 4 ? RED * 2.6 : PAPER * 2.1) * (1.0 - 0.35 * curtain); lit *= 1.0 - 0.85 * min(person, 1.0) * step(0.6, hash21(float2(colN, floorN) * 9.0));
            col = mix(glass, lit, on); col *= 1.0 - 0.7 * max(blLine(f.x, 0.012, px), blLine(f.y - 0.05, 0.012, px));
        }
        if (abs(f.y + 0.3) < 0.035 && abs(f.x) < 0.4) col = PAPER * 0.36;
        if (colN == step16) col += RED * 0.12 + RED * blLine(abs(f.x) - 0.47, 0.02, px) * 1.4;
    }
    if (p.y < -4.9 + 0.05 * vnoise(float3(p.x * 9.0, 0.0, 0.0))) col = INK;
    if (p.y > 5.0 && p.y < 5.12 && abs(p.x) < 8.0) col = RED * (1.0 + 3.0 * b.c);
    return epOut(col);
}

// 147. MENGE - the floor from the back. Six rows of people against the strobe wall; arms go up with the kick.
fragment float4 fs_bl_crowd(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st); float px = 2.0 / u.res.y;
    uv *= 1.0 - 0.03 * b.k; uv.x += 0.12 * sin(u.beat * TAU / 32.0);
    float flash = exp(-b.kage * 14.0), bars = step(0.5, fract(uv.x * 3.0 + 0.5 * gmod(b.cn, 2.0)));
    float3 col = PAPER * (0.05 + flash * 1.5 * (0.35 + 0.65 * bars) * smoothstep(-0.4, 0.3, uv.y) * step(uv.y, 0.75));
    float2 d = uv - float2(0.0, 0.34); float r = length(d * float2(1.0, 1.7)); col = mix(col, RED * (0.6 + 2.0 * b.s), smoothstep(0.34 + px, 0.34, r) * step(0.45, fract(d.y * 26.0 - u.beat * 2.0)));
    for (int i = 0; i < 5; i++) {                                                           // beams from the truss
        float2 o = float2(-1.4 + 0.7 * float(i), 1.05), v = uv - o; float an = atan2(v.x, -v.y), aim = 0.7 * sin(u.beat * PI * 0.25 + float(i) * 1.9 + floor(u.beat / 8.0)) ;
        col += (i == 2 ? RED : PAPER) * exp(-abs(an - aim) * 26.0) * (0.18 + 0.5 * b.h) * exp(-length(v) * 0.5);
    }
    if (abs(uv.y - 0.86) < 0.025 || (abs(fract(uv.x * 9.0) - 0.5) < 0.05 && uv.y > 0.86)) col = INK;
    for (int layer = 0; layer < 6; layer++) {
        float fl = float(layer), sc = 0.10 + 0.034 * fl, base = -0.05 - 0.165 * fl;
        float x = uv.x / sc + fl * 7.3 + 0.15 * sin(u.beat * PI + fl * 2.0); float cover = 0.0, rim = 0.0;
        for (int j = -1; j <= 1; j++) {
            float id = floor(x) + float(j), h = hash21(float2(id, fl)), h2 = hash21(float2(id, fl + 9.0));
            float bounce = (h > 0.5 ? b.k : exp(-gmod(b.kage + b.per * 0.5, b.per) * 9.0)) * 0.22;
            float2 q = float2(x - (id + 0.5 + 0.4 * (h2 - 0.5)), (uv.y - base) / sc - bounce - 0.5 * h);
            float body = min(length((q - float2(0.0, 0.62)) * float2(1.15, 0.95)) - 0.27, length(max(abs(q - float2(0.0, -2.1)) - float2(0.30, 2.1), float2(0.0))) - 0.28);
            if (hash21(float2(id, fl + floor(u.beat / 8.0))) > 0.68) { float side = h2 > 0.5 ? 1.0 : -1.0; body = min(body, hzSeg(q, float2(0.42 * side, 0.0), float2((0.55 + 0.25 * h) * side, 1.2 + 0.35 * b.k)) - 0.11); }
            cover = max(cover, 1.0 - smoothstep(0.0, px / sc * 1.5, body)); rim = max(rim, 1.0 - smoothstep(0.0, 0.07, abs(body + 0.035)));
        }
        float3 person = mix(PAPER * (0.14 + 0.45 * flash), INK * 0.6, clamp((fl + 1.0) / 4.0, 0.0, 1.0)) + PAPER * rim * flash * 0.9 * step(0.0, uv.y - base);
        col = mix(col, person, cover);
    }
    return epOut(col);
}

// 148. SUBDRUCK - a black pool under strip lights. Each kick is a ring that leaves the speaker under it.
static float blPool(float2 p, float kage, float per, float kn, float bage, float hage, float t) {
    float h = 0.0;
    for (int i = 0; i < 5; i++) {
        float a = kage + float(i) * per, m = gmod(kn - float(i), 4.0); float2 c = float2(m < 2.0 ? -3.5 : 3.5, gmod(m, 2.0) < 1.0 ? 6.0 : 13.0);
        float d = length(p - c) - a * 11.0; h += 0.17 * exp(-a * 1.9) * exp(-d * d * 0.7) * cos(d * 3.0);
    }
    h += 0.022 * exp(-bage * 3.0) * sin(length(p - float2(0.0, 9.5)) * 2.6 - t * 9.0);
    h += 0.006 * exp(-hage * 14.0) * sin(p.x * 3.1) * sin(p.y * 3.7);
    return h;
}
fragment float4 fs_bl_pool(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st);
    float cut = gmod(floor(u.beat / 16.0), 3.0), an = 0.25 * sin(u.beat * 0.09);
    float3 ro = cut < 0.5 ? float3(7.0 * sin(an), 5.0, -3.0) : cut < 1.5 ? float3(-6.0, 2.0, 1.0) : float3(0.3, 14.0, 4.0), ta = cut < 0.5 ? float3(0.0, 0.0, 10.0) : cut < 1.5 ? float3(1.0, 0.0, 10.0) : float3(0.0, 0.0, 9.6);
    float3 rd = camRay(uv, ro, ta, 0.03 * b.k, 1.3); float3 col = INK;
    float3 r = rd, at = ro; float dist = 60.0;
    if (rd.y < -0.01) {
        float t = -ro.y / rd.y; float2 p = ro.xz + rd.xz * t; at = float3(p.x, 0.0, p.y); dist = t; float e = 0.04;
        float h = blPool(p, b.kage, b.per, b.kn, b.bage, b.hage, u.st), hx = blPool(p + float2(e, 0.0), b.kage, b.per, b.kn, b.bage, b.hage, u.st), hz = blPool(p + float2(0.0, e), b.kage, b.per, b.kn, b.bage, b.hage, u.st);
        float3 n = normalize(float3(h - hx, e, h - hz)); r = reflect(rd, n); r.y = abs(r.y);
    }
    float3 c = at + r * ((9.0 - at.y) / max(r.y, 0.25)); float blur = 0.01 + dist * 0.0022 / max(r.y, 0.25); float tube = blLine(fract(c.x / 5.0) - 0.5, 0.07, blur) * (1.0 - smoothstep(20.0, 30.0, abs(c.z - 10.0))) * smoothstep(0.08, 0.12, fract(c.z / 9.0));
    float tid = floor(c.x / 5.0), red = step(gmod(tid - b.sn, 3.0), 0.5);
    col += mix(PAPER * (1.3 + 2.6 * b.k), RED * (1.2 + 4.0 * b.s), red) * tube + PAPER * 0.035 * smoothstep(0.0, 0.7, r.y) + PAPER * 0.02 * vnoise2(c.xz * 0.4);
    col = blFog(col, INK * 2.0, dist, 0.012);
    return epOut(col);
}

// 149. RILLE - the needle's view. The grooves are the waves the sequence is playing.
fragment float4 fs_bl_record(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st);
    float cut = gmod(floor(u.beat / 16.0), 3.0);
    float3 ro = cut < 0.5 ? float3(0.0, 10.0, -10.0) : cut < 1.5 ? float3(10.5 - 0.2 * gmod(u.beat, 16.0), 2.6, -6.5) : float3(0.01, 15.0, -0.5), ta = cut < 0.5 ? float3(0.0, 0.0, 0.0) : cut < 1.5 ? float3(5.0, 0.0, 1.0) : float3(0.0, 0.0, 0.0);
    float3 rd = camRay(uv, ro, ta, cut > 1.5 ? 0.15 * sin(u.beat * 0.1) : 0.0, 1.55 + 0.1 * b.k); float3 col = INK * 2.0;
    if (rd.y > -0.02) return epOut(col);
    float t = -ro.y / rd.y; float2 p = (ro + rd * t).xz; float r = length(p), a = atan2(p.y, p.x), turn = a + u.beat * TAU / 8.0, px = t * 1.6 / u.res.y;
    col = float3(0.05, 0.048, 0.045) * (0.7 + 0.5 * vnoise2(p * 0.7));
    if (r < 10.0) {
        col = INK * 1.2;
        if (r > 3.2 && r < 9.6) {
            float wob = 0.09 * k.wave(r > 6.4 ? 5 : 3, u.st - (9.6 - r) * 0.05, turn * 7.0 / TAU);
            float g = abs(fract((r + wob) * 3.4) - 0.5), fade = clamp(1.0 - px * 9.0, 0.0, 1.0);
            float sheen = pow(abs(cos(a * 1.0 - 0.9)), 24.0) + 0.6 * pow(abs(cos(a + 0.75)), 40.0);
            col += PAPER * (0.015 + sheen * (0.22 + 0.5 * b.h)) * mix(0.5, 1.0 - smoothstep(0.1, 0.4, g), fade);
            float hit = r - (3.2 + gmod(b.kage * 9.0, 6.4)); col += RED * 2.2 * exp(-hit * hit * 30.0) * exp(-b.kage * 3.0);
        }
        if (r < 3.2) {
            col = RED * (0.85 + 0.6 * b.s); float sec = fract(turn / TAU * 16.0);
            if (r > 2.3 && r < 2.8 && sec < 0.5 && hash11(floor(turn / TAU * 16.0) + 3.0) > 0.35) col = INK * 2.0;
            if (abs(sin(turn)) * r < 0.14 && cos(turn) > 0.0 && r > 0.8 && r < 2.0) col = PAPER;
            if (r < 0.28) col = PAPER * (0.5 + 0.5 * cos(a - 2.0));
        }
    } else if (r < 11.2) {
        float dots = step(length(float2(fract(turn / TAU * 72.0) - 0.5, (r - 10.6) * 2.2)), 0.32);
        col = PAPER * (0.07 + dots * (0.3 + 1.8 * exp(-b.kage * 12.0) * pow(max(sin(a + 1.9), 0.0), 8.0)));
    }
    float2 pivot = float2(12.5, 7.0), tip = float2(1.0, 0.0) * 0.0 + float2(cos(-0.35), sin(-0.35)) * (8.8 - 4.5 * u.phase);
    float2 sh = p - float2(0.7, -0.7); if (hzSeg(sh, pivot, tip) < 0.28) col *= 0.35;
    float arm = hzSeg(p, pivot, tip) - 0.22, head = length(p - tip) - 0.6, base = length(p - pivot) - 1.5;
    col = mix(col, PAPER * (0.55 + 0.4 * blLine(arm + 0.1, 0.05, px)), 1.0 - smoothstep(0.0, px, arm));
    col = mix(col, INK * 3.0, 1.0 - smoothstep(0.0, px, head)); col = mix(col, RED * 2.0, 1.0 - smoothstep(0.0, px, length(p - tip) - 0.14 - 0.1 * b.k));
    col = mix(col, PAPER * (0.25 + 0.15 * step(fract(r * 3.0), 0.5)), 1.0 - smoothstep(0.0, px, base));
    return epOut(col);
}

// 150. INTERFERENZ - two sets of rings and one of bars. All the movement is where they cross.
fragment float4 fs_bl_moire(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st); float px = 2.0 / u.res.y;
    float2 p = uv * (1.0 - 0.09 * b.k); float t = u.beat * TAU / 32.0, mode = gmod(floor(u.beat / 16.0), 3.0);
    float2 c1 = float2(0.45 * sin(t), 0.22 * cos(t * 1.7)), c2 = -c1 + float2(0.05 * sin(b.sn), 0.05 * cos(b.sn));
    float f = 22.0 + 2.0 * gmod(b.qn, 4.0), w = f * px * 2.0;
    float a = smoothstep(-w, w, sin(length(p - c1) * f * PI - b.kn * 0.6)), c;
    if (mode < 0.5) c = smoothstep(-w, w, sin(length(p - c2) * f * PI + b.kn * 0.6));
    else if (mode < 1.5) { float2 d = p - c2; c = smoothstep(-w * 4.0, w * 4.0, sin(atan2(d.y, d.x) * 48.0 + u.beat * 2.0)); c = mix(0.5, c, smoothstep(0.02, 0.22, length(d))); }
    else { float an = 0.4 * sin(t * 0.7); c = smoothstep(-w, w, sin(dot(p, float2(cos(an), sin(an))) * f * 1.6 * PI + u.beat * 3.0)); }
    float x = a + c - 2.0 * a * c; x = mix(x, 1.0 - x, step(b.cage, 0.09));
    float3 col = mix(INK, PAPER * (0.9 + 0.5 * b.k), x);
    float m = length(p); float disc = 1.0 - smoothstep(0.2 + 0.14 * exp(-b.kage * 6.0), 0.2 + 0.14 * exp(-b.kage * 6.0) + px, m); col = mix(col, mix(RED * 1.4, INK, x), disc);
    col *= 1.0 - 0.5 * smoothstep(0.7, 1.9, length(uv));
    return epOut(col);
}

// 151. GITTER - five fences and the floodlights behind them. The kick bows the wire; the claps cut holes.
fragment float4 fs_bl_fence(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st); float slide = u.beat * 0.12 + 0.08 * (b.kn - exp(-b.kage * 8.0));
    float3 col = INK * 2.0 + PAPER * 0.02 * vnoise2(uv * 3.0 + u.beat * 0.2);
    for (int i = 0; i < 4; i++) {                                                           // floodlights, one of them firing with each kick
        float fi = float(i); float2 lp = float2(-1.35 + 0.9 * fi - 0.1 * sin(u.beat * 0.2), 0.42 - 0.12 * gmod(fi, 2.0)), d = uv - lp;
        float on = 0.18 + (gmod(b.kn, 4.0) == fi ? 2.6 * exp(-b.kage * 5.0) : 0.0) + 0.5 * b.c;
        col += (i == 1 ? RED * 2.4 : PAPER * 1.8) * on * (smoothstep(0.075, 0.06, length(d)) * 2.0 + 0.012 / (dot(d, d) + 0.012) + 0.05 * exp(-abs(d.y) * 45.0) * exp(-abs(d.x) * 2.0));
        float cone = abs(d.x + d.y * 0.25 * sin(fi)) / max(-d.y, 0.01); col += PAPER * 0.045 * on * exp(-cone * cone * 14.0) * step(d.y, 0.0);
    }
    for (int i = 0; i < 5; i++) {
        float fi = float(i), sc = 2.8 + (4.0 - fi) * 1.9; float2 p = uv; p.x += slide * (0.25 + 0.2 * fi);
        float bow = b.k * 0.07 * exp(-length(uv - float2(0.0, -0.1)) * 1.6) * (0.4 + 0.25 * fi); p += normalize(uv + float2(1e-4)) * bow;
        float2 g = float2(p.x + p.y, p.x - p.y) * sc + 0.13 * sin(float2(p.y, p.x) * sc * 2.0); float2 f = abs(fract(g) - 0.5);
        float px = sc * 2.0 / u.res.y, wire = smoothstep(0.445 - px * 1.5, 0.455, max(f.x, f.y));
        float2 cell = floor(p * (1.3 + 0.2 * fi)); if (hash21(cell + fi * 17.0 + floor(b.cn * 0.5)) > 0.80) wire *= smoothstep(0.25, 0.5, length(fract(p * (1.3 + 0.2 * fi)) - 0.5));
        float post = blLine(fract(p.x * 0.55 + fi * 0.37) - 0.5, 0.008 + 0.004 * fi, 0.003);
        float3 wc = mix(PAPER * 0.075, INK * 0.5, fi / 4.0); float glint = wire * exp(-abs(p.y - 0.3) * 3.0) * (0.05 + 0.3 * b.h) * (1.0 - fi / 5.0);
        col = mix(col, wc, max(wire * (0.5 + 0.12 * fi), post)) + PAPER * glint;
    }
    return epOut(col);
}

// 152. ROHRPOST - the pipes under the club. Every note leaves as a lit ring and runs the length of its own pipe.
fragment float4 fs_bl_pipes(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st);
    float cut = gmod(floor(u.beat / 16.0), 3.0), z = u.beat * 1.6;
    float3 ro = cut < 0.5 ? float3(0.0, 0.0, z) : cut < 1.5 ? float3(2.2, -1.6, z) : float3(-1.5, 2.0, z), ta = ro + float3(cut < 0.5 ? 0.0 : -0.35 * sign(ro.x), cut < 0.5 ? 0.0 : -0.18 * sign(ro.y), 1.0);
    float3 rd = camRay(uv, ro, ta, 0.2 * sin(u.beat * TAU / 64.0) + 0.03 * b.k, 1.05);
    float best = 70.0; float3 n = float3(0.0); int pipe = -1; bool across = false;
    for (int i = 0; i < 14; i++) {                                                          // along the run
        float fi = float(i), an = fi * TAU / 14.0 + 0.2 * hash11(fi), R = 3.6 + 1.5 * hash11(fi + 3.0), rad = 0.22 + 0.5 * hash11(fi + 7.0) * (i < 10 ? 1.0 : 0.4);
        float2 c = float2(cos(an), sin(an)) * R, o = ro.xy - c; float A = dot(rd.xy, rd.xy), B = dot(o, rd.xy), C = dot(o, o) - rad * rad, D = B * B - A * C;
        if (D > 0.0) { float t = (-B - sqrt(D)) / A; if (t > 0.0 && t < best) { best = t; n = float3((o + rd.xy * t) / rad, 0.0); pipe = i; across = false; } }
    }
    float first = floor((ro.z + 4.0) / 9.0);
    for (int i = 0; i < 6; i++) {                                                           // and the ones that cross it
        float id = first + float(i), cz = id * 9.0, cy = (hash11(id) - 0.5) * 6.0, rad = 0.28 + 0.2 * hash11(id + 5.0);
        float2 o = float2(ro.z - cz, ro.y - cy), d = float2(rd.z, rd.y); float A = dot(d, d), B = dot(o, d), C = dot(o, o) - rad * rad, D = B * B - A * C;
        if (D > 0.0) { float t = (-B - sqrt(D)) / A; if (t > 0.0 && t < best) { best = t; float2 m = (o + d * t) / rad; n = float3(0.0, m.y, m.x); pipe = i; across = true; } }
    }
    float3 col = INK;
    if (pipe >= 0) {
        float3 x = ro + rd * best; float along = across ? x.x : x.z, ang = across ? atan2(n.y, n.z) : atan2(n.y, n.x);
        float3 base = PAPER * (0.16 + 0.14 * hash11(float(pipe) * 3.0 + (across ? 1.0 : 0.0))); if (!across && pipe % 5 == 2) base = RED * 0.55;
        base *= 0.75 + 0.4 * vnoise2(float2(along * 1.7, ang * 3.0)); float flange = step(fract(along / 3.1), 0.07); base *= 1.0 + 0.8 * flange; base *= 1.0 - 0.6 * blLine(fract(along / 3.1) - 0.09, 0.006, 0.006);
        float3 l = normalize(ro + float3(0.0, 0.5, 3.0) - x); float diff = max(dot(n, l), 0.0), spec = pow(max(dot(reflect(rd, n), l), 0.0), 24.0);
        col = base * (0.10 + diff * (0.9 + 2.2 * b.k)) + PAPER * spec * 0.5;
        if (!across) { int v = pipe % 7; float4 s = k.now(v, u.st); float head = ro.z + 1.0 + s.w * 34.0, d = x.z - head; col += (pipe % 5 == 2 ? PAPER : RED * 2.0) * exp(-d * d * 3.0) * exp(-s.w * 1.5) * 2.2; }
        else col += RED * b.c * 0.8 * step(0.5, fract(x.x * 0.8));
    }
    col = blFog(col, INK * 1.5 + PAPER * 0.03 * b.s, best, 0.036);
    return epOut(col);
}

// 153. SECHZEHN - sixteen concrete slabs hung over the floor, one to a step. The step that plays drops.
fragment float4 fs_bl_slabs(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Bl b = blOf(k, u.st); float row = gmod(k.head(u.st).x, 16.0), step16 = floor(row);
    float drop[16]; for (int i = 0; i < 16; i++) { float age = gmod(row - float(i), 16.0) * b.per * 0.25; drop[i] = exp(-age * 2.6); }
    float cut = gmod(floor(u.beat / 8.0), 3.0), s = gmod(u.beat, 8.0);
    float3 ro = cut < 0.5 ? float3(-13.0 + s, 6.0, -20.0) : cut < 1.5 ? float3(11.0 - 0.8 * s, 1.4, -14.0) : float3(2.0 * sin(u.beat * 0.2), 9.0, -25.0), ta = cut < 0.5 ? float3(-2.0, 3.0, 0.0) : cut < 1.5 ? float3(1.0, 4.0, 0.0) : float3(0.0, 2.5, 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, 1.45), l = normalize(float3(-0.45, 0.75, -0.5));
    float3 back = mix(PAPER * 0.34, PAPER * 0.05, smoothstep(-0.05, 0.45, rd.y)) * (1.0 + 0.9 * b.k), col = back, n = float3(0.0, 1.0, 0.0);
    float t = 1e5; int what = -1;
    if (rd.y < -0.001) { t = -ro.y / rd.y; what = 16; }
    for (int i = 0; i < 16; i++) {
        float x = (float(i) - 7.5) * 2.0, y = 4.4 - 4.2 * drop[i]; float3 m; float h = wkBox(ro, rd, float3(x - 0.85, y, -2.5), float3(x + 0.85, y + 5.0, 2.5), m);
        if (h < t) { t = h; n = m; what = i; }
    }
    if (what >= 0) {
        float3 x = ro + rd * t; float sh = 1.0; float3 sm;
        float3 base;
        if (what == 16) {
            base = PAPER * 0.24 * (0.8 + 0.35 * vnoise2(x.xz * 0.6));
            float2 g = abs(fract(x.xz / 2.0) - 0.5); base *= 1.0 - 0.45 * step(0.485, max(g.x, g.y));
            for (int i = 0; i < 16; i++) { float cx = (float(i) - 7.5) * 2.0, age = gmod(row - float(i), 16.0) * b.per * 0.25; float d = length(max(abs(x.xz - float2(cx, 0.0)) - float2(0.85, 2.5), float2(0.0))) - age * 9.0; base += (i % 4 == 0 ? RED * 2.2 : PAPER * 0.7) * exp(-d * d * 6.0) * exp(-age * 4.5); }
        } else base = PAPER * (0.30 + 0.06 * hash11(float(what))) * (0.75 + 0.45 * vnoise2(float2(x.x + x.z, x.y) * 2.3)) * (1.0 - 0.4 * blLine(fract(x.y * 0.8) - 0.5, 0.02, 0.02));
        for (int i = 0; i < 16; i++) { if (i == what) continue; float cx = (float(i) - 7.5) * 2.0, y = 4.4 - 4.2 * drop[i]; if (wkBox(x + n * 0.02, l, float3(cx - 0.85, y, -2.5), float3(cx + 0.85, y + 5.0, 2.5), sm) < 1e4) { sh = 0.0; break; } }
        col = base * (0.28 + 1.35 * sh * max(dot(n, l), 0.0));
        if (what < 16) { float low = x.y - (4.4 - 4.2 * drop[what]); if (low < 0.3 && n.y > -0.5) col = mix(col, RED * (0.6 + 2.4 * drop[what]), 0.92); if (n.y < -0.5) col *= 0.35; if (float(what) == step16) col += RED * 0.25; }
        col = mix(back, col, exp(-pow(t * 0.014, 2.0)));
    }
    return epOut(col);
}
