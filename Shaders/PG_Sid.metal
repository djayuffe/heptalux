// 164-173: ten pictures of ten three-voice SID tunes. Voice 0 drums and bass, 1 chord arpeggios and hats, 2 the lead.
// Waveforms, pitches and envelopes are those of the emulated chip.
struct Sf { float kick, snare, hat, lead, note, per, k, s; int drum; };
static Sf sfOf(thread const Trk& t, float now) {
    Sf b; b.kick = 9.0; b.snare = 9.0; b.hat = 9.0; b.per = 60.0 / max(t.head(now).w, 60.0); b.lead = t.now(2, now).w; b.note = t.next(2, now).z;
    int h = int(t.head(now).y); for (int i = h - 1; i >= max(h - 40, 0); i--) { float4 e = t.note(i); int r = tkRole(e); float a = now - e.x; if (r == 1) b.kick = min(b.kick, a); else if (r == 2) b.snare = min(b.snare, a); else if (r == 3 || r == 4) b.hat = min(b.hat, a); }
    b.k = exp(-b.kick * 9.0); b.s = exp(-b.snare * 9.0); b.drum = h; return b;
}
static float sfAA(float d, float px) { return 1.0 - smoothstep(-px, px, d); }
static float sfGlyph(int c, int x, int y) {                                     // letter c of A..Z (0 = space), 5 by 6
    const uint32_t F[27] = {0,488177201,1025459774,520634895,1025033790,1057964575,1057964560,520865327,589284913,1044517023,235963950,590236209,554189343,599442993,597347889,488162862,1025047056,488166989,1025047121,520553534,1044516996,588826158,588818756,588830577,581046609,581046404,1042424351};
    return x < 0 || x > 4 || y < 0 || y > 5 ? 0.0 : float(F[c] >> uint32_t((5 - y) * 5 + 4 - x) & 1u);
}
static int sfScroll(int i) { const int T[102] = {8,5,16,20,1,12,21,24,0,0,20,8,18,5,5,0,22,15,9,3,5,19,0,15,14,5,0,3,8,9,16,0,14,15,0,19,1,13,16,12,5,19,0,0,5,22,5,18,25,0,23,1,22,5,0,15,14,0,20,8,9,19,0,6,12,1,7,0,9,19,0,16,12,1,25,5,4,0,2,25,0,20,8,5,0,19,9,4,0,0,20,21,18,14,0,9,20,0,21,16,0,0}; return T[i % 102]; }
static int sfWord(int w, int i) { const int T[100] = {8,5,16,20,1,12,21,24,0,0,20,8,18,5,5,0,0,0,0,0,22,15,9,3,5,19,0,0,0,0,15,14,5,0,3,8,9,16,0,0,14,15,0,19,1,13,16,12,5,19,16,21,12,19,5,0,19,1,23,0,1,14,4,0,14,15,9,19,5,0,20,21,18,14,0,9,20,0,21,16,16,12,1,25,0,12,15,21,4,0,14,5,22,5,18,0,19,20,15,16}; return T[(w % 10) * 10 + i]; }

// 164. KUPFERBALKEN - three square bars, one a voice, wrung like wet cloth by their own waves.
fragment float4 fs_sf_twist(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st); float px = 2.0 / u.res.y;
    float3 col = INK * (1.0 + 0.8 * step(0.5, fract(uv.y * 9.0 - u.beat * 0.5)));
    for (int v = 0; v < 3; v++) {
        float fv = float(v), vol = k.now(v, u.st).y, t = u.st - (uv.y + 1.0) * b.per * 0.5;
        float cx = (fv - 1.0) * 1.05 + 0.16 * sin(u.beat * PI * 0.25 + uv.y * 2.0 + fv * 2.1) + 0.10 * k.wave(v, max(t, 0.0), uv.y * 0.7) * vol;
        float w = 0.27 + 0.07 * vol + (v == 0 ? 0.08 * b.k : 0.0), a = u.beat * PI * 0.25 * (v == 1 ? -1.0 : 1.0) + uv.y * (1.6 + 1.4 * sin(u.beat * PI / 8.0 + fv)) + fv;
        float x = uv.x - cx;
        float sh = x - 0.09; if (abs(sh) < w * 1.15) col *= 0.45;
        float px0[4]; for (int i = 0; i < 4; i++) px0[i] = w * sin(a + float(i) * PI * 0.5);
        for (int i = 0; i < 4; i++) {
            float l = px0[i], r = px0[(i + 1) & 3]; if (l >= r || x < l || x >= r) continue;
            float lit = (r - l) / (w * 1.415), edge = min(x - l, r - x);
            float3 base = (i & 1) == 0 ? (v == 1 ? RED * 1.5 : PAPER * 0.95) : (v == 1 ? PAPER * 0.6 : v == 2 ? RED * 0.9 : PAPER * 0.45);
            float grain = 0.9 + 0.2 * step(0.5, fract(uv.y * 40.0 + float(i) * 0.5));
            col = base * (0.12 + 1.05 * lit * lit) * grain; col = mix(INK, col, smoothstep(0.004, 0.004 + px * 1.5, edge));
        }
    }
    return epOut(col * (1.0 + 0.25 * b.s));
}

// 165. LAUFSCHRIFT - the scroller, on a flag the size of the hall. The lead makes the wind.
fragment float4 fs_sf_flag(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float3 col = INK * (1.0 + 1.5 * exp(-dot(uv, uv)));
    float amp = 0.10 + 0.12 * k.now(2, u.st).y;
    float phase = uv.x * 2.6 - u.beat * PI * 0.5, wave = sin(phase) + 0.35 * sin(phase * 2.3 + 1.0) + 0.5 * k.wave(2, u.st, uv.x * 0.5) * k.now(2, u.st).y;
    float slope = cos(phase) + 0.8 * cos(phase * 2.3 + 1.0);
    float2 p = float2(uv.x, uv.y - amp * wave - 0.03 * b.k);
    float shade = 0.72 - 0.34 * slope;
    if (abs(p.y) < 0.60) {
        float gx = p.x / 0.085 + u.st * 9.0, gy = (0.27 - p.y) / 0.09;
        float cell = floor(gx / 6.0); int ch = sfScroll(int(cell)); int x = int(floor(gx - cell * 6.0)), y = int(floor(gy));
        float on = sfGlyph(ch, x, y); float2 f = fract(float2(gx, gy)) - 0.5;
        float shadow = sfGlyph(sfScroll(int(floor((gx - 0.8) / 6.0))), int(floor(gmod(gx - 0.8, 6.0))), int(floor(gy - 0.8)));
        col = PAPER * 0.86 * (1.0 - 0.6 * shadow);
        if (on > 0.5) col = INK * (1.0 + 2.0 * step(0.34, max(abs(f.x), abs(f.y))));
        float stripe = abs(abs(p.y) - 0.47); if (stripe < 0.06) col = RED * (1.3 + 1.5 * (p.y > 0.0 ? b.k : b.s));
        col *= shade * (0.94 + 0.06 * sin(p.x * 260.0) * sin(p.y * 260.0));
    } else {
        float row = floor((uv.y + 1.0) * 12.0); float t = fract(uv.x * 0.35 + u.st * (0.3 + 0.4 * hash21(float2(row, 2.0))) + hash21(float2(row, 7.0)));
        col += PAPER * 0.14 * step(0.86, t) * step(abs(fract((uv.y + 1.0) * 12.0) - 0.5), 0.05);
    }
    return epOut(col);
}

// 166. PLATINE - the board the chip sits on. Each voice sends its pulses down its own bus to the filter and out.
fragment float4 fs_sf_board(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float zoom = 1.0 - 0.16 * sin(u.beat * PI / 16.0), a = 0.09 * sin(u.beat * PI / 32.0);
    float2 p = float2(cos(a) * uv.x - sin(a) * uv.y, sin(a) * uv.x + cos(a) * uv.y) * zoom; float px = 2.0 * zoom / u.res.y;
    float2 g = p * 11.0, id = floor(g), f = fract(g) - 0.5;
    float h = hash21(id); float3 col = INK * 1.5;
    float tr = h < 0.33 ? abs(f.x) : h < 0.66 ? abs(f.y) : abs(length(f - 0.5 * float2(h < 0.83 ? 1.0 : -1.0, 1.0)) - 0.5);
    col = mix(col, INK * 3.6, sfAA(tr - 0.05, px * 11.0)); col = mix(col, PAPER * 0.22, sfAA(abs(length(f) - 0.16) - 0.05, px * 11.0) * step(0.9, hash21(id + 4.0)));
    for (int v = 0; v < 3; v++) {
        float fv = float(v), y0 = 0.56 - fv * 0.56;
        for (int l = 0; l < 4; l++) {
            float off = (float(l) - 1.5) * 0.034, x = p.x;
            float y = x < -0.45 ? y0 + off : x < 0.05 ? mix(y0 + off, off * 0.9 + y0 * 0.28, smoothstep(-0.45, 0.05, x)) : off * 0.9 + y0 * 0.28;
            if (x < -1.3 || x > 0.62) continue;
            float d = abs(p.y - y); float t = u.st - (x + 1.3) * 0.22 - float(l) * 0.008;
            float sig = k.now(v, max(t, 0.0)).y; float dash = step(0.5, fract((x - u.st * 1.7) * (6.0 + fv * 3.0) + float(l) * 0.31));
            col = mix(col, v == 1 ? RED * (0.35 + 2.6 * sig * dash) : PAPER * (0.16 + 1.25 * sig * dash), sfAA(d - 0.010, px));
        }
        float2 q = p - float2(-1.42, y0); float box = max(abs(q.x) - 0.2, abs(q.y) - 0.2);
        col = mix(col, INK * 0.6, sfAA(box, px)); col = mix(col, PAPER * 0.6, sfAA(abs(box) - 0.006, px));
        if (box < -0.03) { float s = k.wave(v, u.st, q.x * 2.6) * 0.12 * (0.2 + k.now(v, u.st).y); col = mix(col, v == 1 ? RED * 2.2 : PAPER * 1.5, sfAA(abs(q.y - s) - 0.008, px)); }
    }
    float2 q = p - float2(0.95, 0.0); float box = max(abs(q.x) - 0.36, abs(q.y) - 0.30);
    float pins = max(abs(q.y) - 0.36, abs(fract(q.x * 12.0) - 0.5) / 12.0 - 0.018); pins = max(pins, abs(q.x) - 0.34);
    col = mix(col, PAPER * 0.55, sfAA(pins, px)); col = mix(col, INK * 0.7, sfAA(box, px)); col = mix(col, PAPER * 0.3, sfAA(abs(box + 0.03) - 0.004, px));
    const int NAME[7] = {19, 9, 4, 0, 0, 0, 0};
    float2 t = float2((q.x + 0.2) / 0.024, (0.07 - q.y) / 0.024); int c = int(floor(t.x / 6.0));
    if (c >= 0 && c < 3) col = mix(col, PAPER * (0.8 + 1.6 * b.k), sfGlyph(NAME[c], int(floor(gmod(t.x, 6.0))), int(floor(t.y))) * 0.95);
    col = mix(col, RED * (0.4 + 3.0 * b.s), sfAA(length(q - float2(0.27, -0.2)) - 0.035, px));
    if (p.x > 1.31) { float loud = k.head(u.st).z; float y = k.wave(0, u.st, p.x) * 0.1 + k.wave(2, u.st, p.x * 1.3) * 0.1; col = mix(col, PAPER * 1.8, sfAA(abs(p.y - y * (0.5 + 3.0 * loud)) - 0.012, px)); }
    return epOut(col);
}

// 167. SPIELWALZE - a music box drum pinned with the tune itself; the comb rings where a pin reaches it.
fragment float4 fs_sf_drum(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st); float px = 2.0 / u.res.y;
    float3 col = INK * 1.3; const float R = 0.82; float y = uv.y - 0.06, W = 1.55;
    if (abs(y) < R && abs(uv.x) < W) {
        float an = asin(clamp(y / R, -1.0, 1.0)), lit = cos(an), when = u.st + (an + 0.75) * 0.9;
        float lane = (uv.x + W) / (2.0 * W) * 48.0, stripe = 0.93 + 0.07 * step(0.5, fract(lane * 0.5));
        col = PAPER * (0.08 + 0.55 * lit * lit) * stripe * (0.94 + 0.12 * vnoise2(float2(uv.x * 160.0, when * 3.0)));
        float beats = fract(when / b.per); col = mix(col, lit * (gmod(floor(when / b.per), 4.0) < 1.0 ? RED * 0.9 : INK * 1.5), 1.0 - smoothstep(0.012, 0.03, min(beats, 1.0 - beats) * b.per));
        int h = int(k.head(u.st).y);
        for (int i = max(h - 16, 0); i < h + 40; i++) {
            float4 e = k.note(i); if (e.x < -9.0) break; int r = tkRole(e);
            float a = (e.x - u.st) / 0.9 - 0.75; if (a > 1.45 || a < -1.45) continue;
            float lx = r >= 1 && r <= 4 ? float(r - 1) * 2.0 + 1.0 : 9.0 + gmod(e.z, 38.0);
            float x = (lx / 48.0) * 2.0 * W - W, py = R * sin(a); float2 d = float2(uv.x - x, y - py); float c = cos(a), rad = 0.042 + 0.010 * float(r >= 5);
            float2 sd = d - float2(0.02, -0.035 * c);
            col = mix(col, col * 0.3, sfAA(length(sd / float2(1.0, max(c, 0.2))) - rad, px * 2.0));
            float pin = length(d / float2(1.0, max(c, 0.25))) - rad, past = step(e.x, u.st), hot = past * exp(-(u.st - e.x) * 6.0);
            col = mix(col, (r == 7 ? RED * 1.6 : r < 5 ? PAPER * 0.9 : INK * 1.2) * (0.3 + 0.9 * c) + RED * 3.0 * hot, sfAA(pin, px));
        }
        col *= smoothstep(W, W - 0.05, abs(uv.x));
    }
    float combY = -0.62, tooth = floor((uv.x + W) / (2.0 * W) * 48.0), tx = fract((uv.x + W) / (2.0 * W) * 48.0);
    if (abs(uv.x) < W && uv.y < combY + 0.02 && uv.y > -0.98) {
        float ring = 0.0; int h = int(k.head(u.st).y);
        for (int i = h - 1; i >= max(h - 12, 0); i--) { float4 e = k.note(i); int r = tkRole(e); float lx = r >= 1 && r <= 4 ? float(r - 1) * 2.0 + 1.0 : 9.0 + gmod(e.z, 38.0); if (abs(floor(lx) - tooth) < 0.5) ring = max(ring, exp(-(u.st - e.x) * 4.0)); }
        float shake = sin(u.st * 190.0 + tooth) * ring * 0.18 * (combY - uv.y) * 6.0;
        float len = 0.36 - 0.18 * tooth / 48.0, in_ = step(abs(tx - 0.5 - shake), 0.36) * step(combY - len, uv.y);
        float3 steel = PAPER * (0.45 + 0.5 * (1.0 - abs(tx - 0.5 - shake) * 2.0)) + RED * 2.6 * ring;
        col = mix(col, steel, in_); if (uv.y < combY - 0.36) col = PAPER * 0.24;
    }
    if (abs(abs(uv.x) - W - 0.06) < 0.05 && abs(y) < R + 0.08) col = RED * (0.8 + 1.4 * b.k) * (0.5 + 0.5 * step(0.5, fract((y - u.st * 0.9) * 8.0)));
    return epOut(col);
}

// 168. FALLBLATT - a departure board. Every two bars a new word falls into place, letter after letter.
fragment float4 fs_sf_flaps(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st); float aspect = u.res.x / u.res.y;
    float2 p = float2(uv.x / aspect * 0.5 + 0.5, uv.y * 0.5 + 0.5);
    float2 g = p * float2(10.0, 5.0), id = floor(g), f = fract(g); float3 col = INK * 0.5;
    float2 px = float2(10.0 / u.res.x, 5.0 / u.res.y) * 1.5;
    if (p.x >= 0.0 && p.x < 1.0 && f.x > 0.04 && f.x < 0.96 && f.y > 0.04 && f.y < 0.96) {
        int col_ = int(id.x), rowi = int(id.y);
        float page = floor(u.beat / 8.0), since = (u.beat - page * 8.0) * b.per;
        float delay = float(col_) * 0.05 + float(4 - rowi) * 0.11 + 0.03 * hash21(id);
        int want = rowi == 2 ? sfWord(int(page), col_) : 0, had = rowi == 2 ? sfWord(int(page) + 9, col_) : 0;
        float flips = 9.0 + floor(hash21(id + page) * 5.0), pr = (since - delay) / 0.07; float n = floor(clamp(pr, 0.0, flips)), fr = pr < 0.0 || pr >= flips ? 1.0 : fract(pr);
        if (rowi == 3 || rowi == 1) { int next_ = sfWord(int(page) + (rowi == 3 ? 9 : 1), col_); n = flips; pr = flips; fr = 1.0; had = next_; want = next_; }
        else if (rowi != 2) { float wv = k.now(rowi < 2 ? rowi : 2, u.st - abs(float(col_) - 4.5) * 0.03).y; n = 0.0; fr = 1.0; had = 0; want = 0; if (rowi == 0 || rowi == 4) { fr = 1.0 - exp(-b.hat * 10.0) * step(0.6, hash21(id + float(b.drum))); } if (fract(float(col_) * 0.1 + 0.05) < wv * 0.9) want = 27; }
        int cur = pr >= flips ? want : n < 0.5 ? had : 1 + int(gmod(n * 7.0 + float(col_ * 3), 26.0)), prev = pr >= flips ? want : n < 1.5 ? had : 1 + int(gmod((n - 1.0) * 7.0 + float(col_ * 3), 26.0));
        bool top = f.y > 0.5; float flap = fr;                                     // the new top is uncovered as the old flap falls
        int show = cur; float squash = 1.0;
        if (flap < 0.5) { if (!top) show = prev; else { squash = 1.0 - flap * 2.0; if (f.y - 0.5 < 0.46 * squash) show = prev; else squash = 1.0; } }
        else if (flap < 1.0 && !top) { squash = (flap - 0.5) * 2.0; if (0.5 - f.y > 0.46 * squash) { show = prev; squash = 1.0; } }
        float yy = 0.5 + (f.y - 0.5) / max(squash, 0.05);
        float3 face = INK * (top ? 2.6 : 2.0); float dim = rowi == 1 || rowi == 3 ? 0.28 : 1.0;
        bool block = show == 27; float2 t = float2((f.x - 0.17) / 0.66 * 5.0, (0.86 - yy) / 0.72 * 6.0);
        float on = block ? step(0.14, f.x) * step(f.x, 0.86) * step(0.12, yy) * step(yy, 0.88) : sfGlyph(show, int(floor(t.x)), int(floor(t.y)));
        float3 ink = block ? (rowi == 2 ? PAPER : rowi < 2 ? RED * 1.6 : PAPER * 0.8) : PAPER * (1.05 + 0.8 * b.s);
        col = mix(face, ink * dim, on) * (0.35 + 0.65 * clamp(squash, 0.0, 1.0));
        col *= 1.0 - 0.75 * (1.0 - smoothstep(0.0, px.y * 2.0, abs(f.y - 0.5)));
        if (rowi == 2 && f.y < 0.08) col = RED * (1.2 + 2.0 * b.k);
    }
    return epOut(col);
}

// 169. HOEHENZUG - flying low over country raised by the tune: the further off, the longer ago.
static float sfGround(thread const Trk& k, float2 p, float now) {
    float t = max(now - (p.y - now * 6.0) / 9.0 * 0.9, 0.0); int v = int(clamp(floor((p.x + 9.0) / 6.0), 0.0, 2.0));
    float x = fract((p.x + 9.0) / 6.0), edge = sin(x * PI), step_ = t * 8.0, vol = mix(k.now(v, floor(step_) / 8.0).y, k.now(v, (floor(step_) + 1.0) / 8.0).y, smoothstep(0.0, 1.0, fract(step_)));
    float valley = smoothstep(0.3, 2.4, abs(p.x));
    return (vnoise2(p * 0.45) * 1.5 + vnoise2(p * 1.3) * 0.45) * valley + edge * edge * vol * (1.6 + 0.35 * (k.wave(v, now, x - 0.03) + k.wave(v, now, x) + k.wave(v, now, x + 0.03))) * (0.35 + 0.65 * valley);
}
fragment float4 fs_sf_ridge(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float z = u.st * 6.0; float3 ro = float3(1.6 * sin(u.beat * PI / 16.0), 4.2 - 0.25 * b.k, z), rd = normalize(float3(uv.x + 0.12 * sin(u.beat * PI / 16.0 + 1.0), uv.y - 0.22, 1.35));
    float t = 0.5, prev = 0.5; float3 col = PAPER * 0.55 * (0.45 + 0.55 * smoothstep(0.5, -0.05, rd.y)) ;
    float sun = length(uv - float2(0.0, 0.42)); if (sun < 0.34) { float cut = step(0.28, fract((uv.y - u.st * 0.06) * 14.0)); col = mix(col, RED * (1.5 + 0.8 * b.s), sfAA(sun - 0.34, 2.0 / u.res.y) * (uv.y > 0.40 ? 1.0 : cut)); }
    float3 sky = col; bool hit = false;
    for (int i = 0; i < 80 && t < 48.0; i++) { float3 x = ro + rd * t; float d = x.y - sfGround(k, x.xz, u.st); if (d < 0.0) { hit = true; break; } prev = t; t += max(d * 0.42, 0.04 + t * 0.008); }
    if (hit) {
        for (int i = 0; i < 4; i++) { float m = 0.5 * (prev + t); float3 x = ro + rd * m; if (x.y < sfGround(k, x.xz, u.st)) t = m; else prev = m; }
        float3 x = ro + rd * t; float hgt = sfGround(k, x.xz, u.st), e = 0.12;
        float3 n = normalize(float3(hgt - sfGround(k, x.xz + float2(e, 0.0), u.st), e, hgt - sfGround(k, x.xz + float2(0.0, e), u.st)));
        float lit = max(dot(n, normalize(float3(-0.6, 0.55, 0.45))), 0.0), line = 1.0 - smoothstep(0.0, 0.05 + t * 0.006, abs(fract(hgt * 2.2) - 0.5) / 2.2);
        col = mix(INK * 1.2, PAPER * 0.75, lit * lit); col = mix(col, hgt > 2.4 ? RED * 1.9 : INK * 0.6, line * 0.85);
        col = mix(sky, col, exp(-t * t * 0.0011));
    }
    return epOut(col);
}

// 170. FADENSPIEL - three skeins of thread on one wheel of nails; each voice's pitch decides how its thread is wound.
fragment float4 fs_sf_string(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st); float px = 2.0 / u.res.y;
    float3 col = PAPER * 0.82 * (0.93 + 0.07 * vnoise2(uv * 90.0)) * (1.0 - 0.18 * dot(uv, uv) * 0.4);
    float scale = 1.0 - 0.05 * b.k; float2 p = uv / scale;
    for (int v = 0; v < 3; v++) {
        float fv = float(v), vol = k.now(v, u.st).y, mul = 2.0 + floor(gmod(k.next(v, u.st).z, 7.0)) + fv, R = v == 0 ? 0.95 : v == 1 ? 0.70 : 0.46;
        float spin = u.beat * PI / 16.0 * (v == 1 ? -1.0 : 1.0);
        float cover = 0.0;
        for (int i = 0; i < 60; i++) {
            float a0 = float(i) / 60.0 * TAU + spin, a1 = float(i) * mul / 60.0 * TAU + spin;
            float2 a = R * float2(cos(a0), sin(a0)), c = R * float2(cos(a1), sin(a1)), d = c - a, q = p - a;
            float dd = dot(d, d); if (dd < 1e-5) continue; float h = clamp(dot(q, d) / dd, 0.0, 1.0);
            float2 n = q - d * h; n += float2(-d.y, d.x) / sqrt(dd) * sin(h * PI) * k.wave(v, u.st, h * 2.0 + float(i) * 0.03) * 0.012 * vol;
            cover += 1.0 - smoothstep(0.0012, 0.0012 + px * 1.2, length(n));
        }
        float3 ink = v == 1 ? RED * 0.95 : INK * (v == 2 ? 2.0 : 0.8);
        col = mix(col, ink, 1.0 - exp(-cover * (0.45 + 0.75 * vol)));
        float ang = atan2(p.y, p.x) - spin, near = length(p - R * float2(cos(floor(ang / TAU * 60.0 + 0.5) / 60.0 * TAU + spin), sin(floor(ang / TAU * 60.0 + 0.5) / 60.0 * TAU + spin)));
        col = mix(col, INK, sfAA(near - 0.011, px));
    }
    col = mix(col, RED * (1.1 + 2.0 * b.s), sfAA(length(p) - 0.05 - 0.05 * b.s, px));
    return epOut(col);
}

// 171. DOMINOTAG - ranks of dominoes. A wave of falling runs out from the middle on every beat, and they stand up again.
fragment float4 fs_sf_domino(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float an = u.beat * 0.05 + 0.5;
    float3 ro = float3(sin(an) * 11.0, 7.0, -cos(an) * 11.0), rd = camRay(uv, ro, float3(0.0, -0.5, 0.0), 0.0, 1.7), l = normalize(float3(-0.45, 0.8, 0.35));
    float3 col = INK * 1.2; float tf = rd.y < -0.001 ? -ro.y / rd.y : 1e4, best = tf; float3 nb = float3(0.0, 1.0, 0.0); float ring = -1.0;
    float bphase = fract(u.beat), front = bphase * 14.0;
    for (int zi = -6; zi <= 6; zi++) for (int xi = -8; xi <= 8; xi++) {
        float3 c = float3(float(xi) * 0.95, 0.0, float(zi) * 1.15);
        float3 oc = float3(c.x, 0.6, c.z) - ro; float bq = dot(oc, rd); if (dot(oc, oc) - bq * bq > 1.7) continue;
        float r = length(c.xz), dt = (front - r) * b.per / 14.0, fall = dt > 0.0 ? smoothstep(0.0, 0.09, dt) * (1.0 - smoothstep(0.2, 0.42, dt)) : 0.0;
        float a = fall * 1.25, ca = cos(a), sa = sin(a); float2 dir = r > 0.01 ? c.xz / r : float2(1.0, 0.0);
        float3 X = float3(dir.x, 0.0, dir.y), Z = float3(-dir.y, 0.0, dir.x), up = X * sa + float3(0.0, 1.0, 0.0) * ca, side = X * ca - float3(0.0, 1.0, 0.0) * sa;
        float3 o = ro - c, lo = float3(dot(o, side), dot(o, up), dot(o, Z)), ld = float3(dot(rd, side), dot(rd, up), dot(rd, Z)); float3 n;
        float t = wkBox(lo, ld, float3(-0.11, 0.0, -0.34), float3(0.11, 1.35, 0.34), n);
        if (t < best) { best = t; nb = side * n.x + up * n.y + Z * n.z; ring = (abs(xi) + abs(zi)) % 5 == 0 ? 1.0 : 0.0; float3 x = lo + ld * t; if (abs(n.x) > 0.5) { float2 q = float2(x.z, x.y - 0.675); if (abs(q.y) < 0.025) ring = 2.0; int pips = 1 + int(gmod(hash21(c.xz) * 6.0 + float(b.drum), 6.0)); for (int i = 0; i < pips; i++) { float2 pp = float2((i & 1) == 0 ? -0.16 : 0.16, 0.14 + float(i / 2) * 0.18); if (length(float2(q.x, abs(q.y)) - pp) < 0.065) ring = 2.0; } } }
    }
    if (best < 1e4) {
        float3 x = ro + rd * best; float diff = max(dot(nb, l), 0.0);
        if (best >= tf - 1e-4) { float2 g = abs(fract(x.xz * float2(1.0 / 0.95, 1.0 / 1.15)) - 0.5); col = PAPER * 0.34 * (1.0 - 0.3 * step(0.47, max(g.x, g.y))); float r = length(x.xz); col += RED * 1.4 * exp(-(r - front) * (r - front) * 2.0) * exp(-bphase * 2.0);
            col *= 0.55 + 0.45 * smoothstep(0.0, 0.5, length(max(abs(fract(x.xz / float2(0.95, 1.15) + 0.5) - 0.5) * float2(0.95, 1.15) - float2(0.11, 0.34), float2(0.0)))); }
        else { float3 base = ring > 1.5 ? INK : ring > 0.5 ? RED * 1.4 : PAPER * 0.9; col = base * (0.22 + 0.95 * diff + 0.12 * abs(nb.x)); }
        col = mix(INK * 1.2, col, exp(-best * best * 0.0016));
    }
    return epOut(col);
}

// 172. TINTENFASS - ink dropped in water: three voices, three wells, and every drum another drop.
fragment float4 fs_sf_ink(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float2 p = uv; float t = u.st * 0.35;
    for (int i = 1; i <= 4; i++) { float f = float(i); p += float2(sin(p.y * f * 1.7 + t * f * 0.7 + f), cos(p.x * f * 1.3 - t * f * 0.6 + f * 2.0)) * (0.22 / f); }
    float3 col = PAPER * 0.86 * (0.92 + 0.08 * vnoise2(uv * 130.0));
    int h = b.drum;
    for (int i = max(h - 26, 0); i < h; i++) {
        float4 e = k.note(i); int r = tkRole(e); if (r != 1 && r != 2 && r != 7) continue;
        float age = u.st - e.x; if (age > 5.0 || age < 0.0) continue;
        float2 c = float2(hash21(float2(float(i), 1.0)) * 2.8 - 1.4, hash21(float2(float(i), 9.0)) * 1.4 - 0.7);
        if (r == 7) c = float2(-1.2 + gmod(e.z, 24.0) * 0.1, 0.35 * sin(e.z * 1.7));
        float R = (r == 1 ? 0.52 : r == 2 ? 0.36 : 0.2) * (1.0 - exp(-age * 2.2)), d = length(p - c);
        float body = 1.0 - smoothstep(R - 0.05 - age * 0.03, R, d), rim = exp(-(d - R) * (d - R) * 900.0), fade = exp(-age * (r == 7 ? 0.9 : 0.6));
        float grain = 0.55 + 0.9 * vnoise2(p * 9.0 + float(i));
        float3 ink = r == 2 ? RED * 0.9 : INK * 0.7;
        col = mix(col, ink, clamp((body * grain * 0.85 + rim) * fade, 0.0, 1.0));
    }
    for (int v = 0; v < 3; v++) {
        float fv = float(v), vol = k.now(v, u.st).y; float2 c = float2((fv - 1.0) * 1.05, 0.18 * sin(u.beat * PI * 0.25 + fv * 2.0));
        float2 d = p - c; float r = length(d), a = atan2(d.y, d.x), ph = a / TAU * 3.0, R = 0.10 + 0.24 * vol + 0.016 * vol * (k.wave(v, u.st, ph - 0.06) + k.wave(v, u.st, ph - 0.03) + k.wave(v, u.st, ph) + k.wave(v, u.st, ph + 0.03) + k.wave(v, u.st, ph + 0.06));
        float m = 1.0 - smoothstep(R - 0.02, R + 0.02, r); col = mix(col, v == 1 ? RED * 1.05 : INK * 0.5, m * 0.95);
        col = mix(col, v == 1 ? RED * 0.6 : INK, exp(-(r - R - 0.09) * (r - R - 0.09) * 2500.0) * vol * 0.7);
    }
    return epOut(col);
}

// 173. DREHBILD - the rotozoomer, falling for ever into its own emblem.
fragment float4 fs_sf_roto(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Sf b = sfOf(k, u.st);
    float a = u.beat * PI / 16.0 + 0.35 * sin(u.beat * PI / 8.0) + 0.12 * b.k, z = fract(u.beat / 8.0);
    float2 p = float2(cos(a) * uv.x - sin(a) * uv.y, sin(a) * uv.x + cos(a) * uv.y);
    float r = max(max(abs(p.x), abs(p.y)), 1e-4), lv = log(r) / log(3.0) + z; float ring = floor(lv), f = fract(lv);
    float side = pow(3.0, f); float2 q = p / r;                                   // position in the frame: edge direction and depth
    float along = abs(q.x) > abs(q.y) ? q.y * sign(q.x) : -q.x * sign(q.y); int edge = abs(q.x) > abs(q.y) ? (q.x > 0.0 ? 0 : 2) : (q.y > 0.0 ? 1 : 3);
    float n = ring + floor(u.beat / 8.0); float px = 3.0 / u.res.y / r;
    float3 col = gmod(n, 2.0) < 0.5 ? PAPER * 0.8 : INK * 1.3, other = gmod(n, 2.0) < 0.5 ? INK : PAPER * 0.75;
    float d = (side - 1.0) * 0.5;                                                  // 0 inner .. 1 outer
    int which = int(gmod(n, 3.0));
    if (d > 0.14 && d < 0.86) {
        float s = (along * 0.5 + 0.5) * 8.0 + u.st * (gmod(n, 2.0) < 0.5 ? 1.5 : -1.5) + float(edge) * 2.0, t = (d - 0.14) / 0.72;
        if (which == 0) { float chk = step(0.5, fract(s)) + step(0.5, t); col = gmod(chk, 2.0) > 0.5 ? RED * 1.3 : col; }
        else if (which == 1) { float wv = k.wave(int(gmod(n, 3.0)), u.st, s * 0.25) * (0.1 + 0.35 * k.now(edge % 3, u.st).y); col = mix(col, other, sfAA(abs(t - 0.5 - wv) - 0.09, px * 2.0)); }
        else { float vol = k.now(edge % 3, u.st - 0.02 * floor(s * 2.0)).y; col = mix(col, other, step(1.0 - t, vol * 0.9 + 0.08) * step(0.25, fract(s * 2.0))); }
    }
    col = mix(col, RED * (1.0 + 2.2 * (gmod(n, 3.0) < 0.5 ? b.k : b.s)), step(d, 0.06));
    col *= 0.45 + 0.55 * smoothstep(0.0, 0.5, d + 0.12);
    col *= smoothstep(0.004, 0.05, r);
    return epOut(col);
}
