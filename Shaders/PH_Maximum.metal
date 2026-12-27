// 174. MAXIMUM - the cracktro. Three layers each frame: a ground, a quarter of a million particles computed in the vertex
// stage, and in front the glenz solid, the logo, the scopes and the scroller. Seven acts, all from the three SID voices.
static float mxGlyph(int c, int x, int y) {
    const uint32_t F[33] = {0,488177201,1025459774,520634895,1025033790,1057964575,1057964560,520865327,589284913,1044517023,235963950,590236209,554189343,599442993,597347889,488162862,1025047056,488166989,1025047121,520553534,1044516996,588826158,588818756,588830577,581046609,581046404,1042424351,490399278,487657759,1057949230,210716206,1015808,138547204};
    return x < 0 || x > 4 || y < 0 || y > 5 || c < 0 || c > 32 ? 0.0 : float(F[c] >> uint32_t((5 - y) * 5 + 4 - x) & 1u);
}
static int mxScroll(int i) { const int T[334] = {0,0,0,8,5,16,20,1,12,21,24,0,16,18,5,19,5,14,20,19,0,13,1,24,9,13,21,13,0,31,0,1,0,3,18,1,3,11,20,18,15,0,6,15,18,0,28,27,28,30,0,31,0,20,8,18,5,5,0,22,15,9,3,5,19,0,15,6,0,19,9,4,0,15,14,5,0,30,29,27,28,0,16,12,1,25,5,18,0,14,15,0,19,1,13,16,12,5,19,0,31,0,1,0,17,21,1,18,20,5,18,0,15,6,0,1,0,13,9,12,12,9,15,14,0,16,1,18,20,9,3,12,5,19,0,1,12,12,0,13,15,22,9,14,7,0,15,14,0,20,8,5,0,7,16,21,0,31,0,7,12,5,14,26,0,22,5,3,20,15,18,19,0,18,1,19,20,5,18,0,2,1,18,19,0,1,0,3,8,5,3,11,5,18,0,6,12,15,15,18,0,1,14,4,0,1,0,20,21,14,14,5,12,0,5,22,5,18,25,0,15,14,5,0,15,6,0,20,8,5,13,0,4,1,14,3,9,14,7,0,20,15,0,20,8,5,0,3,8,9,16,0,31,0,7,18,5,5,20,9,14,7,19,0,20,15,0,5,22,5,18,25,15,14,5,0,23,8,15,0,19,20,9,12,12,0,3,15,21,14,20,19,0,3,25,3,12,5,19,0,31,0,20,21,18,14,0,9,20,0,21,16,0,31,0,19,20,1,25,0,20,15,0,20,8,5,0,5,14,4,32,0,0,0}; return T[((i % 334) + 334) % 334]; }
static int mxLogo(int i) { const int T[8] = {8,5,16,20,1,12,21,24}; return T[i & 7]; }
static int mxYear(int i) { const int T[12] = {13,1,24,9,13,21,13,0,28,27,28,30}; return i < 0 || i > 11 ? 0 : T[i]; }
struct Mx { float kick, snare, k, s; int act; float into, len; };
static Mx mxOf(thread const Trk& t, float now, float beat) {
    Mx m; m.kick = 9.0; m.snare = 9.0;
    int h = int(t.head(now).y); for (int i = h - 1; i >= max(h - 40, 0); i--) { float4 e = t.note(i); int r = tkRole(e); float a = now - e.x; if (r == 1) m.kick = min(m.kick, a); else if (r == 2) m.snare = min(m.snare, a); }
    m.k = exp(-m.kick * 9.0); m.s = exp(-m.snare * 9.0);
    const float start[8] = {0.0, 32.0, 96.0, 160.0, 192.0, 256.0, 320.0, 384.0};
    m.act = 0; for (int i = 1; i < 7; i++) if (beat >= start[i]) m.act = i;
    m.into = beat - start[m.act]; m.len = start[m.act + 1] - start[m.act]; return m;
}
static float mxAA(float d, float px) { return 1.0 - smoothstep(-px, px, d); }

fragment float4 fs_mx_back(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Mx m = mxOf(k, u.st, u.beat); float px = 2.0 / u.res.y, r = length(uv), an = atan2(uv.y, uv.x);
    float3 col = INK * (0.5 + 0.35 * step(0.5, fract(uv.y * 40.0)));
    bool bars = m.act == 1 || m.act == 6, floor_ = m.act == 2 || m.act == 6;
    if (m.act == 0) col *= smoothstep(0.0, 8.0, u.beat);
    if (bars) {
        for (int v = 0; v < 6; v++) {
            float fv = float(v), vol = k.now(v % 3, u.st - fv * 0.03).y, y = 0.72 * sin(u.beat * PI * 0.25 + fv * 0.52) + 0.05 * sin(uv.x * 2.0 + u.st * 2.0);
            float d = abs(uv.y - y), w = 0.045 + 0.05 * vol; if (d < w) { float l = 1.0 - d / w; col = (v % 3 == 1 ? RED * 1.5 : PAPER * 0.55) * (0.15 + 0.85 * sqrt(l)) * (0.8 + 0.2 * step(0.5, fract(uv.y * 60.0))); }
        }
    }
    if (floor_ && uv.y < -0.12) {
        float z = 0.55 / (-0.12 - uv.y), x = uv.x * z + 1.2 * sin(u.beat * PI / 16.0), zz = z + u.beat * 1.0;
        float fx = fract(x * 1.6), fz = fract(zz * 1.6), chk = step(0.5, fx) != step(0.5, fz) ? 1.0 : 0.0;
        float blur = clamp(z * z * px * 6.0, 0.0, 1.0);
        float3 c = mix(mix(INK * 0.8, PAPER * (0.42 + 0.5 * m.k), chk), PAPER * 0.22, blur) * exp(-z * 0.11);
        float v = floor(clamp(x * 0.5 + 1.5, 0.0, 2.0)); c += RED * 1.6 * k.now(int(v), u.st - z * 0.05).y * step(0.92, hash21(floor(float2(x * 3.2, zz * 3.2)) + floor(u.beat)));
        col = c;
    }
    if (floor_) { float d = length(uv - float2(0.0, 0.06)) - 0.34 - 0.03 * m.k; if (d < 0.0 && uv.y > -0.12) col = RED * (0.8 + 0.7 * step(0.32, fract((uv.y - u.st * 0.07) * 13.0)) ); col += RED * 0.9 * exp(-(uv.y + 0.12) * (uv.y + 0.12) * 900.0); }
    if (m.act == 3) {
        float z = 0.6 / max(r, 0.03), a = an / TAU * 16.0 + z * 0.4, rings = fract(z * 2.0 - u.beat);
        float cell = step(0.5, fract(a)) * step(0.5, rings);
        col = mix(INK * 0.4, PAPER * 0.16, cell) * smoothstep(0.0, 0.5, r); col += RED * exp(-r * r * 10.0) * (0.2 + 1.2 * m.k);
    }
    if (m.act == 4) {
        float f = 0.0; for (int v = 0; v < 3; v++) { float fv = float(v); float2 c = float2(0.9 * sin(u.st * (0.5 + 0.17 * fv) + fv * 2.0), 0.5 * cos(u.st * (0.7 - 0.11 * fv) + fv)); float d = length(uv - c); f += sin(d * (11.0 + 3.0 * fv) - u.beat * PI + k.now(v, u.st).y * 3.0); }
        float band = fract(f * 0.8), e = smoothstep(0.46, 0.54, abs(band - 0.5) * 2.0);
        col = mix(INK * 0.7, f > 1.0 ? RED * 0.75 : PAPER * 0.34, e);
    }
    if (m.act == 5) {
        float z = 0.55 / max(r, 0.02) + u.beat * 0.9, a = an / TAU + 0.06 * sin(z + u.beat * 0.5) + u.beat * 0.02;
        float2 g = float2(a * 24.0, z * 5.0), id = floor(g), f = fract(g) - 0.5; int v = int(gmod(id.y, 3.0));
        float wv = k.wave(v, u.st - gmod(id.y, 20.0) * 0.02, id.x / 24.0 * 3.0);
        float on = step(max(abs(f.x), abs(f.y)), 0.40); float h = hash21(float2(gmod(id.x, 24.0), id.y));
        float3 c = wv > 0.35 ? RED * 1.3 : h > 0.7 ? PAPER * 0.7 : INK * 1.8;
        col = mix(INK * 0.3, c, on) * smoothstep(0.02, 0.6, r) * (1.0 + 0.9 * m.k * step(0.5, fract(z * 0.5)));
    }
    if (m.act == 6) col += PAPER * 0.07 * step(0.5, fract(an / TAU * 14.0 + u.beat * 0.125)) * step(-0.12, uv.y) * smoothstep(0.3, 0.9, r);
    float words = m.act == 6 && m.into >= 32.0 ? smoothstep(32.0, 36.0, m.into) : 0.0;
    col *= 1.0 - 0.6 * words * exp(-pow(uv.y * 3.2, 4.0));
    return epOut(col);
}

// ---- the particles: where particle i belongs in each shape
constant int MX_N = 262144;
static float mxH(uint32_t i, uint32_t salt) { uint32_t x = i * 2654435761u + salt * 40503u; x ^= x >> 15; x *= 2246822519u; x ^= x >> 13; return float(x & 0xFFFFFFu) / 16777216.0; }
static float3 mxShape(int shape, uint32_t i, float t) {
    float a = mxH(i, 1u), b = mxH(i, 2u), c = mxH(i, 3u);
    if (shape == 0) {                                                             // the field of stars, coming at you
        float z = fract(c - t * 0.07); return float3((a - 0.5) * 16.0, (b - 0.5) * 9.0, z * 14.0 - 5.0); }
    if (shape == 1) { float y = a * 2.0 - 1.0, ph = b * TAU, rr = sqrt(1.0 - y * y); float R = 1.9 + 0.25 * sin(9.0 * y + t * 3.0) * sin(7.0 * ph); return float3(cos(ph) * rr, y, sin(ph) * rr) * R; }
    if (shape == 2) { float s = a * TAU, rr = 1.5 + 0.6 * cos(3.0 * s); float3 p = float3(rr * cos(2.0 * s), rr * sin(2.0 * s), 0.75 * sin(3.0 * s)); float ph = b * TAU, th = 0.24 * sqrt(c); return p + th * float3(cos(ph), sin(ph), cos(ph * 2.0 + s)); }
    if (shape == 3) { float2 g = float2(float(i % 512u), float(i / 512u)) / 512.0 - 0.5; float d = length(g); return float3(g.x * 7.6, 0.55 * sin(d * 22.0 - t * 4.0) * exp(-d * 1.5), g.y * 7.6); }
    if (shape == 4) { float3 p = float3(float(i & 63u), float((i >> 6) & 63u), float((i >> 12) & 63u)) / 63.0 - 0.5; int ax = int(c * 3.0); float3 q = floor(p * 5.0 + 0.5) / 5.0; if (ax == 0) q.x = p.x; else if (ax == 1) q.y = p.y; else q.z = p.z; return q * 3.4; }
    if (shape == 5) { float rr = 0.15 + 3.6 * a * a, arm = floor(b * 3.0) / 3.0 * TAU, ph = arm + rr * 1.7 - t * 0.6 + (c - 0.5) * 0.9 / (rr + 0.3); return float3(cos(ph) * rr, (mxH(i, 4u) - 0.5) * 0.35 * exp(-rr), sin(ph) * rr); }
    // 6: the words MAXIMUM 2026 in blocks of light
    int n = int(a * 12.0), x = int(b * 5.0), y = int(c * 6.0);
    if (mxGlyph(mxYear(n), x, y) < 0.5) { float ph = mxH(i, 5u) * TAU; return float3(cos(ph) * 4.6, (mxH(i, 6u) - 0.5) * 0.06 - 0.85, sin(ph) * 1.4); }
    float2 p = float2(float(n * 6 + x) + mxH(i, 5u) * 0.72, float(5 - y) + mxH(i, 6u) * 0.72);
    return float3((p.x - 35.5) * 0.092, (p.y - 3.0) * 0.14, (mxH(i, 7u) - 0.5) * 0.08);
}
struct MxP { float4 pos [[position]]; float2 q; float3 col; };
vertex MxP vs_mx_dust(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    Trk k = trkOf(cw, ci, ce); Mx m = mxOf(k, u.st, u.beat); MxP o;
    const int seqA[7] = {0, 1, 2, 3, 4, 5, 6}, seqB[7] = {6, 2, 5, 1, 0, 4, 6};
    int second = m.into < m.len * 0.5 ? 0 : 1;
    int to = second == 0 ? seqA[m.act] : seqB[m.act];
    int from = second == 1 ? seqA[m.act] : m.act > 0 ? seqB[m.act - 1] : 0;
    float since = second == 0 ? m.into : m.into - m.len * 0.5, mixv = smoothstep(0.0, 1.0, clamp(since / 3.0 - mxH(iid, 9u) * 0.35, 0.0, 1.0));
    float3 p = mix(mxShape(from, iid, u.st), mxShape(to, iid, u.st), mixv);
    float mid = mixv * (1.0 - mixv) * 4.0; p += float3(sin(p.y * 2.0 + u.st * 3.0), sin(p.z * 2.0 + u.st * 2.0), sin(p.x * 2.0 + u.st * 4.0)) * mid * 0.9;
    int v = int(iid % 3u); float vol = k.now(v, u.st).y;
    float words0 = (seqA[m.act] == 6 && second == 0) || (seqB[m.act] == 6 && second == 1) ? mixv : 0.0;
    p *= 1.0 + (0.11 * m.k + 0.05 * vol * k.wave(v, u.st, mxH(iid, 10u) * 2.0)) * (1.0 - 0.85 * words0);
    float words = to == 6 ? mixv : from == 6 ? 1.0 - mixv : 0.0, stars = to == 0 ? mixv : from == 0 ? 1.0 - mixv : 0.0;
    float ry = u.beat * PI / 16.0 * (1.0 - words) * (1.0 - stars) + 0.35 * sin(u.beat * PI / 8.0) * words, rx = 0.45 * sin(u.beat * PI / 24.0 + 0.7) * (1.0 - words) * (1.0 - stars);
    p.xz = float2(cos(ry) * p.x - sin(ry) * p.z, sin(ry) * p.x + cos(ry) * p.z);
    p.yz = float2(cos(rx) * p.y - sin(rx) * p.z, sin(rx) * p.y + cos(rx) * p.z);
    p.y -= 0.12 * words;
    float depth = p.z + 6.0, aspect = u.res.x / u.res.y;
    float2 scr = p.xy * 2.3 / max(depth, 0.2);                                     // in the picture's own units: y from -1 to 1
    float size = (1.25 + 1.5 * step(0.985, mxH(iid, 11u)) + 1.2 * m.s * step(0.9, mxH(iid, 12u))) * 6.0 / max(depth, 0.6) * u.res.y / 1080.0;
    size = max(size, 0.75);
    const float2 quad[6] = {float2(-1.0, -1.0), float2(1.0, -1.0), float2(-1.0, 1.0), float2(-1.0, 1.0), float2(1.0, -1.0), float2(1.0, 1.0)};
    float2 q = quad[vid], at = float2(scr.x / aspect, scr.y) + q * size * 2.0 / u.res;
    o.pos = depth < 0.4 ? float4(2.0, 2.0, 0.0, 1.0) : float4(at, 0.0, 1.0); o.q = q;
    float3 ink = mix(v == 1 ? RED * 1.6 : PAPER * (v == 0 ? 0.95 : 0.6), v == 1 ? PAPER * 0.8 : PAPER, words);
    float fade = clamp(1.6 - depth / 9.0, 0.08, 1.0) * (m.act == 0 ? smoothstep(0.0, 6.0, u.beat) : 1.0);
    o.col = ink * fade * mix(0.18 + 0.36 * vol + 0.32 * m.k, 0.24 + 0.1 * m.k, words);
    return o;
}
fragment float4 fs_mx_dust(MxP in [[stage_in]]) {
    float d = dot(in.q, in.q); if (d > 1.0) discard_fragment();
    return float4(in.col * (1.0 - d), 1.0);
}

// ---- in front: premultiplied, so what it does not cover shows through
static void mxOver(thread float3& col, thread float& a, float3 c, float al) { col = col * (1.0 - al) + c * al; a = a * (1.0 - al) + al; }
fragment float4 fs_mx_front(VOut in [[stage_in]], constant U& u [[buffer(0)]], TRACK_ARGS) {
    float2 uv = centred(in.uv, u.res); Trk k = trkOf(cw, ci, ce); Mx m = mxOf(k, u.st, u.beat); float px = 2.0 / u.res.y, aspect = u.res.x / u.res.y;
    float3 col = float3(0.0); float al = 0.0;
    // the glenz solid: a twenty-faced stone, its front and back faces both seen
    float glenz = m.act == 3 ? 1.0 : m.act == 4 ? 0.85 : m.act == 6 && m.into < 32.0 ? 0.5 : 0.0;
    glenz *= smoothstep(0.0, 4.0, m.into);
    if (glenz > 0.0 && dot(uv, uv) < 0.9) {
        float3 ro = float3(0.0, 0.0, -5.0), rd = normalize(float3(uv, 2.6));
        float a = u.beat * PI / 8.0, b = u.beat * PI / 12.0, R = 1.05 + 0.22 * m.k;
        ro.xz = float2(cos(a) * ro.x - sin(a) * ro.z, sin(a) * ro.x + cos(a) * ro.z); rd.xz = float2(cos(a) * rd.x - sin(a) * rd.z, sin(a) * rd.x + cos(a) * rd.z);
        ro.yz = float2(cos(b) * ro.y - sin(b) * ro.z, sin(b) * ro.y + cos(b) * ro.z); rd.yz = float2(cos(b) * rd.y - sin(b) * rd.z, sin(b) * rd.y + cos(b) * rd.z);
        float tn = -1e5, tf = 1e5, tn2 = -1e5, tf2 = 1e5; int fn = 0, ff = 0;
        for (int i = 0; i < 20; i++) {
            float3 n; float q = 0.57735, g = 0.35682, h = 0.93417;
            if (i < 8) n = float3((i & 1) != 0 ? q : -q, (i & 2) != 0 ? q : -q, (i & 4) != 0 ? q : -q);
            else { float s1 = (i & 1) != 0 ? 1.0 : -1.0, s2 = (i & 2) != 0 ? 1.0 : -1.0; int w = (i - 8) / 4; n = w == 0 ? float3(0.0, s1 * g, s2 * h) : w == 1 ? float3(s1 * g, s2 * h, 0.0) : float3(s2 * h, 0.0, s1 * g); }
            float den = dot(n, rd), num = R - dot(n, ro);
            if (abs(den) < 1e-5) { if (num < 0.0) tn = 1e5; continue; }
            float t = num / den;
            if (den < 0.0) { if (t > tn) { tn2 = tn; tn = t; fn = i; } else tn2 = max(tn2, t); } else { if (t < tf) { tf2 = tf; tf = t; ff = i; } else tf2 = min(tf2, t); }
        }
        if (tn < tf) {
            float back = 0.35 + 0.65 * float(ff & 1), front = float((fn ^ (fn >> 1) ^ (fn >> 2)) & 1);
            mxOver(col, al, ((ff & 2) != 0 ? RED : PAPER) * back, 0.38 * glenz);
            float edge = min(tn - tn2, tf - tn);
            mxOver(col, al, front > 0.5 ? RED * 1.35 : PAPER * 1.05, (front > 0.5 ? 0.55 : 0.34) * glenz);
            mxOver(col, al, PAPER * (1.4 + m.s), (1.0 - smoothstep(0.012, 0.012 + px * 3.0, edge)) * glenz);
        }
    }
    // scopes: the three voices down the right edge
    for (int v = 0; v < 3; v++) {
        float2 q = uv - float2(aspect - 0.27, 0.16 - float(v) * 0.2); float box = max(abs(q.x) - 0.2, abs(q.y) - 0.075);
        if (box < 0.01 && m.act != 0 && !(m.act == 6 && m.into >= 32.0)) {
            mxOver(col, al, INK * 0.4, mxAA(box, px) * 0.72); float vol = k.now(v, u.st).y;
            float y = k.wave(v, u.st, q.x * 4.0) * 0.06 * (0.15 + vol); mxOver(col, al, v == 1 ? RED * 2.0 : PAPER * 1.4, mxAA(abs(q.y - y) - 0.004, px) * step(abs(q.x), 0.19));
            mxOver(col, al, RED * 1.5, step(abs(q.y + 0.066), 0.006) * step(q.x + 0.19, 0.38 * vol) * step(-0.19, q.x));
        }
    }
    // the logo: eight letters with depth, swinging; it drops in during the first act
    float drop = m.act == 0 ? 1.0 - smoothstep(16.0, 24.0, u.beat) : 0.0;
    float2 lp = uv - float2(0.0, 0.66 + drop * 0.9 + 0.02 * m.k);
    if (abs(lp.y) < 0.36 && abs(lp.x) < 1.45) {
        float swing = 0.5 * sin(u.beat * PI / 8.0), tilt = 0.3 * sin(u.beat * PI / 6.0 + 1.0), cell = 0.046;
        for (int layer = 14; layer >= 0; layer--) {
            float z = float(layer) / 14.0;
            float2 q = lp - float2(sin(swing), sin(tilt)) * z * 0.06; q.x /= max(cos(swing), 0.3); q.y += 0.016 * sin(q.x * 4.0 + u.beat * PI * 0.5);
            float gx = q.x / cell + 23.5, gy = 3.0 - q.y / cell; if (gx < 0.0 || gx >= 47.0) continue;
            int n = int(gx / 6.0), x = int(gmod(gx, 6.0)), y = int(floor(gy));
            if (mxGlyph(mxLogo(n), x, y) < 0.5) continue;
            float2 f = fract(float2(gx, gy)) - 0.5; float bevel = step(max(abs(f.x), abs(f.y)), 0.40);
            float shine = exp(-pow((q.x + q.y - (fract(u.beat / 8.0) * 6.0 - 3.0)), 2.0) * 40.0);
            float3 face = gy < 2.0 ? PAPER * 1.25 : gy < 3.0 ? PAPER * 0.8 : gy < 3.5 ? RED * 0.9 : RED * (1.25 + 0.9 * m.k);
            float3 c = layer == 0 ? face * (0.82 + 0.18 * bevel) + PAPER * 1.6 * shine : mix(RED * 0.75, INK, z);
            mxOver(col, al, c, 1.0);
        }
    }
    // the scroller: big, riding a sine, with a shadow
    float sy = -0.70 + 0.11 * sin(uv.x * 2.2 + u.beat * PI * 0.5) * (m.act >= 2 ? 1.0 : 0.3);
    float bandD = abs(uv.y - sy);
    if (u.beat > 8.0 && bandD < 0.24) {
        float cell = 0.034; mxOver(col, al, INK * 0.3, 0.55 * mxAA(bandD - 0.15, px));
        mxOver(col, al, RED * (1.2 + 1.6 * m.s), mxAA(abs(bandD - 0.16) - 0.006, px));
        for (int sh = 1; sh >= 0; sh--) {
            float gx = (uv.x - float(sh) * 0.022 + aspect) / cell + (u.st - 8.0 * 0.399) * 11.0 - 2.0 * aspect / cell, gy = (sy + 3.0 * cell - uv.y - float(sh) * 0.022) / cell;
            int n = int(floor(gx / 6.0)), x = int(floor(gmod(gx, 6.0))), y = int(floor(gy));
            if (mxGlyph(mxScroll(n), x, y) > 0.5) mxOver(col, al, sh == 1 ? INK * 0.2 : y < 2 ? PAPER * 1.5 : y < 4 ? PAPER * 1.0 : RED * 1.7, 1.0);
        }
    }
    // the frame: copper lines above and below, and the wipe between acts
    float edge = 1.0 - abs(uv.y); if (edge < 0.03) mxOver(col, al, mix(RED * 1.6, PAPER, 0.5 + 0.5 * sin(uv.x * 5.0 - u.beat * PI)), 1.0);
    if (m.act > 0 && m.into < 1.0) {
        float slat = fract((uv.x + uv.y * 0.35) * 5.0), w = 1.0 - m.into;
        mxOver(col, al, slat < 0.5 ? PAPER * 1.3 : RED * 1.4, step(abs(slat - 0.5), w * 0.5));
    }
    mxOver(col, al, INK * 0.0, m.act == 6 ? smoothstep(60.0, 64.0, m.into) : 0.0);
    return float4(col, al);
}
