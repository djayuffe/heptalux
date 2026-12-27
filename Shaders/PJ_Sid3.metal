// 185-194: ten more pictures of three-voice SID tunes. Uses Sf, sfOf, sfAA and the letters of PG_Sid.
static float2 shRot(float2 p, float a) { return float2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y); }

// 185. HOCHEBENE - flying low over a contoured land that the bass lifts, toward a red sun.
static float shLand(float2 p, float amp) { float h = vnoise2(p * 0.33) * 1.7 + vnoise2(p * 0.9) * 0.5 + vnoise2(p * 2.4) * 0.14; return (h - 1.2) * amp * smoothstep(0.1, 1.6, abs(p.x)) - 0.25; }
fragment float4 fs_sh_land(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float amp = 1.25 + 0.35 * k.now(0, u.st).y + 0.12 * b.k;
    float3 ro = float3(0.6 * sin(u.beat * PI / 16.0), 1.25, u.beat * 1.2), rd = normalize(float3(uv.x, uv.y - 0.12, 1.5)); rd.xy = shRot(rd.xy, 0.12 * cos(u.beat * PI / 16.0));
    float3 sky = mix(PAPER * 0.62, INK * 1.3, smoothstep(0.0, 0.6, rd.y)); float2 sd = rd.xy / rd.z - float2(0.0, 0.16); float r = length(sd);
    if (r < 0.2 + 0.015 * b.s && !(sd.y < 0.0 && fract(sd.y * 26.0 - u.beat) < -sd.y * 3.0)) sky = RED * 1.8;
    float3 col = sky; float t = 0.3, last = 0.3; bool hit = false;
    for (int i = 0; i < 90 && t < 30.0; i++) { float3 p = ro + rd * t; float d = p.y - shLand(p.xz, amp); if (d < 0.0) { hit = true; break; } last = t; t += max(d * 0.45, 0.02 + t * 0.008); }
    if (hit) {
        float a = last, c = t; for (int i = 0; i < 6; i++) { float mid = 0.5 * (a + c); float3 p = ro + rd * mid; if (p.y < shLand(p.xz, amp)) c = mid; else a = mid; }
        t = c; float3 p = ro + rd * t; float h = shLand(p.xz, amp); const float e = 0.04;
        float3 n = normalize(float3(h - shLand(p.xz + float2(e, 0.0), amp), e, h - shLand(p.xz + float2(0.0, e), amp)));
        float lit = 0.15 + 0.85 * max(dot(n, normalize(float3(0.1, 0.45, 0.9))), 0.0); float line = step(abs(fract(h * 6.0) - 0.5), 0.06 + t * 0.006);
        col = mix(INK * 1.3, PAPER * 0.55, floor(lit * 4.0) / 4.0); col = mix(col, PAPER * 1.1, line * 0.7);
        float pulse = exp(-pow(p.z - ro.z - b.kick * 22.0, 2.0) * 0.6) * exp(-b.kick * 2.5); col = mix(col, RED * 1.8, clamp(line * pulse * 2.0, 0.0, 1.0));
        col = mix(col, PAPER * 0.62, smoothstep(12.0, 30.0, t));
    }
    return epOut(col);
}

// 186. DREHWURM - a rotozoomer in three sheets, each with holes down to the next.
fragment float4 fs_sh_roto(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float3 col = INK * 0.6; float shadow = 0.0;
    for (int l = 2; l >= 0; l--) {
        float fl = float(l), sc = (2.2 + fl * 1.6) * (1.0 + 0.45 * sin(u.beat * PI / 8.0 + fl * 1.3)) * (1.0 - 0.08 * b.k);
        float ang = sin(u.beat * PI / 16.0 + fl * 2.1) * 2.4 + u.beat * 0.06 * (l == 1 ? -1.0 : 1.0);
        float2 drift = float2(u.beat * 0.11 * (fl - 1.0), u.beat * 0.07);
        float2 q = shRot(uv, ang) * sc + drift, qs = shRot(uv + float2(0.05, -0.05), ang) * sc + drift;
        float2 f = fract(q) - 0.5, id = floor(q), fs = fract(qs) - 0.5;
        float hole = 0.30 + 0.05 * k.now(l, u.st).y, d = length(f) - hole, ds = length(fs) - hole;
        if (l < 2 && ds > 0.0) col *= 0.5;                                          // the sheet above throws its shadow
        if (l == 2 || d > 0.0) {
            float chk = gmod(id.x + id.y, 2.0);
            float3 base = l == 0 ? PAPER * (chk < 1.0 ? 0.92 : 0.7) : l == 1 ? RED * (chk < 1.0 ? 1.35 : 0.85) : INK * (chk < 1.0 ? 3.2 : 1.6);
            float diamond = abs(f.x) + abs(f.y); if (diamond > 0.78) base = l == 0 ? INK * 1.4 : PAPER * (l == 1 ? 1.2 : 0.4);
            if (l < 2) base = mix(base, INK * 1.2, sfAA(abs(d - 0.05) - 0.018, sc * 2.0 / u.res.y));
            col = base;
        }
    }
    col += PAPER * 0.25 * b.s; return epOut(col);
}

// 187. PUNKTFLUG - a tunnel of dots, bent by the lead, a ring lit by every kick.
fragment float4 fs_sh_dots(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float3 col = INK * 0.45; float travel = u.beat * 2.0; float base = floor(travel);
    for (int i = 34; i >= 1; i--) {
        float ring = base + float(i), z = ring - travel; if (z < 0.15) continue;
        float2 c = float2(1.3 * sin(ring * 0.13 + u.beat * 0.2) - 1.3 * sin(travel * 0.13 + u.beat * 0.2), 0.9 * cos(ring * 0.17) - 0.9 * cos(travel * 0.17));
        float2 p = uv - c / z * 1.2; float R = 1.9 / z, r = length(p), size = 0.075 / z; if (abs(r - R) > size * 2.5) continue;
        const float N = 28.0; float a = atan2(p.y, p.x) / TAU + ring * 0.011 + 0.04 * sin(u.beat * PI / 8.0 + ring * 0.2);
        float n = floor(a * N), f = (fract(a * N) - 0.5) / N * TAU * R;
        float w = k.wave(2, u.st, n / N * 3.0) * k.now(2, u.st).y; float d = length(float2(f, r - R * (1.0 + 0.09 * w))) - size;
        bool hot = gmod(ring, 4.0) < 1.0; float3 ink = hot ? RED * (1.5 + 1.8 * b.k) : gmod(n, 7.0) < 1.0 ? RED * 1.1 : PAPER * 1.05;
        col = mix(col, ink * clamp(1.5 - z * 0.04, 0.12, 1.3), sfAA(d, 1.5 / u.res.y));
    }
    return epOut(col);
}

// 188. TURMSTADT - a city of blocks, each tower one of the last notes, seen from a turning flight.
static float shTower(float2 id, thread const float* h) { float r = hash21(id); return 0.15 + r * 0.5 + h[int(gmod(id.x * 3.0 + id.y * 5.0, 12.0))] * (0.6 + 0.8 * hash21(id + 7.0)); }
fragment float4 fs_sh_city(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float h[12]; for (int i = 0; i < 12; i++) h[i] = k.now(i % 3, u.st - float(i / 3) * b.per * 0.5).y * (1.0 + 0.3 * b.k);
    float an = u.beat * PI / 48.0; float3 ro = float3(u.beat * 0.45, 4.6, u.beat * 0.3), ta = ro + float3(sin(an) * 4.0, -2.9, cos(an) * 4.0), rd = camRay(uv, ro, ta, 0.0, 1.5);
    rd.x = abs(rd.x) < 1e-4 ? 1e-4 : rd.x; rd.z = abs(rd.z) < 1e-4 ? 1e-4 : rd.z;
    float3 col = INK * 0.7; float2 id = floor(ro.xz), stp = float2(rd.x > 0.0 ? 1.0 : -1.0, rd.z > 0.0 ? 1.0 : -1.0); float t = 0.0; const float W = 0.36;
    for (int i = 0; i < 48; i++) {
        float2 c = id + 0.5, t0 = (c - stp * W - ro.xz) / rd.xz, t1 = (c + stp * W - ro.xz) / rd.xz;
        float H = shTower(id, h), tin = max(t0.x, t0.y), tout = min(t1.x, t1.y);
        if (tin < tout && tout > 0.0) {
            float yin = ro.y + rd.y * tin, tt = -1.0, face = 0.0;
            if (yin < H && yin > 0.0) { tt = tin; face = t0.x > t0.y ? 1.0 : 2.0; }
            else if (yin >= H && rd.y < 0.0) { float tr_ = (H - ro.y) / rd.y; if (tr_ < tout) { tt = tr_; face = 3.0; } }
            if (tt > 0.0) {
                float3 p = ro + rd * tt; float red = step(0.82, hash21(id + 3.0));
                float3 base = red > 0.5 ? RED * 1.25 : PAPER * 0.8;
                col = base * (face == 3.0 ? 1.15 : face == 1.0 ? 0.55 : 0.3);
                if (face < 3.0) { float2 w = float2(face == 1.0 ? p.z : p.x, p.y) * float2(7.0, 6.0); if (fract(w.x) > 0.3 && fract(w.y) > 0.4 && hash21(floor(w) + id) > 0.72 - 0.5 * h[int(gmod(id.x, 3.0))] && p.y < H - 0.1) col = red > 0.5 ? PAPER * 1.3 : RED * 1.5;
                    if (H - p.y < 0.05) col = PAPER * 1.3; }
                else { float2 l = abs(p.xz - c); if (max(l.x, l.y) > W - 0.05) col = PAPER * 1.35; col += RED * 1.5 * b.s * step(0.9, hash21(id + float(b.drum))); }
                col = mix(col, INK * 0.7, clamp(tt / 26.0, 0.0, 1.0)); t = tt; break;
            }
        }
        if (t1.x < t1.y) { id.x += stp.x; t = t1.x; } else { id.y += stp.y; t = t1.y; }
        if (rd.y < 0.0 && ro.y + rd.y * t < 0.0) { float tg = -ro.y / rd.y; float2 g = ro.xz + rd.xz * tg; float2 l = abs(fract(g) - 0.5);
            col = INK * 1.2; float road = step(0.47, max(l.x, l.y)); float car = step(0.93, fract((l.x > l.y ? g.y : g.x) * 0.5 - u.beat * (l.x > l.y ? 1.0 : -1.0)));
            col = mix(col, mix(PAPER * 0.3, RED * 2.0, car), road); col = mix(col, INK * 0.7, clamp(tg / 26.0, 0.0, 1.0)); break; }
    }
    return epOut(col);
}

// 189. INTERFERENZ - three sets of rings, one a voice, spaced by its pitch; where they cross they cancel.
fragment float4 fs_sh_moire(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float par = 0.0, lit[3];
    for (int v = 0; v < 3; v++) {
        float fv = float(v), a = u.beat * PI / 16.0 * (1.0 + fv * 0.31) + fv * TAU / 3.0;
        float2 c = float2(0.75 * cos(a), 0.42 * sin(a * 1.6)); float vol = k.now(v, u.st).y;
        float freq = 4.5 + gmod(k.next(v, u.st).z, 12.0) * 0.22; float r = length(uv - c) * (1.0 + 0.04 * b.k);
        float s = step(0.5, fract(r * freq - u.beat * 0.5)); par += s; lit[v] = vol * exp(-r * 2.2);
    }
    float odd = gmod(par, 2.0); float3 col = odd > 0.5 ? PAPER * 0.88 : INK * 0.9;
    if (par > 2.5) col = RED * 1.35;
    col = mix(col, RED * (odd > 0.5 ? 1.5 : 0.55), clamp((lit[0] + lit[1] + lit[2]) * 1.2 - 0.2, 0.0, 1.0));
    float big = length(uv) - 0.28 - 0.55 * fract(u.beat * 0.25); col = mix(col, PAPER * 1.7 - col, sfAA(abs(big) - 0.03 * (1.0 - fract(u.beat * 0.25)), 2.0 / u.res.y));
    return epOut(col);
}

// 190. GROSSBUCHSTABE - block letters with depth, riding a sine, a word every two bars.
static int shLen(int word) { int n = 0; for (int i = 0; i < 10; i++) if (sfWord(word, i) != 0) n = i + 1; return n; }
static float shWord(float2 p, int word, int len) {
    float cell = 0.056, gx = p.x / cell + float(len) * 3.0 - 0.5, gy = 3.0 - p.y / cell; if (gx < 0.0 || gx >= 60.0 || gy < 0.0 || gy >= 6.0) return 0.0;
    int n = int(gx / 6.0); float2 f = fract(float2(gx, gy)) - 0.5;
    return sfGlyph(sfWord(word, n), int(gmod(gx, 6.0)), int(gy)) * step(max(abs(f.x), abs(f.y)), 0.46);
}
fragment float4 fs_sh_letters(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float ang = atan2(uv.y, uv.x), ray = step(0.5, fract(ang / TAU * 24.0 + u.beat * 0.125));
    float3 col = mix(INK * 1.3, INK * 2.6, ray); col = mix(col, RED * 0.8, ray * exp(-b.kick * 5.0) * 0.6);
    int word = int(floor(u.beat / 8.0)) + 1;
    const float cell = 0.056; float depthX = 0.011 * sin(u.beat * PI / 8.0), depthY = -0.010;
    for (int copy = 1; copy >= -1; copy--) {
        float sc = copy == 0 ? 1.0 : 0.5, lane = float(copy) * 0.66; float2 q = (uv - float2(0.0, lane)) / sc;
        int w = copy == 0 ? word : word + 3 + copy; int len = shLen(w);
        float wave = 0.16 * sin(q.x * 2.2 + u.beat * PI / 2.0 * (copy == 0 ? 0.5 : -0.5)) + (copy == 0 ? 0.05 * b.k * sin(q.x * 9.0) : 0.0);
        q.y -= wave; int layers = copy == 0 ? 16 : 6;
        for (int l = layers; l >= 0; l--) {
            float2 o = q - float2(depthX, depthY) * float(l);
            if (shWord(o, w, len) > 0.5) {
                float y = o.y / cell;
                float3 face = y > 1.0 ? PAPER * 1.3 : y > -1.0 ? PAPER * (0.75 + 0.9 * b.s) : RED * 1.4;
                col = l == 0 ? face : RED * (0.85 - 0.6 * float(l) / float(layers)); if (copy != 0) col = l == 0 ? PAPER * 0.55 : INK * 0.6;
            }
        }
    }
    for (int v = 0; v < 3; v++) { float yy = -0.90 + 0.07 * float(v) + 0.05 * k.wave(v, u.st, uv.x * 0.4) * k.now(v, u.st).y; col = mix(col, v == 1 ? RED * 1.6 : PAPER * 0.9, sfAA(abs(uv.y - yy) - 0.006, 2.0 / u.res.y)); }
    return epOut(col);
}

// 191. SPIEGELKABINETT - a kaleidoscope of cut paper: squares, discs and bars turning behind twelve mirrors.
fragment float4 fs_sh_kaleido(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st); float px = 2.0 / u.res.y;
    float r = length(uv), seg = TAU / 12.0; float a = atan2(uv.y, uv.x) + u.beat * PI / 48.0; a = abs(gmod(a, seg) - seg * 0.5);
    float2 p = r * float2(cos(a), sin(a)) * (1.0 - 0.07 * b.k);
    float3 col = INK * 1.1;
    for (int i = 0; i < 14; i++) {
        float fi = float(i), h = hash21(float2(fi, floor(u.beat / 16.0))), h2 = hash21(float2(fi, 4.0));
        int v = i % 3; float vol = k.now(v, u.st).y;
        float2 c = float2(fract(h + u.beat * 0.035 * (0.4 + h2)) * 1.9, (h2 * 0.5 - 0.05) * (0.3 + fract(h + u.beat * 0.035 * (0.4 + h2))));
        float2 q = shRot(p - c, u.beat * 0.3 * (h - 0.5) * 2.0 + fi); float s = 0.05 + 0.11 * h2 + 0.05 * vol;
        int kind = i % 4; float d = kind == 0 ? length(q) - s : kind == 1 ? max(abs(q.x), abs(q.y)) - s : kind == 2 ? max(abs(q.x) - s * 2.2, abs(q.y) - s * 0.25) : abs(length(q) - s) - s * 0.22;
        col = mix(col, INK * 0.4, sfAA(d - 0.022, px * 2.0) * 0.6);
        float3 ink = i % 5 == 0 ? RED * 1.5 : i % 5 == 1 ? PAPER * 1.05 : i % 5 == 2 ? RED * 0.7 : i % 5 == 3 ? PAPER * 0.45 : INK * 3.5;
        col = mix(col, ink * (1.0 + 0.5 * vol), sfAA(d, px));
    }
    col = mix(col, PAPER * (1.3 + b.s), sfAA(abs(r - 0.10 - 0.05 * k.now(2, u.st).y) - 0.012, px));
    return epOut(col * (1.0 - 0.25 * smoothstep(0.8, 1.9, r)));
}

// 192. BANDWERK - three wide ribbons winding through each other in depth, each shaped by its voice.
fragment float4 fs_sh_ribbon(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st); float px = 2.0 / u.res.y;
    float3 col = PAPER * 0.66 * (1.0 - 0.18 * dot(uv, uv)); if (fract((uv.x - uv.y) * 7.0 + u.beat * 0.25) < 0.06) col *= 0.82;
    float zbest = -1e5;
    for (int i = 0; i < 9; i++) {
        int v = i % 3; float fi = float(i), vol = 0.0; for (int j = 0; j < 3; j++) vol += k.now(v, u.st - 0.07 * float(j)).y / 3.0;
        float ph = uv.x * (1.5 + 0.25 * float(v)) + u.beat * PI / 8.0 * (v == 1 ? -1.0 : 1.0) + fi * 0.7;
        float y = (float(i / 3) - 1.0) * 0.30 * sin(u.beat * PI / 16.0 + float(i / 3)) + 0.55 * sin(ph + float(v) * TAU / 3.0) * (0.7 + 0.3 * vol);
        float z = cos(ph + float(v) * TAU / 3.0) + 0.05 * fi; float twist = sin(ph * 1.7 + u.beat * 0.5);
        float w = (0.006 + 0.11 * abs(twist)) * (0.75 + 0.5 * vol + 0.2 * b.k) * (1.0 + 0.3 * z);
        float d = abs(uv.y - y) - w; if (d > 0.07) continue;
        float2 sh = float2(0.0, d); if (z > zbest) col *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.07, sh.y)) * step(0.0, d);
        if (d < 0.0 && z > zbest) {
            float side = twist > 0.0 ? 1.0 : 0.0; float3 ink = v == 0 ? (side > 0.5 ? RED * 1.45 : RED * 0.65) : v == 1 ? (side > 0.5 ? INK * 2.4 : INK * 1.0) : (side > 0.5 ? PAPER * 1.25 : PAPER * 0.4);
            float across = (uv.y - y) / w; ink *= 0.62 + 0.45 * (0.3 + 0.7 * abs(twist)) + 0.1 * z; if (abs(abs(across) - 0.72) < 0.07) ink = v == 2 ? RED * 1.3 : PAPER * 1.1;
            col = mix(ink, INK * 0.8, sfAA(-d - px * 1.5, px) * 0.0 + (1.0 - smoothstep(0.0, px * 3.0, -d))); zbest = z;
        }
    }
    return epOut(col);
}

// 193. EREIGNISHORIZONT - a black hole that bends the stars, its disc lit in rings by the notes.
fragment float4 fs_sh_hole(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float an = u.beat * PI / 40.0, el = 0.16 + 0.11 * sin(u.beat * PI / 24.0);
    float3 p = float3(sin(an) * cos(el), sin(el), -cos(an) * cos(el)) * 11.0; float3 d = camRay(uv, p, float3(0.0), 0.12 * sin(u.beat * PI / 32.0), 1.8);
    float3 col = float3(0.0); float a = 0.0; float3 hh = cross(p, d); float h2 = dot(hh, hh); bool eaten = false;
    for (int i = 0; i < 160; i++) {
        float r2 = dot(p, p), r = sqrt(r2); if (r < 1.0) { eaten = true; break; } if (r > 16.0) break;
        float dt = clamp(r * 0.09, 0.05, 0.9); float3 np = p + d * dt; d += -1.5 * h2 * p / (r2 * r2 * r) * dt;
        if (p.y * np.y < 0.0) {
            float3 x = mix(p, np, p.y / (p.y - np.y)); float rr = length(x.xz);
            if (rr > 2.0 && rr < 6.5 && a < 0.98) {
                float th = atan2(x.z, x.x) - u.beat * 2.4 / rr; int v = int(clamp((rr - 2.0) / 1.5, 0.0, 2.0)); float vol = k.now(v, u.st - (rr - 2.0) * 0.05).y;
                float grain = vnoise2(float2(rr * 7.0, th / TAU * 40.0)) * 0.6 + 0.4 * step(0.5, fract(rr * 2.3 - u.beat * 0.5));
                float op = smoothstep(2.0, 2.3, rr) * (1.0 - smoothstep(5.0, 6.5, rr)) * (0.35 + 0.65 * grain);
                float3 ink = mix(PAPER * 1.9, RED * 1.3, smoothstep(2.4, 4.6, rr)) * (0.35 + 0.8 * grain + 0.9 * vol) * (1.0 + 0.45 * sin(atan2(x.z, x.x) + an));
                col += ink * op * (1.0 - a); a += op * (1.0 - a);
            }
        }
        p = np;
    }
    if (!eaten) {
        float3 n = normalize(d); float2 sky = float2(atan2(n.x, n.z) * 28.0, asin(clamp(n.y, -1.0, 1.0)) * 28.0), id = floor(sky); float h = hash21(id);
        float3 bg = INK * 0.5; if (h > 0.93) bg += (h > 0.99 ? RED * 2.0 : PAPER * 1.4) * step(length(fract(sky) - 0.5), 0.12 + 0.12 * b.s * step(0.97, h));
        bg = mix(bg, INK * 2.0, step(0.93, fract(sky.y / 4.0)));
        col += bg * (1.0 - a);
    }
    return epOut(col);
}

// 194. KREISELTANZ - four gimbal rings turning inside one another around a beating core.
static float shGyro(float3 p, float beat, thread int& who) {
    float d = length(p) - 0.42; who = 4;
    for (int i = 0; i < 4; i++) {
        if ((i & 1) == 0) p.xy = shRot(p.xy, beat * PI / 8.0 * (1.0 + float(i) * 0.25)); else p.yz = shRot(p.yz, -beat * PI / 8.0 * (1.0 + float(i) * 0.2));
        float R = 2.35 - 0.45 * float(i); float2 q = float2(length(p.xz) - R, p.y); float2 e = abs(q) - float2(0.07, 0.15); float t = length(max(e, float2(0.0))) + min(max(e.x, e.y), 0.0) - 0.025;
        if (t < d) { d = t; who = i; }
    }
    return d;
}
fragment float4 fs_sh_gyro(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float3 ro = float3(0.0, 0.0, -5.3 + 0.2 * b.k), rd = normalize(float3(uv, 2.1));
    float rr = length(uv), ang = atan2(uv.y, uv.x); float3 col = mix(PAPER * 0.42, INK * 1.2, smoothstep(0.1, 1.5, rr));
    float tick = step(0.82, fract(ang / TAU * 60.0 - u.beat * 0.25)) * step(abs(rr - 0.93), 0.035); col = mix(col, PAPER * 0.9, tick);
    float t = 2.5; int who = 0; bool hit = false;
    for (int i = 0; i < 90 && t < 10.0; i++) { float d = shGyro(ro + rd * t, u.beat, who); if (d < 0.002) { hit = true; break; } t += d * 0.85; }
    if (hit) {
        float3 x = ro + rd * t; const float e = 0.004; int w;
        float3 n = normalize(float3(shGyro(x + float3(e, 0.0, 0.0), u.beat, w), shGyro(x + float3(0.0, e, 0.0), u.beat, w), shGyro(x + float3(0.0, 0.0, e), u.beat, w)) - shGyro(x, u.beat, w));
        float3 l = normalize(float3(-0.5, 0.7, -0.6)); float dif = max(dot(n, l), 0.0), sp = pow(max(dot(reflect(rd, n), l), 0.0), 18.0);
        float vol = k.now(who % 3, u.st).y;
        float3 base = who == 4 ? RED * (1.4 + 1.6 * b.k) : who == 1 || who == 3 ? RED * (1.0 + 0.7 * vol) : PAPER * (0.75 + 0.45 * vol);
        col = base * (0.2 + 0.85 * dif) + PAPER * sp * 1.6; float env = step(0.5, fract(reflect(rd, n).y * 3.0)); col = mix(col, col * 0.55, env * 0.6);
    } else col += RED * 0.5 * exp(-rr * rr * 4.0) * b.s;
    return epOut(col);
}
