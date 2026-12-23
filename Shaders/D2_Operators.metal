// 33. OPERATORS - how a 64k intro thinks. A picture is not stored, it is a list of operators: each beat one
// more is stacked on the graph and the object on the right is rebuilt from the result, from flat grey to
// finished chrome and rust. Every stage is really evaluated; nothing here is a picture of a picture.
constant int OPS = 8;
constant uchar OP_NAMES[64] = { 'F','L','A','T',' ',' ',' ',' ', 'C','E','L','L','S',' ',' ',' ', 'N','O','I','S','E',' ',' ',' ', 'D','I','S','T','O','R','T',' ',
                                'B','R','I','C','K','S',' ',' ', 'C','O','L','O','R',' ',' ',' ', 'B','U','M','P',' ',' ',' ',' ', 'C','H','R','O','M','E',' ',' ' };
struct Mat { float h; float metal; float3 c; };
static float2 opCells(float2 p) {                                            // distance to edge, cell id
    float2 g = floor(p), f = p - g;
    float a = 9.0, b = 9.0, id = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        float2 o = float2(float(x), float(y)), w = float2(gmod(g.x + o.x, 12.0), gmod(g.y + o.y, 12.0));
        float2 d = o + 0.15 + 0.7 * float2(hash21(w + 1.5), hash21(w + 7.5)) - f;
        float l = dot(d, d);
        if (l < a) { b = a; a = l; id = hash21(w + 3.3); } else if (l < b) b = l;
    }
    return float2(sqrt(b) - sqrt(a), id);
}
// The texture after the first n operators (n may be fractional: the newest fades in). uv repeats at 1.
static Mat opStack(float2 uv, float n, float seed) {
    float w[8];
    for (int i = 0; i < 8; i++) w[i] = clamp(n - float(i), 0.0, 1.0);
    Mat m;
    m.h = 0.5; m.metal = 0.0; m.c = float3(0.5);
    float3 q = float3(cos(uv.x * TAU), sin(uv.x * TAU), 0.0) * 1.3 + float3(0.0, 0.0, uv.y * 6.0) + seed;
    float ns = fbm3(q * 1.6);
    float2 p = uv + w[3] * 0.045 * (float2(vnoise(q * 2.1), vnoise(q * 2.1 + 40.0)) - 0.5);
    float2 c = opCells(p * 12.0);
    m.h = mix(m.h, smoothstep(0.02, 0.30, c.x), w[1]);
    m.h = mix(m.h, m.h * (0.35 + 1.1 * ns), w[2]);
    float row = floor(p.y * 8.0);
    float2 br = float2(fract(p.x * 6.0 + 0.5 * gmod(row, 2.0)), fract(p.y * 8.0));
    float edge = min(min(br.x, 1.0 - br.x) * 1.33, min(br.y, 1.0 - br.y));
    float plate = smoothstep(0.03, 0.10, edge);
    float rivet = smoothstep(0.045, 0.02, length(float2(min(br.x, 1.0 - br.x) * 1.33, min(br.y, 1.0 - br.y)) - 0.17));
    m.h = mix(m.h, plate * (0.62 + 0.30 * m.h) + 0.22 * rivet, w[4]);
    float rust = smoothstep(0.42, 0.62, ns + 0.18 * (1.0 - plate) - 0.10 * rivet);
    float3 tint = mix(float3(0.62, 0.64, 0.66) * (0.7 + 0.35 * c.y), mix(float3(0.42, 0.15, 0.05), float3(0.85, 0.40, 0.12), ns), rust);
    tint = mix(tint, float3(0.95, 0.42, 0.06), step(0.86, hash21(float2(gmod(floor(p.x * 6.0 + 0.5 * gmod(row, 2.0)), 6.0), gmod(row, 8.0)))) * (1.0 - rust) * plate);
    m.c = mix(float3(m.h), tint * (0.35 + 0.75 * plate), w[5]);
    m.metal = w[7] * (1.0 - rust);
    return m;
}
static float3 opRoom(float3 r, constant U& u) {
    float3 c = mix(float3(0.10, 0.11, 0.12), float3(0.62, 0.66, 0.70), smoothstep(-0.5, 0.9, r.y));
    c += float3(1.0, 0.93, 0.82) * 2.2 * smoothstep(0.24, 0.16, abs(r.x + 0.45)) * smoothstep(0.30, 0.42, r.y) * smoothstep(0.92, 0.82, r.y);
    c += float3(0.75, 0.88, 1.0) * 1.5 * smoothstep(0.14, 0.08, abs(r.x - 0.65)) * smoothstep(-0.25, -0.1, r.y);
    return c * (0.75 + 0.25 * u.kick);
}
// uv of a rounded torus knot-less "gear ring": angle round the ring, angle round the tube
static float opShape(float3 p, float n, float seed, thread float2& uv, bool fine) {
    float a = atan2(p.z, p.x), l = length(p.xz) - 1.0;
    float2 k = float2(l, p.y);
    float t = atan2(k.y, k.x);
    uv = float2(a / TAU, t / TAU + 0.5);
    float d = length(k) - 0.46;
    if (fine && d < 0.12) d -= 0.075 * clamp(n - 6.0, 0.0, 1.0) * (opStack(float2(uv.x * 2.0, uv.y), n, seed).h - 0.5);
    return d;
}
fragment float4 fs_operators(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 p = centred(in.uv, u.res);
    float round1 = floor(u.beat / 16.0), at = (u.beat - round1 * 16.0) * 0.5 + 1.0;    // an operator every two beats
    float n = min(floor(at) + smoothstep(0.0, 0.35, fract(at)), 8.0) - 0.0, seed = round1 * 7.7;
    n = clamp(n, 1.0, 8.0);
    float3 bg = mix(float3(0.34, 0.35, 0.36), float3(0.20, 0.21, 0.225), smoothstep(-1.0, 1.0, p.y + 0.3 * p.x));
    float2 gr = abs(fract(p * 10.0) - 0.5);
    bg *= 1.0 - 0.10 * smoothstep(0.47, 0.49, max(gr.x, gr.y));
    float3 col = bg;
    // the object
    float2 q = p - float2(0.46, 0.0);
    float ang = u.time * 0.45 + u.mouse.x * 3.0, el = 0.75 + 0.35 * sin(u.time * 0.31) + u.mouse.y;
    float3 ro = 4.5 * float3(sin(ang) * cos(el), sin(el), -cos(ang) * cos(el)), rd = camRay(q, ro, float3(0.0), 0.35, 2.35);
    float b = dot(ro, rd), dd = b * b - dot(ro, ro) + 2.5;
    if (dd > 0.0) {
        float t = -b - sqrt(dd), tm = -b + sqrt(dd);
        float2 uv = float2(0.0);
        bool hit = false;
        for (int i = 0; i < 64 && t < tm; i++) {
            float d = opShape(ro + rd * t, n, seed, uv, true);
            if (d < 0.0012) { hit = true; break; }
            t += d * 0.8;
        }
        if (hit) {
            float3 x = ro + rd * t, ax = normalize(float3(x.x, 0.0, x.z)), nn = normalize(x - ax), along = float3(-ax.z, 0.0, ax.x), up = cross(along, nn);
            float2 tv = float2(uv.x * 2.0, uv.y);
            Mat m = opStack(tv, n, seed);
            float e = 0.0015, bump = clamp(n - 6.0, 0.0, 1.0);
            if (bump > 0.0) {
                float hx = opStack(tv + float2(e, 0.0), n, seed).h - m.h, hy = opStack(tv + float2(0.0, e), n, seed).h - m.h;
                nn = normalize(nn - bump * 0.075 * (along * hx / (e * 0.5 * TAU * length(x.xz)) - up * hy / (e * TAU * 0.46)));
            }
            float3 L = normalize(float3(-0.5, 0.8, -0.3)), r = reflect(rd, nn);
            float fr = 0.04 + 0.96 * pow(1.0 - max(dot(nn, -rd), 0.0), 5.0);
            float3 dif = m.c * (0.28 + 0.95 * max(dot(nn, L), 0.0) + 0.18 * nn.y);
            float ao = 0.55 + 0.45 * smoothstep(-0.5, 0.6, dot(nn, ax));
            col = mix(dif * ao + opRoom(r, u) * fr * 0.5 * step(5.0, n), opRoom(r, u) * mix(m.c * 1.25, float3(1.0), fr), m.metal * 0.92);
            float scan = abs(fract(at) - 0.0) < 0.5 ? smoothstep(0.03, 0.0, abs(uv.y - fract(at) * 2.0)) : 0.0;   // the rebuild sweeps over it
            col += float3(1.0, 0.5, 0.1) * scan * 1.2;
        } else col *= 0.90;
    } else {
        float sh = length(q * float2(0.62, 1.0) + float2(0.0, 0.12));
        col *= 1.0 - 0.18 * smoothstep(1.1, 0.5, sh);
    }
    // the operator graph
    float2 g = p - float2(-1.62, 0.86);
    for (int i = 0; i < OPS; i++) {
        float f = float(i), on = clamp(n - f, 0.0, 1.0);
        if (on <= 0.0) break;
        float2 o = g - float2(0.0 + 0.035 * f, -0.215 * f + 0.10 * (1.0 - on));
        float w = 0.68, hgt = 0.165;
        if (o.x > -0.004 && o.x < w && o.y < 0.004 && o.y > -hgt - 0.045) {
            if (o.y < -hgt) { if (abs(o.x - 0.12) < 0.008 && i < OPS - 1 && n > f + 1.0) col = float3(0.9, 0.55, 0.15); continue; }
            float now = step(f, n - 1.0) * step(n - 1.0, f + 0.99), press = ago(hist, 0.02).x * now;
            float3 face = mix(float3(0.50, 0.52, 0.54), float3(0.92, 0.50, 0.12), now) * (0.9 + 0.35 * press);
            float bev = min(min(o.x, w - o.x), min(-o.y, hgt + o.y));
            face *= bev < 0.007 ? (o.x < 0.007 || -o.y < 0.007 ? 1.45 : 0.55) : 1.0;
            float2 th = (o - float2(w - 0.15, -0.0825)) / 0.066;               // live thumbnail of this stage
            if (max(abs(th.x), abs(th.y)) < 1.0) {
                Mat m = opStack(th * 0.25 + 0.5 + float2(0.02 * u.time, 0.0), f + 1.0, seed);
                face = i == 6 ? float3(m.h * 0.5 + 0.2, 0.5, 0.9) * (0.5 + m.h * 0.5) : m.c * (0.9 + 0.5 * m.metal);
            } else {
                float2 c = (o - float2(0.03, -0.045)) / 0.0105;
                float gl = floor(c.x / 6.0);
                if (gl >= 0.0 && gl < 8.0 && glyphBit(uint(OP_NAMES[i * 8 + int(gl)]), float2(c.x - gl * 6.0, -c.y)) > 0.5) face = float3(0.04);
            }
            col = mix(col, face, smoothstep(0.0, 0.3, on));
        }
    }
    return float4(col * col * 0.62 + col * 0.10, 1.0);
}
