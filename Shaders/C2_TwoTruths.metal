// 29. TWO TRUTHS - 655 360 sparks that look like a random cloud. Seen from the front they spell one word,
// from the side another. Every spark takes its x from a stroke of the first word and its z from a stroke of
// the second in the same row, so both words are written completely and neither can be seen from elsewhere.
constant uchar TRUTHS[50] = { 'C','H','A','O','S', 'O','R','D','E','R', 'L','I','G','H','T', 'S','H','A','D','E', 'S','O','U','N','D', 'S','I','G','H','T',
                              'T','R','U','T','H', 'D','O','U','B','T', 'N','I','G','H','T', 'F','L','A','M','E' };
constant float3 TCELL = float3(0.105, 0.17, 0.105);
static float truthBit(int word, float x, float y) {
    float g = floor(x / 6.0);
    return glyphBit(uint(TRUTHS[word * 5 + int(g)]), float2(x - g * 6.0, y));
}
static float3 truthSpot(uint id, int pair) {
    float s = float(id & 4095u) + 0.37 * float(pair), r = float(id >> 12);
    float2 c = float2(0.0);
    for (int i = 0; i < 24; i++) {                                           // darts at the first word until one sticks
        float f = float(i);
        c = floor(float2(hash31(float3(s, r, f)) * 29.0, hash31(float3(r + 71.0, s, f + 9.0)) * 7.0));
        if (truthBit(pair * 2, c.x, c.y) > 0.5) break;
    }
    float z = 0.0;
    for (int i = 0; i < 24; i++) {                                           // then at the same row of the second
        z = floor(hash31(float3(s + 13.0, r + 5.0, float(i) + 40.0)) * 29.0);
        if (truthBit(pair * 2 + 1, z, c.y) > 0.5) break;
    }
    float3 j = float3(hash31(float3(s, 3.0, r)), hash31(float3(5.0, s, r)), hash31(float3(s, r, 7.0)));
    return (float3(c.x, 6.0 - c.y, z) + 0.06 + 0.88 * j - float3(14.5, 3.5, 14.5)) * TCELL;
}
// 0 = front, 1 = side. Four bars per pair of words: read, swing, read, and back while the cloud re-forms.
static float truthTurn(constant U& u) {
    float b = gmod(u.beat * 0.25, 4.0);
    return smoothstep(1.30, 2.15, b) - smoothstep(3.25, 4.0, b);
}
kernel void truth_cast(constant U& u [[buffer(0)]], device float4* pts [[buffer(1)]], uint2 g [[thread_position_in_grid]]) {
    uint id = g.y * 4096u + g.x;
    float b = u.beat * 0.0625, k = floor(b);
    int now = int(gmod(k, 5.0)), next = int(gmod(k + 1.0, 5.0));
    float h = hash31(float3(float(g.x), float(g.y), 2.0));
    float e = smoothstep(0.0, 1.0, clamp(((b - k) * 4.0 - 3.05 - 0.45 * h) / 0.45, 0.0, 1.0));
    float3 p = e < 1.0 ? truthSpot(id, now) : float3(0.0);
    if (e > 0.0) {
        float3 q = truthSpot(id, next);
        p = mix(p, q, e);
        float w = sin(PI * e);
        p += w * 0.9 * (float3(vnoise(p * 1.7 + 3.0), vnoise(p * 1.7 + 19.0), vnoise(p * 1.7 + 37.0)) - 0.5) + w * 0.35 * float3(-p.z, 0.0, p.x);
    }
    pts[id] = float4(p, h);
}
vertex PV vs_truth(uint id [[vertex_id]], constant U& u [[buffer(0)]], const device float4* pts [[buffer(3)]]) {
    float4 s = pts[id];
    float turn = truthTurn(u), off = turn * (1.0 - turn) * 4.0;                // off: how far from either reading position
    float a = turn * 0.5 * PI + u.mouse.x * 1.5, el = 0.42 * off + u.mouse.y;
    float3 p = s.xyz;
    uint kind = id % 6u;                                                      // two in six sparks print the words on the walls behind
    float3 c1 = float3(1.0, 0.50, 0.14), c2 = float3(0.16, 0.62, 1.0);
    float3 c = mix(c1, c2, turn) * 0.9 + 0.12;
    float wall = 0.0;
    if (kind == 0u) { p.z = 2.35; c = c1; wall = 1.0; }
    if (kind == 1u) { p.x = -2.35; c = c2; wall = 1.0; }
    float3 f = float3(sin(a) * cos(el) * -1.0, -sin(el), cos(a) * cos(el));
    float3 r = normalize(cross(float3(0.0, 1.0, 0.0), f)), up = cross(f, r);
    float z = dot(p, f) + 7.0;
    float persp = mix(7.0, z, smoothstep(0.0, 0.5, max(off, abs(u.mouse.x) + abs(u.mouse.y))));     // exact parallel view where the word is read
    float2 xy = float2(dot(p, r), dot(p, up) - 0.05) * 3.55 / persp;
    float px = u.res.y / 1080.0, tw = 0.5 + 0.5 * sin(u.time * (2.0 + 5.0 * s.w) + s.w * 400.0);
    float hot = pow(tw, 12.0);
    PV o;
    o.pos = float4(shake(float2(xy.x * u.res.y / u.res.x, xy.y), u), 0.5, 1.0);
    o.size = max(1.9 * px * 7.0 / persp, 1.2);
    float inten = wall > 0.5 ? 0.020 * off : 0.030 + 0.035 * u.kick * (1.0 - off) + 0.16 * hot * (0.4 + u.hat);
    o.col = c * inten * 3.6 / (o.size * o.size) * px * px;
    return o;
}
