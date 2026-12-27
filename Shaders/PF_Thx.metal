// 154-163: ten pictures of ten native AHX modules. Four chip voices: 0 kick, 1 rumble, 2 the line, 3 hats and claps. The
// waveform of every voice at any time comes from the replayer, so the pictures are drawn with the chip's own waves.
struct Th { float kage, kn, cage, hage, bage, qage, qn, qnote, per, k, c, h; };
static Th thOf(thread const Trk& t, float now) {
    Th b; b.kage = t.now(0, now).w; b.kn = t.next(0, now).w; b.bage = t.now(1, now).w; b.qage = t.now(2, now).w; b.qn = t.next(2, now).w; b.qnote = t.next(2, now).z;
    b.hage = t.now(3, now).w; b.per = 60.0 / max(t.head(now).w, 60.0); b.cage = 9.0;
    int h = int(t.head(now).y); for (int i = h - 1; i >= max(h - 40, 0); i--) { float4 e = t.note(i); if (tkRole(e) == 2) { b.cage = now - e.x; break; } }
    b.k = exp(-b.kage * 9.0); b.c = exp(-b.cage * 9.0); b.h = exp(-b.hage * 25.0); return b;
}
static float thLine(float d, float w, float px) { return 1.0 - smoothstep(w, w + px, abs(d)); }

// 154. WELLENBERG - forty-eight waves behind one another, each the chip's own at its moment; they walk towards you.
fragment float4 fs_th_ridges(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st); float px = 2.0 / u.res.y;
    float3 col = INK; float flow = u.beat * 3.0, f = fract(flow), first = floor(flow);
    uv.y += 0.02 * b.k; uv.x *= 1.0 - 0.03 * b.k;
    for (int i = 0; i < 34; i++) {
        float z = float(i) + 1.0 - f, id = first + float(i), s = 3.0 / (2.1 + z * 0.16); int v = int(gmod(id, 4.0));
        float x = uv.x / s; if (abs(x) > 1.6) continue;
        float t = max(u.st - (33.0 - float(i)) * b.per / 3.0 * 0.5, 0.0), vol = k.now(v, t).y, win = exp(-x * x * 2.4);
        float h = k.wave(v, t, x * (v == 1 ? 0.8 : 1.5) + id * 0.13) * win * (0.10 + 0.34 * vol) + 0.012 * vnoise2(float2(x * 24.0, id));
        float y = -0.82 + z * 0.047 + h * s;
        bool red = gmod(id, 16.0) < 1.0;
        if (abs(uv.y - y) < 0.0045 * s + px * 0.8) { col = (red ? RED * 2.2 : PAPER * (0.55 + 0.9 * b.k * step(float(i), 6.0) + 0.5 * vol)) * exp(-z * 0.028); break; }
        if (uv.y < y) { col = (red ? RED * 0.10 : INK * 1.4) * (1.0 + 2.0 * win) ; break; }
    }
    if (uv.y > 0.55) col += RED * smoothstep(0.17 + px, 0.17, length(uv - float2(0.0, 0.76))) * (1.0 + b.c);
    return epOut(col);
}

// 155. WELLENROHR - a tube whose section, slice by slice, is the wave that was playing when that slice was made.
fragment float4 fs_th_tube(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float flow = u.beat * 4.0 + 1.4 * (1.0 - exp(-b.kage * 8.0)) + b.kn * 1.4, f = fract(flow), first = floor(flow);
    float3 col = INK;
    for (int i = 1; i < 44; i++) {
        float z = float(i) - f, id = first + float(i);
        float2 c = float2(sin(id * 0.11 + u.beat * 0.2), cos(id * 0.083)) * 0.9 - float2(sin((first + f) * 0.11 + u.beat * 0.2), cos((first + f) * 0.083)) * 0.9;
        float2 p = uv * z / 3.2 - c * 0.55; float r = length(p); if (r < 0.5) continue;
        float a = atan2(p.y, p.x) / TAU + id * 0.006; int v = int(gmod(floor(id / 4.0), 3.0));
        float R = 1.0 + 0.34 * k.wave(v, max(u.st - float(i) * b.per * 0.12, 0.0), a * (v == 1 ? 3.0 : 6.0));
        if (r > R) {
            float edge = 1.0 - smoothstep(0.02, 0.02 + z * 0.004, r - R);
            float3 face = gmod(id, 8.0) < 1.0 ? RED * 1.1 : gmod(id, 2.0) < 1.0 ? PAPER * 0.55 : INK * 2.0;
            face *= 0.55 + 0.45 * sin(a * TAU * 2.0 + id * 0.2); face = max(face, float3(0.0));
            col = mix(face, PAPER * 1.3, edge) * exp(-z * 0.065) * (1.0 + 1.2 * b.k * exp(-z * 0.1)); break;
        }
    }
    col += RED * 0.6 * exp(-dot(uv, uv) * 60.0) * (0.3 + exp(-b.bage * 6.0));
    return epOut(col);
}

// 156. GITTERWERK - flying down the middle of an endless scaffold of blocks; each kick goes out through it as a shell.
fragment float4 fs_th_lattice(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float z = u.beat * 1.7;
    float3 ro = float3(0.5, 0.5, z), rd = camRay(uv, ro, ro + float3(0.3 * sin(u.beat * 0.17), 0.3 * cos(u.beat * 0.13), 1.0), u.beat * TAU / 64.0 + 0.1 * b.k, 1.0);
    float3 cell = floor(ro), st = sign(rd), inv = 1.0 / max(abs(rd), float3(1e-5));
    float3 side = float3((rd.x > 0.0 ? cell.x + 1.0 - ro.x : ro.x - cell.x) * inv.x, (rd.y > 0.0 ? cell.y + 1.0 - ro.y : ro.y - cell.y) * inv.y, (rd.z > 0.0 ? cell.z + 1.0 - ro.z : ro.z - cell.z) * inv.z);
    float3 col = INK; float shell = b.kage * 22.0;
    for (int i = 0; i < 40; i++) {
        float h = fract(sin(dot(cell, float3(12.9898, 78.233, 37.719))) * 43758.5453);
        if (abs(cell.x) + abs(cell.y) > 1.5 && h > 0.62) {
            float3 mid = cell + 0.5; float d = length(mid - ro), hit = exp(-(d - shell) * (d - shell) * 0.35) * exp(-b.kage * 3.0);
            float sz = 0.16 + 0.28 * fract(h * 7.0) + 0.12 * hit; float3 n;
            float t = wkBox(ro, rd, mid - float3(sz), mid + float3(sz), n);
            if (t < 1e4) {
                float3 x = ro + rd * t, q = abs(x - mid); float edge = step(sz - 0.035, max(min(q.x, q.y), max(min(q.y, q.z), min(q.x, q.z))));
                float3 base = fract(h * 31.0) > 0.93 ? RED * 0.9 : PAPER * 0.5;
                col = base * (0.12 + 0.9 * max(dot(n, normalize(float3(-0.4, 0.7, -0.6))), 0.0) + 0.25 * abs(n.x));
                col = mix(col, INK, edge * 0.8); col += (fract(h * 13.0) > 0.5 ? RED * 2.4 : PAPER * 1.4) * hit;
                col *= exp(-t * 0.085); break;
            }
        }
        if (side.x < side.y && side.x < side.z) { side.x += inv.x; cell.x += st.x; } else if (side.y < side.z) { side.y += inv.y; cell.y += st.y; } else { side.z += inv.z; cell.z += st.z; }
    }
    return epOut(col);
}

// 157. LOCHSTREIFEN - the song punched into tape, floor and ceiling. A hole arrives at the red bar exactly when it sounds.
fragment float4 fs_th_tape(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float3 ro = float3(2.5 * sin(u.beat * TAU / 32.0), 0.0, -4.0), rd = camRay(uv, ro, float3(0.0, 0.0, 6.0), 0.12 * sin(u.beat * TAU / 64.0), 1.15);
    float3 col = INK * 1.5; float ty = (rd.y < 0.0 ? -3.0 - ro.y : 3.0 - ro.y) / (abs(rd.y) < 1e-4 ? 1e-4 : rd.y);
    if (ty > 0.0 && ty < 90.0) {
        float3 x = ro + rd * ty; bool top = rd.y > 0.0; float lane = floor((x.x + 8.0) / 4.0), lx = x.x + 8.0 - lane * 4.0 - 2.0, px = ty * 1.8 / u.res.y;
        if (lane >= 0.0 && lane < 4.0 && abs(lx) < 1.75) {
            int v = int(top ? 3.0 - lane : lane); float speed = 7.0, tm = u.st + x.z / speed;
            col = PAPER * (top ? 0.34 : 0.55) * (0.9 + 0.2 * vnoise2(float2(x.x * 8.0, (x.z + u.st * speed) * 1.5)));
            float sprocket = length(float2(abs(lx) - 1.5, fract((x.z + u.st * speed) * 1.4) / 1.4 - 0.36)); col *= smoothstep(0.09, 0.09 + px, sprocket) * 0.9 + 0.1;
            int h = int(k.head(u.st).y);
            for (int i = max(h - 14, 0); i < h + 40; i++) {
                float4 e = k.note(i); if (e.x < -9.0) break; if (int(e.y) != v) continue;
                float dz = (tm - e.x) * speed; if (abs(dz) > 0.6) continue;
                float nx = v == 0 ? 0.0 : (gmod(e.z, 12.0) - 5.5) * 0.22; float r = v == 0 ? 0.55 : tkRole(e) == 2 ? 0.45 : 0.22;
                float d = v == 0 ? max(abs(lx) - 1.1, abs(dz) - 0.22) : length(float2(lx - nx, dz)) - r;
                float past = step(e.x, u.st), glow = past * exp(-(u.st - e.x) * 4.0);
                col = mix(col, INK * 0.6 + RED * 3.0 * glow, 1.0 - smoothstep(0.0, px, d));
                col += RED * 0.5 * glow * exp(-max(d, 0.0) * 4.0);
            }
            if (abs(x.z) < 0.09 + px * 0.5) col = RED * (2.0 + 3.0 * b.k);
        }
        col = mix(INK * 1.5, col, exp(-ty * 0.03));
    }
    return epOut(col);
}

// 158. SEGMENTE - a wall of seven-segment digits. The big four count the kicks.
static float thDigit(float2 p, int n, float px) {                                // p in -0.5..0.5 by -1..1
    const int mask[10] = {63, 6, 91, 79, 102, 109, 125, 7, 127, 111}; int m = mask[n]; float lit = 0.0;
    float2 c[7] = {float2(0.0, 0.8), float2(0.4, 0.4), float2(0.4, -0.4), float2(0.0, -0.8), float2(-0.4, -0.4), float2(-0.4, 0.4), float2(0.0, 0.0)};
    for (int i = 0; i < 7; i++) {
        if ((m >> i & 1) == 0) continue; float2 q = abs(p - c[i]); bool hor = i == 0 || i == 3 || i == 6; float2 a = hor ? q : q.yx;
        float d = max(a.y - 0.085, (a.x + a.y - 0.37) * 0.707); lit = max(lit, 1.0 - smoothstep(0.0, px, d));
    }
    return lit;
}
fragment float4 fs_th_segments(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st); float px = 2.0 / u.res.y;
    float2 p = uv * (1.0 - 0.04 * b.k); float3 col = INK;
    float2 g = p * float2(14.0, 8.0) + float2(0.0, u.beat * 0.5 * (gmod(floor(p.x * 14.0), 2.0) * 2.0 - 1.0)), id = floor(g), q = fract(g) - 0.5;
    float wave = sin(length(id / float2(14.0, 8.0)) * 9.0 - u.beat * PI);
    int n = int(floor(gmod(hash21(id) * 10.0 + floor(u.beat * 4.0) * step(0.8, hash21(id + 3.0)) + b.kn, 10.0)));
    float small_ = thDigit(q * float2(1.5, 2.6), n, px * 26.0);
    col += (hash21(id + 9.0) > 0.93 ? RED * 1.1 : PAPER * 0.22) * small_ * (0.35 + 0.65 * max(wave, 0.0) + 1.5 * b.c * step(0.7, hash21(id + floor(u.beat))));
    float count = b.kn;
    for (int i = 0; i < 4; i++) {
        float2 o = float2(-0.99 + 0.66 * float(i), 0.0), d = (p - o) / 0.52; int dig = int(gmod(floor((count + 0.5) / (i == 0 ? 1000.0 : i == 1 ? 100.0 : i == 2 ? 10.0 : 1.0)), 10.0));
        float shadow = thDigit(d - float2(0.09, -0.09), dig, px * 8.0), face = thDigit(d, dig, px * 2.0);
        col *= 1.0 - 0.93 * shadow;
        col = mix(col, (i == 3 ? RED * (1.6 + 2.0 * b.k) : PAPER * (0.9 + 0.8 * b.k)), face);
    }
    float bar = step(abs(uv.y + 0.83), 0.035) * step(fract(uv.x * 8.0), 0.86), step16 = floor(gmod(k.head(u.st).x, 16.0));
    float slot = floor((uv.x / (u.res.x / u.res.y) * 0.5 + 0.5) * 16.0); col = mix(col, slot == step16 ? RED * 2.6 : PAPER * (gmod(slot, 4.0) < 1.0 ? 0.4 : 0.1), bar);
    return epOut(col);
}

// 159. WOELBUNG - a flat black and white field that will not stay flat.
fragment float4 fs_th_bulge(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float2 p = uv; float t = u.beat * TAU / 32.0, shade = 1.0, squeeze = 1.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i); float2 c = float2(sin(t * (1.0 + fi * 0.5) + fi * 2.1) * 1.0, cos(t * (1.5 - fi * 0.3) + fi) * 0.55);
        float R = 0.55 + 0.22 * (i == 0 ? exp(-b.kage * 5.0) : i == 1 ? exp(-b.cage * 5.0) : exp(-b.bage * 5.0));
        float2 d = p - c; float r = length(d) / R;
        if (r < 1.0) { float z = sqrt(1.0 - r * r), m = mix(1.0, asin(r) / max(r * 1.5708, 1e-3), 0.95); p = c + d * m; shade *= 0.35 + 0.75 * clamp(dot(normalize(float3(d / R, z)), normalize(float3(-0.5, 0.6, 0.62))), 0.0, 1.0) + 0.2; squeeze *= 1.0 + 1.5 * r * r; }
    }
    float a = 0.2 * sin(t * 0.5); p = float2(cos(a) * p.x - sin(a) * p.y, sin(a) * p.x + cos(a) * p.y) * 9.0 + float2(u.beat * 0.35, 0.0);
    float px = 18.0 / u.res.y * squeeze; float s = sin(p.x * PI) * sin(p.y * PI), x = smoothstep(-px, px, s);
    float2 cell = floor(p); float3 white = PAPER * 0.98;
    if (hash21(cell + floor(b.qn / 4.0)) > 0.93) white = RED * (1.3 + 1.5 * exp(-b.qage * 6.0));
    float3 col = mix(INK, white, x) * shade;
    return epOut(col);
}

// 160. PENDELWERK - twenty-four pendulums, each a little faster than the last; every thirty-two beats they agree again.
fragment float4 fs_th_pendulum(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float cut = gmod(floor(u.beat / 16.0), 3.0);
    float3 ro = cut < 0.5 ? float3(-14.0, 4.5, -6.5) : cut < 1.5 ? float3(0.0, 8.0, -13.0) : float3(-17.0, 1.8, -0.2), ta = cut < 0.5 ? float3(-1.0, 3.0, 0.0) : cut < 1.5 ? float3(0.0, 3.0, 0.0) : float3(0.0, 3.0, 0.0);
    float3 rd = camRay(uv, ro, ta, 0.0, 1.5), l = normalize(float3(-0.35, 0.85, -0.4));
    float3 pos[24]; for (int i = 0; i < 24; i++) { float fi = float(i), an = 0.85 * sin(u.beat * TAU * (10.0 + fi * 0.5) / 32.0), len = 7.5 - fi * 0.13; pos[i] = float3((fi - 11.5) * 1.05, 9.0 - len * cos(an), len * sin(an)); }
    float3 back = mix(INK * 2.0, PAPER * 0.10, smoothstep(-0.3, 0.3, rd.y)) * (1.0 + 2.0 * b.k), col = back;
    float t = 1e5; int what = -1;
    if (rd.y < -0.001) { t = -ro.y / rd.y; what = 24; }
    for (int i = 0; i < 24; i++) { float3 o = ro - pos[i]; float B = dot(o, rd), C = dot(o, o) - 0.27, D = B * B - C; if (D > 0.0) { float h = -B - sqrt(D); if (h > 0.0 && h < t) { t = h; what = i; } } }
    if (what >= 0) {
        float3 x = ro + rd * t, n = what == 24 ? float3(0.0, 1.0, 0.0) : normalize(x - pos[what]); float sh = 1.0;
        for (int i = 0; i < 24; i++) { if (i == what) continue; float3 o = x - pos[i]; float B = dot(o, l), D = B * B - (dot(o, o) - 0.27); if (D > 0.0 && -B - sqrt(D) > 0.0) { sh = 0.0; break; } }
        float3 base = what == 24 ? PAPER * 0.30 * (1.0 - 0.5 * step(0.48, max(abs(fract(x.x / 1.05) - 0.5), abs(fract(x.z / 1.05) - 0.5)))) : (what % 8 == 3 ? RED * 1.1 : PAPER * 0.75);
        col = base * (0.14 + sh * max(dot(n, l), 0.0) * 1.3); if (what < 24) col += PAPER * pow(max(dot(reflect(rd, n), l), 0.0), 30.0) * 1.2 + RED * pow(1.0 - max(dot(n, -rd), 0.0), 3.0) * (0.3 + 2.0 * b.c);
        col = mix(back, col, exp(-t * t * 0.0004));
    }
    float aspect = 1.6 * 2.0 / u.res.y;
    for (int i = 0; i < 24; i++) {                                                // the wires: nearest approach of the ray to each
        float3 a = float3(pos[i].x, 9.0, 0.0), d = pos[i] - a, w = ro - a; float B = dot(rd, d), C = dot(d, d), D0 = dot(rd, w), E = dot(d, w), den = C - B * B;
        float s = clamp((E - B * D0) / max(den, 1e-4), 0.0, 0.93), tr = max(B * s - D0, 0.0); float dist = length(w + rd * tr - d * s);
        if (tr < t) col = mix(col, PAPER * 0.6, (1.0 - smoothstep(0.012, 0.012 + tr * aspect * 0.5, dist)) * 0.8);
    }
    return epOut(col);
}

// 161. KREISEL - nine rings inside one another, each on its own axis, all snapping on with the kick.
fragment float4 fs_th_gyro(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float an = u.beat * 0.09, zoom = gmod(floor(u.beat / 8.0), 3.0);
    float3 ro = float3(sin(an), 0.35 * sin(an * 1.7), -cos(an)) * (zoom < 0.5 ? 17.0 : zoom < 1.5 ? 11.0 : 24.0), rd = camRay(uv, ro, float3(0.0), 0.0, 1.5), l = normalize(float3(-0.5, 0.7, -0.5));
    float snap = b.kn + 1.0 - exp(-b.kage * 10.0);
    float3 col = INK * 1.4 + PAPER * 0.05 * exp(-dot(uv, uv) * 1.5) * (1.0 + 3.0 * b.k); float best = 1e5;
    { float B = dot(ro, rd), R = 1.0 + 0.5 * exp(-b.bage * 5.0), D = B * B - (dot(ro, ro) - R * R); if (D > 0.0) { best = -B - sqrt(D); float3 n = normalize(ro + rd * best); col = RED * (0.3 + 1.4 * max(dot(n, l), 0.0)) + PAPER * pow(max(dot(reflect(rd, n), l), 0.0), 20.0); } }
    for (int i = 0; i < 9; i++) {
        float fi = float(i), a1 = snap * 0.19 * (1.0 + gmod(fi, 3.0)) * (gmod(fi, 2.0) * 2.0 - 1.0) + fi * 0.7, a2 = u.beat * 0.07 * (fi - 4.0) + fi;
        float3 n = float3(sin(a1) * cos(a2), sin(a1) * sin(a2), cos(a1)); float den = dot(n, rd); if (abs(den) < 1e-3) continue;
        float R = 2.0 + fi * 0.78;
        for (int f = 0; f < 2; f++) {                                              // two faces, a little apart: the ring has thickness
            float t = (float(f) * 0.24 - 0.12 - dot(n, ro)) / den; if (t <= 0.0 || t >= best) continue;
            float3 x = ro + rd * t; float r = length(x - n * dot(n, x)); if (abs(r - R) > 0.24) continue;
            float3 e1 = normalize(cross(n, abs(n.y) < 0.9 ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0))), e2 = cross(n, e1); float a = atan2(dot(x, e2), dot(x, e1)) / TAU;
            float teeth = step(0.5, fract(a * (12.0 + 6.0 * fi) + snap * 0.1));
            float3 base = i % 4 == 2 ? RED * 1.2 : PAPER * (0.45 + 0.35 * teeth);
            base = mix(base, INK, thLine(abs(r - R) - 0.12, 0.012, 0.012));
            col = base * (0.18 + 1.1 * abs(dot(n, l))) * (1.0 + (i == int(gmod(b.kn, 9.0)) ? 1.6 * b.k : 0.0)); best = t;
        }
    }
    return epOut(col);
}

// 162. RASTERPUNKT - one solid at a time, printed in coarse dots on a slanted screen.
static float thSolid(float3 p, float kind) {
    if (kind < 0.5) { float2 q = float2(length(p.xz) - 1.25, p.y); return length(q) - 0.5; }
    if (kind < 1.5) { float3 q = abs(p) - float3(0.95); return length(max(q, float3(0.0))) + min(max(q.x, max(q.y, q.z)), 0.0) - 0.12; }
    if (kind < 2.5) return (abs(p.x) + abs(p.y) + abs(p.z) - 1.9) * 0.577;
    return (length(p) - 1.35 - 0.22 * sin(5.0 * p.x) * sin(5.0 * p.y) * sin(5.0 * p.z)) * 0.6;
}
fragment float4 fs_th_halftone(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float an = 0.26 + 0.78 * floor(b.kn / 16.0), cs = cos(an), sn = sin(an), n = 24.0 - 4.0 * b.k;
    float2 r = float2(cs * uv.x - sn * uv.y, sn * uv.x + cs * uv.y) * n, id = floor(r), f = fract(r) - 0.5;
    float2 c = (id + 0.5) / n, p = float2(cs * c.x + sn * c.y, -sn * c.x + cs * c.y);
    float kind = gmod(floor(u.beat / 8.0), 4.0), a = u.beat * 0.29, e = u.beat * 0.19;
    float3 ro = float3(0.0, 0.0, -4.2), rd = normalize(float3(p * (1.0 - 0.12 * b.k), 2.5)); float t = 2.0; float3 q = float3(0.0); bool hit = false;
    for (int i = 0; i < 36; i++) { float3 x = ro + rd * t; x.xz = float2(cos(a) * x.x - sin(a) * x.z, sin(a) * x.x + cos(a) * x.z); x.yz = float2(cos(e) * x.y - sin(e) * x.z, sin(e) * x.y + cos(e) * x.z); float d = thSolid(x, kind); if (d < 0.004) { q = x; hit = true; break; } t += d; if (t > 7.0) break; }
    float lum = 0.06 + 0.10 * smoothstep(1.2, 0.2, abs(length(p) - 1.0 - b.kage * 2.0)) * exp(-b.kage * 3.0);
    if (hit) { float3 nrm = normalize(float3(thSolid(q + float3(0.01, 0.0, 0.0), kind), thSolid(q + float3(0.0, 0.01, 0.0), kind), thSolid(q + float3(0.0, 0.0, 0.01), kind)) - thSolid(q, kind));
        float3 l = float3(-0.5, 0.65, -0.55); l.xz = float2(cos(a) * l.x - sin(a) * l.z, sin(a) * l.x + cos(a) * l.z); l.yz = float2(cos(e) * l.y - sin(e) * l.z, sin(e) * l.y + cos(e) * l.z); lum = 0.07 + 0.95 * pow(max(dot(nrm, normalize(l)), 0.0), 1.4); }
    float rad = 0.70 * sqrt(clamp(lum, 0.0, 1.0)), px = n * 2.0 / u.res.y, dotv = 1.0 - smoothstep(rad - px, rad + px, length(f));
    float3 ink = hit && lum > 0.9 ? RED * 1.5 : PAPER;
    float3 col = mix(INK, ink, dotv); col = mix(col, RED * 0.8, b.c * 0.35 * dotv);
    return epOut(col);
}

// 163. SPIEGELSAAL - the chip's waves in a kaleidoscope; a clap changes how many mirrors there are.
fragment float4 fs_th_mirror(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Th b = thOf(k, u.st);
    float sides = 6.0 + 2.0 * gmod(floor(u.beat / 4.0), 4.0), r = length(uv) * (1.0 - 0.1 * b.k), a = atan2(uv.y, uv.x) + u.beat * 0.06;
    float w = TAU / sides; a = abs(gmod(a, w) - w * 0.5); float2 p = float2(cos(a), sin(a)) * r; float px = 2.0 / u.res.y;
    float3 col = INK;
    float2 g = p * 3.0 - float2(u.beat * 0.45, 0.0), id = floor(g), f = fract(g); if (hash21(id) > 0.5) f.x = 1.0 - f.x;
    float tri = step(f.x + f.y, 1.0), h = hash21(id + tri * 7.0 + floor(b.qn / 8.0));
    col = h > 0.86 ? RED * (0.5 + 1.2 * exp(-b.qage * 5.0)) : h > 0.55 ? PAPER * 0.34 : INK * 1.6;
    col = mix(col, INK * 0.5, thLine(f.x + f.y - 1.0, 0.02, px * 4.0));
    for (int v = 0; v < 3; v++) {
        float R = 0.34 + 0.34 * float(v), vol = k.now(v, u.st).y;
        float d = r - R - k.wave(v, u.st, a / w * 4.0 + float(v) * 0.3) * (0.03 + 0.13 * vol);
        col = mix(col, INK, thLine(d, 0.04, px));
        col = mix(col, v == 1 ? RED * 2.4 : PAPER * (1.0 + 0.8 * vol), thLine(d, 0.009 + 0.012 * vol, px));
    }
    float ring = r - b.kage * 2.6; col += PAPER * exp(-ring * ring * 500.0) * exp(-b.kage * 3.0) * 1.4;
    col = mix(col, RED * (1.2 + 2.0 * b.k), 1.0 - smoothstep(0.07, 0.07 + px, r + 0.02 * cos(a * sides)));
    return epOut(col * (1.0 - 0.45 * smoothstep(0.8, 1.9, length(uv))));
}
