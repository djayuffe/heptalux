// 37. ONE BIT - up to 65536 atoms that collide, in whole numbers only, so that the film can be run backwards to the last
// bit (Levesque and Verlet, 1993). An hourglass is blown to a gas; time turns round and the gas falls back into an
// hourglass. No atom knows where it came from. Then the same again, but at the turn one atom is moved by one unit, a
// four-billionth of the room. A position is a 32-bit integer per axis; the room ends where the integers overflow.
constant uint BITHASH = 131072;
constant int BITW = 960, BITH = 600, BITL = 512;
static uint bitBucket(uint3 c) { return (c.x * 73856093u ^ c.y * 19349663u ^ c.z * 83492791u) & (BITHASH - 1u); }
static float3 bitPos(uint3 x) { return float3(int3(x)) / 33554432.0; }          // in atoms, -64 .. 64
kernel void bit_start(constant U& u [[buffer(0)]], device uint4* prev [[buffer(1)]], device uint4* now [[buffer(2)]], const device uint4* home [[buffer(5)]], uint i [[thread_position_in_grid]]) {
    uint4 h = home[i];
    float3 p = bitPos(h.xyz), j = float3(hash11(float(i) + 0.5), hash11(float(i) + 7000.5), hash11(float(i) + 9000.5)) - 0.5;
    float r = length(p) + 0.5;
    float3 v = p / r * (0.05 + 0.13 * exp(-r / 26.0)) + float3(-p.z, 0.0, p.x) / r * 0.045 + j * 0.030;      // atoms per step
    now[i] = h;
    prev[i] = uint4(h.xyz - uint3(int3(v * 33554432.0)), h.w);
}
kernel void bit_clear(device atomic_uint* head [[buffer(3)]], uint i [[thread_position_in_grid]]) { atomic_store_explicit(&head[i], 0xffffffffu, memory_order_relaxed); }
kernel void bit_link(const device uint4* now [[buffer(2)]], device atomic_uint* head [[buffer(3)]], device uint* next [[buffer(4)]], uint i [[thread_position_in_grid]]) {
    next[i] = atomic_exchange_explicit(&head[bitBucket(now[i].xyz >> 25u)], i, memory_order_relaxed);
}
// next = 2 now - before + force(now), all modulo 2^32. The atoms of a cell are met in any order, but sums of integers do not care.
kernel void bit_move(device uint4* prev [[buffer(1)]], const device uint4* now [[buffer(2)]], const device uint* head [[buffer(3)]], const device uint* next [[buffer(4)]], uint i [[thread_position_in_grid]]) {
    uint3 me = now[i].xyz, c = me >> 25u, f = uint3(0u);
    for (int k = 0; k < 27; k++) {
        uint3 q = (c + uint3(uint(k % 3), uint((k / 3) % 3), uint(k / 9)) + 127u) & 127u;
        uint j = head[bitBucket(q)];
        for (int guard = 0; guard < 64 && j != 0xffffffffu; guard++) {
            uint3 o = now[j].xyz, w = o >> 25u;
            if (j != i && w.x == q.x && w.y == q.y && w.z == q.z) {
                float3 d = float3(int3(me - o)) / 33554432.0;
                float r2 = dot(d, d);
                if (r2 < 1.0 && r2 > 1e-8) {
                    float r = sqrt(r2);
                    f += uint3(int3(d * ((1.0 - r) / r * 0.25 * 33554432.0)));
                }
            }
            j = next[j];
        }
    }
    prev[i].xyz = me + me - prev[i].xyz + f;
}
kernel void bit_nudge(device uint4* now [[buffer(2)]], uint i [[thread_position_in_grid]]) { now[30011].x += 1u; }
struct BitEye { float3 ro, r, up, f; };
constant float BITZ = 1.75;
static BitEye bitEye(constant U& u) {
    float bar = u.beat / 4.0, a = 0.5 + u.st * 0.085 + u.mouse.x * 3.0, e = 0.20 + 0.16 * sin(u.st * 0.19) + u.mouse.y;
    float d = 158.0 - 34.0 * smoothstep(8.5, 10.0, bar) * (1.0 - smoothstep(12.0, 13.0, bar)) - 38.0 * smoothstep(14.8, 16.2, bar) * (1.0 - smoothstep(19.0, 20.0, bar)) - 20.0 * smoothstep(2.0, 0.0, bar);
    BitEye o;
    o.ro = d * float3(cos(e) * sin(a), sin(e), cos(e) * cos(a));
    o.f = -normalize(o.ro);
    o.r = normalize(cross(o.f, float3(0.0, 1.0, 0.0)));
    o.up = cross(o.r, o.f);
    return o;
}
static float bitSize(float3 p) { float3 a = 64.0 - abs(p); return 0.03 + 0.51 * clamp(min(a.x, min(a.y, a.z)) * 0.5, 0.0, 1.0); }      // atoms shrink as they pass through the wall
static float3 bitLight(float3 p) {                                              // shadow map coordinates and depth 0..1
    float3 l = normalize(float3(0.55, 0.75, 0.35)), a = normalize(cross(l, float3(0.0, 0.0, 1.0))), b = cross(l, a);
    return float3(dot(p, a) / 172.0 + 0.5, dot(p, b) / 172.0 + 0.5, 0.5 - dot(p, l) / 224.0);
}
kernel void bit_wipe(device atomic_uint* img [[buffer(6)]], uint i [[thread_position_in_grid]]) { atomic_store_explicit(&img[i], 0xffffffffu, memory_order_relaxed); }
// every atom writes its depth and number into a small picture and its depth into a shadow map; the nearest one stays
kernel void bit_splat(constant U& u [[buffer(0)]], const device uint4* now [[buffer(2)]], const device uint4* home [[buffer(5)]], device atomic_uint* img [[buffer(6)]], device atomic_uint* sh [[buffer(7)]],
                      device atomic_uint* count [[buffer(8)]], uint i [[thread_position_in_grid]]) {
    uint4 x = now[i], h = home[i];
    if (x.x == h.x && x.y == h.y && x.z == h.z) atomic_fetch_add_explicit(count, 1u, memory_order_relaxed);
    float3 p = bitPos(x.xyz), s = bitLight(p);
    float R = bitSize(p), rs = R / 172.0 * float(BITL);
    int2 a = int2(floor(s.xy * float(BITL) - rs)), b = int2(ceil(s.xy * float(BITL) + rs));
    for (int y = max(a.y, 0); y <= min(b.y, BITL - 1); y++) for (int q = max(a.x, 0); q <= min(b.x, BITL - 1); q++) {
        float2 d = (float2(float(q), float(y)) + 0.5 - s.xy * float(BITL)) / max(rs, 0.01);
        if (dot(d, d) < 1.0) atomic_fetch_min_explicit(&sh[y * BITL + q], uint(clamp(s.z - R / 224.0 * sqrt(1.0 - dot(d, d)), 0.0, 1.0) * 4e9), memory_order_relaxed);
    }
    BitEye e = bitEye(u);
    float3 w = p - e.ro;
    float z = dot(w, e.f), aspect = u.res.x / u.res.y;
    if (z < 2.0) return;
    float2 k = float2(float(BITW) * 0.5 / aspect, float(BITH) * -0.5), c = float2(dot(w, e.r), dot(w, e.up)) * BITZ / z * k + 0.5 * float2(float(BITW), float(BITH));
    float2 rp = abs(k) * R * BITZ / z;
    a = int2(floor(c - rp)); b = int2(ceil(c + rp));
    for (int y = max(a.y, 0); y <= min(b.y, BITH - 1); y++) for (int q = max(a.x, 0); q <= min(b.x, BITW - 1); q++) {
        float2 d = (float2(float(q), float(y)) + 0.5 - c) / max(rp, 0.01);
        float m = dot(d, d);
        if (m < 1.35) atomic_fetch_min_explicit(&img[y * BITW + q], (uint(clamp((z - R * sqrt(max(1.0 - m, 0.0))) / 320.0, 0.0, 1.0) * 65534.0) << 16u) | i, memory_order_relaxed);
    }
}
constant uchar BITSAY[96] = {
    'A','T','O','M','S',' ','B','A','C','K',' ','H','O','M','E',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',
    'T','I','M','E',' ','T','U','R','N','S',' ','R','O','U','N','D',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',' ',
    'O','N','E',' ','A','T','O','M',' ','M','O','V','E','D',' ','B','Y',' ','O','N','E',' ','B','I','T',' ',' ',' ',' ',' ',' ',' ' };
fragment float4 fs_onebit(VOut in [[stage_in]], constant U& u [[buffer(0)]], const device uint4* now [[buffer(5)]], const device uint4* home [[buffer(6)]], const device uint* img [[buffer(7)]], const device uint* sh [[buffer(8)]], const device uint* count [[buffer(9)]]) {
    BitEye e = bitEye(u);
    float2 q = centred(in.uv, u.res);
    float3 rd = normalize(q.x * e.r + q.y * e.up + BITZ * e.f), col = float3(0.0);
    float bar = u.beat / 4.0, rest = bar < 2.0 || (bar > 10.0 && bar < 12.0) || (bar > 16.0 && bar < 19.0) ? 1.0 : 0.0;
    // the room: its far edges, faintly
    float3 inv = 1.0 / (rd + float3(rd.x < 0.0 ? -1e-6 : 1e-6, rd.y < 0.0 ? -1e-6 : 1e-6, rd.z < 0.0 ? -1e-6 : 1e-6)), hi = max((-64.0 - e.ro) * inv, (64.0 - e.ro) * inv), lo = min((-64.0 - e.ro) * inv, (64.0 - e.ro) * inv);
    float tf = min(hi.x, min(hi.y, hi.z)), tn = max(lo.x, max(lo.y, lo.z));
    if (tf > max(tn, 0.0)) {
        float3 w = abs(e.ro + rd * tf), v = float3(max(w.x, max(w.y, w.z)), 0.0, min(w.x, min(w.y, w.z)));
        v.y = w.x + w.y + w.z - v.x - v.z;
        float3 g = abs(fract((e.ro + rd * tf) / 16.0 + 0.5) - 0.5) * 16.0;
        g = float3(w.x > 63.9 ? 9.0 : g.x, w.y > 63.9 ? 9.0 : g.y, w.z > 63.9 ? 9.0 : g.z);
        col += float3(0.035, 0.07, 0.12) * (0.12 + 1.6 * smoothstep(60.0, 64.0, v.y) + 0.8 * smoothstep(0.35, 0.05, min(g.x, min(g.y, g.z)))) * (0.35 + 0.5 * u.kick);
    }
    // the small picture says which atoms are near this pixel; their outlines are then exact at any resolution
    int2 c = int2(floor(in.uv * float2(float(BITW), float(BITH))));
    float best = 1e9, R = 0.5;
    uint id = 0u, seen = 0xffffffffu;
    float3 bp = float3(0.0);
    for (int k = 0; k < 9; k++) {
        int2 g = clamp(c + int2(k % 3 - 1, k / 3 - 1), int2(0), int2(BITW - 1, BITH - 1));
        uint v = img[g.y * BITW + g.x];
        if (v == 0xffffffffu || (v & 0xffffu) == seen) continue;
        seen = v & 0xffffu;
        float3 p = bitPos(now[seen].xyz), w = e.ro - p;
        float s = bitSize(p), b = dot(w, rd), d = b * b - dot(w, w) + s * s;
        if (d > 0.0 && -b - sqrt(d) < best) { best = -b - sqrt(d); id = seen; bp = p; R = s; }
    }
    if (best < 1e8) {
        float3 x = e.ro + rd * best, n = normalize(x - bp), L = normalize(float3(0.55, 0.75, 0.35)), s = bitLight(x + n * 0.5);
        uint4 at = now[id], hm = home[id];
        float dep = s.z * 4e9 - 1.1e7, lit = 0.0;
        int2 sc = int2(floor(s.xy * float(BITL) - 0.5));
        for (int k = 0; k < 4; k++) { int2 g = clamp(sc + int2(k % 2, k / 2), int2(0), int2(BITL - 1)); lit += float(sh[g.y * BITL + g.x]) > dep ? 0.25 : 0.0; }
        bool lost = at.x != hm.x || at.y != hm.y || at.z != hm.z;
        float tone = 0.8 + 0.4 * hash11(float(id));
        float3 alb = (at.w == 0u ? float3(0.95, 0.55, 0.16) : at.w == 1u ? float3(0.25, 0.70, 1.0) : float3(1.0, 0.24, 0.10)) * tone;
        float dif = max(dot(n, L), 0.0) * lit, fr = pow(1.0 - max(-dot(n, rd), 0.0), 4.0);
        col = alb * (float3(1.35, 1.2, 1.0) * dif + float3(0.05, 0.075, 0.13) * (0.65 + 0.35 * n.y) + float3(0.25, 0.08, 0.02) * max(-n.y, 0.0) * 0.4);
        col += pow(max(dot(reflect(rd, n), L), 0.0), 50.0) * lit * (at.w == 2u ? 0.15 : 0.9) + (at.w == 1u ? 0.7 : 0.25) * fr * float3(0.3, 0.5, 0.8);
        if (at.w == 1u) col += alb * (0.20 + 0.5 * u.arp);
        if (rest > 0.5 && bar > 3.0) col = lost ? mix(col, float3(1.2, 0.02, 0.07) * (0.25 + dif + 0.8 * u.kick), clamp(0.35 + length(bitPos(at.xyz - hm.xyz)) * 0.12, 0.0, 0.92)) : col + (bar < 12.0 ? alb * 0.9 * exp(-(bar - 10.0) * 5.0) : float3(0.0));
        col *= exp(-max(best - 90.0, 0.0) * 0.0045);
        if (id == 30011u && bar > 13.5 && bar < 14.7) col += float3(4.0, 4.0, 3.0);
    }
    col += float3(1.0, 0.45, 0.15) * exp(-max(bar - 2.0, 0.0) * 9.0) * (bar >= 2.0 ? 1.0 : 0.0) * exp(-dot(q, q) * 2.5) * 2.0;
    // the count of atoms that are back in their place, bit for bit
    float cell = u.res.y / 270.0;
    float2 lp = float2(in.uv.x * u.res.x - u.res.y * 0.045, in.uv.y * u.res.y - u.res.y * 0.045) / cell;
    int ch = int(floor(lp.x / 6.0)), row = int(floor(lp.y / 10.0));
    if (ch >= 0 && ch < 32 && lp.y >= 0.0 && row < 2) {
        float2 g = floor(float2(lp.x - float(ch) * 6.0, lp.y - float(row) * 10.0));
        uint sym = 32u, num = count[0];
        if (row == 0) {
            if (ch < 5) { uint p10 = ch == 0 ? 10000u : ch == 1 ? 1000u : ch == 2 ? 100u : ch == 3 ? 10u : 1u; sym = 48u + (num / p10) % 10u; }
            else if (ch > 5) sym = uint(BITSAY[ch - 6]);
        } else {
            int say = bar > 6.0 && bar < 8.0 ? 1 : bar > 14.0 && bar < 19.0 ? 2 : 0;
            if (say > 0 && float(ch) < (say == 1 ? bar - 6.0 : bar - 14.0) * 32.0) sym = uint(BITSAY[say * 32 + ch]);
        }
        col += glyphBit(sym, g) * (bar > 14.0 ? float3(1.2, 0.15, 0.2) : float3(0.75, 0.95, 1.1));
    }
    return float4(col, 1.0);
}
