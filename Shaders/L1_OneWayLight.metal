// 41. ONE WAY LIGHT - a sign whose light really runs, and only one way round. Haldane's model of 1988: waves on a honeycomb, each
// site also coupled to its second neighbours with a phase that makes left and right different. The inside then carries
// nothing and the rim carries a wave that cannot turn back: corners, holes and bites taken out of the letters do not
// stop or reflect it. For the first four bars the phase is off and the same pulses just splash about.
constant int OWX = 448, OWY = 104;
constant uchar OWTEXT[8] = { 'H', 'E', 'P', 'T', 'A', 'L', 'U', 'X' };
static float2 owSite(int i, int j) { return float2(1.7320508 * (float(i) + 0.5 * float(j & 1)), 1.5 * float(j)); }
static bool owInk(float2 c) {
    float ch = floor(c.x / 6.0), row = 6.0 - floor(c.y);
    return ch >= 0.0 && ch <= 7.0 && row >= 0.0 && row <= 6.0 && glyphBit(uint(OWTEXT[int(ch)]), float2(floor(c.x - ch * 6.0), row)) > 0.5;
}
static bool owSolid(int i, int j, float beat) {
    if (i < 1 || j < 1 || i >= OWX - 1 || j >= OWY - 1) return false;
    float2 p = owSite(i, j), c = (p - float2(14.0, 20.0)) / 16.0;             // 16 units per font pixel
    // strokes a little fatter than the font, so that pixels that touch at a corner are joined
    if (!owInk(c + float2(0.17, 0.17)) && !owInk(c + float2(-0.17, 0.17)) && !owInk(c + float2(0.17, -0.17)) && !owInk(c - float2(0.17, 0.17))) return false;
    if (beat > 32.0) for (int k = 0; k < 8; k++) {                            // damage, one bite per beat
        if (beat < 32.0 + float(k)) break;
        float2 h = float2(14.0 + (float(k) * 6.0 + (k == 3 ? 2.5 : k == 4 ? 0.5 : k == 7 ? 2.5 : 0.35)) * 16.0, 20.0 + (k % 2 == 0 ? 3.4 : 2.6) * 16.0);
        if (length(p - h) < 7.5) return false;
    }
    return true;
}
static float2 owNext(const device float4* w, int i, int j, int sub) { float4 v = w[j * OWX + i]; return sub == 0 ? v.xy : v.zw; }
kernel void way_step(constant U& u [[buffer(0)]], device float4* prev [[buffer(1)]], const device float4* now [[buffer(2)]], uint2 g [[thread_position_in_grid]]) {
    int i = int(g.x), j = int(g.y), at = j * OWX + i, p = j & 1;
    if (u.frame < 1.0 || !owSolid(i, j, u.beat)) { prev[at] = float4(0.0); return; }
    float t2 = 0.22 * smoothstep(15.0, 17.0, u.beat), dt = 0.22;
    int l = i + p - 1, r = i + p;
    // first neighbours, then the six second ones, alternately plus and minus around the circle; the other sublattice turns the other way
    float2 a = owNext(now, i, j, 1) + owNext(now, l, j - 1, 1) + owNext(now, r, j - 1, 1), b = owNext(now, i, j, 0) + owNext(now, l, j + 1, 0) + owNext(now, r, j + 1, 0);
    float2 sa = owNext(now, i + 1, j, 0) - owNext(now, r, j + 1, 0) + owNext(now, l, j + 1, 0) - owNext(now, i - 1, j, 0) + owNext(now, l, j - 1, 0) - owNext(now, r, j - 1, 0);
    float2 sb = owNext(now, i + 1, j, 1) - owNext(now, r, j + 1, 1) + owNext(now, l, j + 1, 1) - owNext(now, i - 1, j, 1) + owNext(now, l, j - 1, 1) - owNext(now, r, j - 1, 1);
    float2 ha = a + t2 * float2(-sa.y, sa.x), hb = b - t2 * float2(-sb.y, sb.x);
    float4 o = prev[at] * (1.0 - 0.0018) + 2.0 * dt * float4(ha.y, -ha.x, hb.y, -hb.x);       // d psi / dt = -i H psi
    float2 x = owSite(i, j);
    float bf = (fract(u.beat) - 0.22) / 0.085, puls = exp(-bf * bf), ph = u.frame * dt * 0.30;                                           // struck softly, in the middle of the gap: a hard blow would ring the inside too
    for (int k = 0; k < 8; k++) {
        float2 s = x - float2(14.0 + (float(k) * 6.0 + (k == 4 ? 2.0 : 0.0)) * 16.0 + 2.0, 20.0 + 7.0 * 16.0 - 3.0);
        float on = u.bar < 0.5 || u.beat < 16.0 ? 1.0 : (gmod(floor(u.beat), 4.0) == float(k % 4) ? 1.0 : 0.4);
        float f = exp(-dot(s, s) * 0.10) * puls * 2.4 * on;
        o += f * float4(cos(ph), -sin(ph), sin(ph), cos(ph));
    }
    prev[at] = o;
}
fragment float4 fs_way(VOut in [[stage_in]], constant U& u [[buffer(0)]], const device float4* w [[buffer(5)]]) {
    float bar = u.beat / 4.0, wide = 0.5 - 0.5 * cos(bar * TAU / 12.0);
    float3 mid = float3(388.0, 76.0, 0.0), ta = mid + float3(230.0 * sin(bar * 0.40 - 0.9) * wide, -4.0, 0.0);
    ta.x += u.mouse.x * 300.0;
    float3 ro = ta + float3(-70.0 * cos(bar * 0.31), -60.0 - 90.0 * u.mouse.y, 0.0) * wide + float3(0.0, -50.0, 345.0 - 215.0 * wide);
    float3 rd = camRay(centred(in.uv, u.res), ro, ta, 0.06 * sin(bar * 0.5) * wide, 1.35), col = float3(0.002, 0.0025, 0.005);
    if (rd.z >= -0.01) return float4(col, 1.0);
    float t = -ro.z / rd.z;
    float2 q = (ro + rd * t).xy;
    q.x = 776.0 - q.x;                                                        // the camera looks from behind
    float pix = t * 1.5 / u.res.y;                                            // size of a pixel on the sign
    int j0 = int(floor(q.y / 1.5));
    float3 glow = float3(0.0), site = float3(0.0);
    for (int dj = -2; dj <= 2; dj++) for (int di = -1; di <= 2; di++) {
        int j = j0 + dj, i = int(floor(q.x / 1.7320508 - 0.5 * float(j & 1))) + di;
        if (i < 0 || j < 0 || i >= OWX || j >= OWY) continue;
        bool solid = owSolid(i, j, u.beat);
        if (!solid) continue;  // outside the sign, way_step always writes zero
        float4 v = w[j * OWX + i];
        for (int k = 0; k < 2; k++) {
            float2 d = q - owSite(i, j) - float2(0.0, float(k)), a = k == 0 ? v.xy : v.zw;
            float r2 = dot(d, d), e = dot(a, a), lamp = smoothstep(0.42 + pix, 0.42 - pix, sqrt(r2));
            float3 hue = cosPal((e > 1e-18 ? atan2(a.y, a.x) : 0.0) / TAU + 0.02 * u.time, float3(0.0, 0.36, 0.62));
            hue = mix(hue * hue, float3(1.0, 0.45, 0.12), 0.25);
            glow += hue * min(e * 160.0, 7.0) * exp(-r2 * 0.40) * 0.24;
            site += lamp * (float3(0.014, 0.018, 0.028) + hue * min(e * 400.0, 15.0));
        }
    }
    col += (glow + site) * exp(-max(t - 500.0, 0.0) * 0.001);
    return float4(col, 1.0);
}
