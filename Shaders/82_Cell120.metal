// 10. 120-CELL - the four-dimensional dodecahedron, turning in 4D and projected like
// a cluster of soap bubbles. Found by folding space with the four mirrors of H4.
// Frame chosen so that four of its mirrors are the coordinate planes: abs() does those for free
// and two more reflections per round reach the fundamental chamber in eight rounds, always.
constant float4 H4A = float4(-0.809017, 0.0, -0.5, 0.309017);
constant float4 H4B = float4(0.0, -0.5, 0.809017, -0.309017);
constant float4 H4V = float4(0.1350454, 0.0, 0.3535534, 0.9256148);          // vertex
constant float4 H4E = float4(-0.9908394, 0.0, 0.0481872, 0.1261557);         // edge direction, orthonormal to it
struct Cell { float d; float w; float vert; };

static float4 cellTurn(float3 x, constant U& u) {
    float r2 = dot(x, x);
    float4 p = float4(2.0 * x, 1.0 - r2) / (1.0 + r2);
    p.xw = rot2(u.time * 0.21 + 0.10 * u.bass) * p.xw;
    p.yz = rot2(u.time * 0.16) * p.yz;
    p.zw = rot2(0.5 * sin(u.time * 0.13)) * p.zw;
    return p;
}
static Cell cellMap(float3 x, constant U& u) {
    float r2 = dot(x, x);
    float4 p = cellTurn(x, u);
    Cell o;
    o.w = p.w;
    for (int k = 0; k < 8; k++) {
        p = abs(p);
        p -= 2.0 * min(dot(p, H4A), 0.0) * H4A;
        p -= 2.0 * min(dot(p, H4B), 0.0) * H4B;
    }
    float a = dot(p, H4V), b = max(dot(p, H4E), 0.0);
    float edge = acos(clamp(sqrt(a * a + b * b), -1.0, 1.0));
    float vert = acos(clamp(a, -1.0, 1.0));
    float sc = 0.5 * (1.0 + r2);                                             // sphere -> space
    o.vert = vert;
    o.d = min(edge - 0.018, vert - 0.045 - 0.022 * u.kick) * sc;
    return o;
}
fragment float4 fs_cell(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.14 + u.mouse.x * 2.0;
    float3 ro = float3(sin(a) * 3.1, 0.7 * sin(u.time * 0.21) + u.mouse.y * 2.0, cos(a) * 3.1);
    float3 rd = camRay(uv, ro, float3(0.0), 0.2 * sin(u.time * 0.15), 1.5);
    float t = 0.35 + 0.03 * hash21(in.uv * u.res);
    float3 glow = float3(0.0), col = float3(0.0);
    bool hit = false;
    for (int i = 0; i < 72; i++) {
        float3 p = ro + rd * t;
        Cell c = cellMap(p, u);
        // each beat sweeps the hypersphere from pole to pole
        float beat = ago(hist, (c.w * 0.5 + 0.5) * 0.7).x;
        float3 h = neon(0.55 + c.w * 0.28 + 0.06 * u.chord);
        glow += h * h * (0.06 + 1.1 * beat) * 0.0032 / (abs(c.d) + 0.006) * exp(-t * 0.22) * min(c.d + 0.004, 0.08) * 5.0;
        if (c.d < 0.0009 * t) { hit = true; break; }
        t += c.d * 0.85;
        if (t > 11.0) break;
    }
    float3 bg = float3(0.010, 0.012, 0.030) + 0.05 * neon(0.6 + 0.06 * u.chord) * exp(-dot(uv, uv) * 1.2) * (0.3 + u.snare);
    col = bg;
    if (hit) {
        float3 p = ro + rd * t;
        float2 e = float2(0.0008, -0.0008) * t;
        float3 n = normalize(e.xyy * cellMap(p + e.xyy, u).d + e.yyx * cellMap(p + e.yyx, u).d +
                             e.yxy * cellMap(p + e.yxy, u).d + e.xxx * cellMap(p + e.xxx, u).d);
        Cell c = cellMap(p, u);
        float3 r = reflect(rd, n);
        float fr = 0.25 + 0.75 * pow(1.0 - clamp(-dot(n, rd), 0.0, 1.0), 4.0);
        float bands = smoothstep(0.55, 0.75, sin(r.y * 7.0 + u.time * 0.6)) + 1.5 * smoothstep(0.90, 0.97, dot(r, normalize(float3(0.5, 0.7, 0.4))));
        float3 h = neon(0.55 + c.w * 0.28 + 0.06 * u.chord);
        float node = smoothstep(0.075, 0.05, c.vert);
        float beat = ago(hist, (c.w * 0.5 + 0.5) * 0.7).x;
        col = mix(h * h * 0.10, float3(0.9, 0.95, 1.1) * mix(float3(1.0), h, 0.45), fr * bands * 0.7);
        col += h * h * max(dot(n, normalize(float3(0.3, 0.8, 0.5))), 0.0) * 0.45;
        col += (h + 0.25) * node * (0.18 + 1.0 * beat) + h * h * 0.45 * beat;
        col = mix(bg, col, exp(-t * t * 0.016));
    }
    col += glow;
    return float4(col / (1.0 + 0.22 * max(col.x, max(col.y, col.z))), 1.0);
}
