// 28. TIME MIRROR - a word pressed into liquid metal runs off as waves, scatters among the posts and is
// lost in noise. Then time turns round. The wave equation has no arrow: stepped backwards it gathers every
// ripple up again, exactly. Two seas are run at once and swapped while both are noise, so the chaos of one
// word focuses into the next.
constant int EW = 768;
constant int EH = 432;
constant uchar ECHO_WORDS[64] = {
    'T','I','M','E',' ',' ',' ',' ', 'R','E','T','U','R','N','S',' ', 'N','O','T','H','I','N','G',' ', 'I','S',' ','L','O','S','T',' ',
    'C','H','A','O','S',' ',' ',' ', 'R','E','M','E','M','B','E','R', 'E','V','E','R','Y',' ',' ',' ', 'W','A','V','E',' ',' ',' ',' ' };
// distance to the nearest post, in cells
static float echoPost(float2 p) {
    float d = 1e3;
    for (int i = 0; i < 24; i++) {
        float f = float(i), side = (i & 1) == 0 ? 0.0 : 1.0;
        float2 c = float2((f * 0.5 + 0.2 + 0.6 * hash11(f + 3.0)) / 12.3 * float(EW), mix(24.0 + 98.0 * hash11(f * 1.7), float(EH) - 24.0 - 98.0 * hash11(f * 2.3), side));
        d = min(d, length(p - c) - 6.0 - 7.0 * hash11(f * 3.1));
    }
    return d;
}
static float echoWord(float2 p, int k) {
    const float CELL = 13.0;
    int n = 0;
    k = int(gmod(float(k), 8.0));
    for (int i = 0; i < 8; i++) if (ECHO_WORDS[k * 8 + i] != 32u) n = i + 1;
    float2 q = (p - 0.5 * float2(float(EW), float(EH))) / CELL + float2(float(n) * 3.0 - 0.5, 3.5), b = floor(q);
    float s = 0.0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {                // rounded strokes
        float2 c = b + float2(float(x), float(y));
        float g = floor(c.x / 6.0);
        if (g < 0.0 || g >= float(n)) continue;
        float2 d = q - c - 0.5;
        s += glyphBit(uint(ECHO_WORDS[k * 8 + int(g)]), float2(c.x - g * 6.0, c.y)) * exp(-dot(d, d) * 2.4);
    }
    return 1.0 - exp(-1.6 * s);
}
// frame = cycle number. Both time levels equal: the sea is at rest, so past and future are mirror images.
kernel void echo_drop(constant U& u [[buffer(0)]], device float2* a [[buffer(1)]], device float2* b [[buffer(2)]], uint2 g [[thread_position_in_grid]]) {
    float2 p = float2(g) + 0.5;
    int k = int(u.frame);
    float2 h = float2(echoWord(p, k), echoWord(p, k + 1));
    a[g.y * uint(EW) + g.x] = h;
    b[g.y * uint(EW) + g.x] = h;
}
// One leapfrog step: old becomes the level beyond now. Swap the two buffers and it runs the other way.
kernel void echo_step(device const float2* now [[buffer(1)]], device float2* old [[buffer(2)]], constant float* post [[buffer(3)]], uint2 g [[thread_position_in_grid]]) {
    uint i = g.y * uint(EW) + g.x;
    if (g.x == 0u || g.y == 0u || g.x == uint(EW - 1) || g.y == uint(EH - 1) || post[i] < 0.0) { old[i] = float2(0.0); return; }
    uint w = uint(EW);
    float2 side = now[i - 1u] + now[i + 1u] + now[i - w] + now[i + w], diag = now[i - w - 1u] + now[i - w + 1u] + now[i + w - 1u] + now[i + w + 1u];
    old[i] = 2.0 * now[i] - old[i] + 0.30 * ((4.0 * side + diag - 20.0 * now[i]) / 6.0);
}
kernel void echo_post(device float* post [[buffer(3)]], uint2 g [[thread_position_in_grid]]) { post[g.y * uint(EW) + g.x] = echoPost(float2(g) + 0.5); }
// height, gradient, post. Of the two seas the one that holds a word at its end of the cycle is shown.
kernel void echo_show(constant U& u [[buffer(0)]], device const float2* now [[buffer(1)]], constant float* post [[buffer(3)]], texture2d<float, access::write> dst [[texture(0)]],
                      uint2 g [[thread_position_in_grid]]) {
    float c = fract(u.beat * 0.125), k = smoothstep(0.40, 0.60, c), far = 1.0 - abs(2.0 * c - 1.0);
    uint x0 = g.x > 0u ? g.x - 1u : 0u, x1 = min(g.x + 1u, uint(EW - 1)), y0 = g.y > 0u ? g.y - 1u : 0u, y1 = min(g.y + 1u, uint(EH - 1)), w = uint(EW);
    float2 m = float2(1.0 - k, k) * (1.0 + 2.2 * smoothstep(0.0, 0.5, far));        // the noise is spread thin: raise it a little
    float h = dot(now[g.y * w + g.x], m);
    float dx = dot(now[g.y * w + x1] - now[g.y * w + x0], m), dy = dot(now[y1 * w + g.x] - now[y0 * w + g.x], m);
    dst.write(float4(h, dx * 0.5, dy * 0.5, post[g.y * w + g.x]), g);
}
static float3 echoRoom(float3 r, constant U& u) {
    float3 a = neon(0.55 + 0.11 * u.chord), b = neon(0.08 + 0.11 * u.chord);
    float3 c = mix(float3(0.006, 0.008, 0.020), float3(0.026, 0.032, 0.062), smoothstep(-0.1, 0.9, r.y));
    float p = atan2(r.x, r.z);
    c += (0.15 + a) * 0.85 * smoothstep(0.10, 0.02, abs(r.x + 0.34)) * smoothstep(0.35, 0.6, r.y);       // two long strip lights
    c += (0.15 + b) * 0.85 * smoothstep(0.10, 0.02, abs(r.x - 0.40)) * smoothstep(0.35, 0.6, r.y);
    c += float3(1.0, 0.92, 0.80) * 1.1 * smoothstep(0.09, 0.02, abs(r.z - 0.74)) * (0.5 + u.kick);
    c += 0.10 * a * (0.5 + 0.5 * cos(p * 5.0)) * smoothstep(0.6, 0.1, r.y);
    return c;
}
fragment float4 fs_echo(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float> sea [[texture(0)]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float a = 0.22 * sin(u.time * 0.21) + u.mouse.x;
    float3 ro = float3(3.0 * sin(a), 3.3 + u.mouse.y, -2.35 * cos(a)), rd = camRay(centred(in.uv, u.res), ro, float3(0.0, 0.0, -0.05), 0.0, 2.85);
    float t = -ro.y / min(rd.y, -1e-3);
    float3 p = ro + rd * t;
    float2 q = float2(p.x / 3.84, -p.z / 2.16) + 0.5;
    float2 e = min(q, 1.0 - q) * float2(3.84, 2.16);
    float in1 = smoothstep(0.0, 0.012, min(e.x, e.y));
    float3 col = echoRoom(rd, u) * 0.12;
    if (min(e.x, e.y) > -0.05) {
        float4 s = sea.sample(smp, q);
        // the wave is seen a little deeper than the surface: parallax gives the letters body
        s = sea.sample(smp, q + rd.xz / max(-rd.y, 0.2) * float2(1.0 / 3.84, -1.0 / 2.16) * -0.05 * clamp(s.x, -1.0, 1.0));
        float3 n = normalize(float3(-s.y * 4.2, 1.0, s.z * 4.2));
        float fr = pow(1.0 - max(-dot(n, rd), 0.0), 5.0);
        float3 metal = mix(float3(0.95, 0.72, 0.42), float3(0.70, 0.80, 0.95), smoothstep(0.55, -0.15, s.x));  // gold where it stands high
        float3 liquid = echoRoom(reflect(rd, n), u) * mix(metal, float3(1.0), fr);
        float c = fract(u.beat * 0.125), home = smoothstep(0.80, 1.0, abs(2.0 * c - 1.0));
        liquid += float3(1.0, 0.55, 0.16) * pow(clamp(s.x, 0.0, 1.0), 3.0) * home * (0.55 + 0.5 * u.kick);
        liquid += float3(0.10, 0.45, 1.0) * dot(s.yz, s.yz) * 3.0 * (1.0 - home);
        float2 fq = q * float2(float(EW), float(EH));
        if (s.w < 1.5) {                                                    // steel posts, lit rim
            float3 m = normalize(float3(0.0, 1.0, 0.0) + 0.6 * float3(sin(fq.x), 0.0, cos(fq.y)) * smoothstep(-3.0, 0.0, s.w) * 0.2);
            float rim = smoothstep(2.2, 0.0, abs(s.w + 0.6));
            liquid = mix(liquid, echoRoom(reflect(rd, m), u) * 0.25 + rim * neon(0.55 + 0.11 * u.chord) * (0.35 + 1.4 * ago(hist, length(p.xz) * 0.3).y), smoothstep(1.5, 0.0, s.w));
        }
        col = mix(col + neon(0.55 + 0.11 * u.chord) * 0.9 * smoothstep(0.05, 0.0, abs(min(e.x, e.y))), liquid, in1);
    }
    return float4(col, 1.0);
}
