// What the intro has and the show does not: two scenes of 16384 blocks, warp stars and the cracktro layer.
static MfF msCam(MfF F, float t) {
    float3 ro, ta;
    if (F.var == 10) { float c = gmod(floor(F.beatNo / 8.0), 3.0); ro = float3(sin(t * 0.37) * (c == 1.0 ? 3.0 : 9.0), c == 0.0 ? 34.0 : c == 1.0 ? 9.0 : 62.0, -8.0); ta = float3(sin(t * 0.37 + 1.2) * 6.0, c == 2.0 ? -10.0 : 6.0, 60.0); }
    else { float a = t * 0.22 + floor(F.beatNo / 8.0) * 1.9, d = gmod(floor(F.beatNo / 8.0), 2.0) < 1.0 ? 96.0 - gmod(F.beatNo, 8.0) * 3.0 : 58.0; ro = float3(sin(a) * d, 26.0 * sin(t * 0.17), -cos(a) * d); ta = float3(0.0); }
    ro += float3(hash11(F.beatNo * 3.1) - 0.5, hash11(F.beatNo * 5.7) - 0.5, 0.0) * F.dk * 1.6;
    float roll = 0.12 * sin(t * 0.4) + 0.06 * F.ds;
    F.ro = ro; F.f = normalize(ta - ro); F.r = normalize(cross(float3(sin(roll), cos(roll), 0.0), F.f)); F.up = cross(F.f, F.r); F.zoom = 1.35 * (1.0 - 0.13 * F.dk); return F;
}
// the superformula-like surface the colossus wears: four of them, one every eight beats
static float msRadius(int s, float3 d, float t) {
    float th = atan2(d.z, d.x), ph = acos(clamp(d.y, -1.0, 1.0));
    float k = s == 0 ? sin(6.0 * th) * sin(5.0 * ph) : s == 1 ? sin(3.0 * th + ph * 6.0) : s == 2 ? abs(sin(ph * 9.0 - t * 2.0)) - 0.5 : sin(9.0 * th) * sin(2.0 * ph) + sin(12.0 * ph);
    return 25.0 * (1.0 + 0.34 * k);
}
vertex MfV vs_mass(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
    MfF F = msCam(fr[0], u.frame); int i = int(iid); float h = hash11(float(i) * 0.713 + 1.0), t = u.frame, hot = 0.0;
    float3 p, ax = float3(1.0, 0.0, 0.0), ay = float3(0.0, 1.0, 0.0), e, col = h < 0.6 ? INK * 7.0 : h < 0.85 ? float3(0.22, 0.21, 0.19) : PAPER * 0.8;
    if (F.var == 10) {                                                          // MEGALOPOLIS
        int gx = i % 128, gz = i / 128; float x = (float(gx) - 63.5) * 2.5, z = gmod(float(gz) * 2.5 - F.travel * 1.3, 320.0) - 12.0;
        float road = step(5.0, abs(x)), hgt = (0.5 + 30.0 * pow(hash11(h * 91.0), 6.0) + 5.0 * h) * road + 0.15;
        hgt *= 1.0 + road * (F.dk * 0.45 * step(0.6, fract(h * 13.0)) + F.db * 0.3 * max(sin(x * 0.11 + z * 0.07), 0.0));
        float grow = clamp((300.0 - z) / 60.0, 0.0, 1.0); hgt *= grow;
        float ring = exp(-pow((length(float2(x, z)) - F.sage * 190.0) * 0.22, 2.0)) * F.ds;
        hot = max(ring, road < 0.5 && fract(z * 0.05 + t * 0.7) < 0.12 ? 0.9 : 0.0);
        p = float3(x, -16.0 + hgt * 0.5, z); e = float3(1.0, hgt * 0.5, 1.0);
    } else {                                                                    // COLOSSUS
        if (i < 12288) {
            float y = 1.0 - 2.0 * (float(i) + 0.5) / 12288.0, r = sqrt(max(1.0 - y * y, 0.0)), a = 2.399963 * float(i); float3 d = float3(r * cos(a), y, r * sin(a));
            float R = mix(msRadius(F.sa, d, t), msRadius(F.sb, d, t), smoothstep(0.0, 1.0, F.m));
            float spike = step(0.94, hash11(h * 7.0 + F.beatNo)) * F.dk;
            ay = d; ax = normalize(cross(float3(0.01, 1.0, 0.0), d)); e = float3(0.55, 0.9 + 9.0 * spike + 1.5 * pow(h, 6.0), 0.55);
            p = d * (R + e.y * 0.5 + sin(F.m * PI) * 9.0 * (h - 0.3));
            hot = max(spike, exp(-pow((d.y - 1.0 + F.sage * 5.0) * 9.0, 2.0)) * F.ds);
        } else {                                                                // three rings round it
            int k = (i - 12288) % 3; float a = float((i - 12288) / 3) / 1365.333 * TAU + t * (k == 1 ? -0.3 : 0.22), R = 43.0 + 7.0 * float(k);
            float3 n = normalize(float3(sin(float(k) * 2.1 + t * 0.11), 1.0, cos(float(k) * 1.3))), e1 = normalize(cross(n, float3(0.0, 0.3, 1.0))), e2 = cross(n, e1), d = e1 * cos(a) + e2 * sin(a);
            p = d * (R + (h - 0.5) * 3.5); ax = cross(n, d); ay = n; e = float3(0.2 + 0.5 * h, 0.2 + 1.6 * F.db * step(0.7, h), 0.4); hot = step(0.985, fract(a / TAU * 3.0 - t * 0.4));
        }
    }
    int q = int(vid) / 6, c = int(vid) % 6, face = q; float cu = c == 1 || c == 4 || c == 5 ? 1.0 : -1.0, cv = c == 2 || c == 3 || c == 5 ? 1.0 : -1.0, s = face % 2 == 0 ? 1.0 : -1.0; int k = face / 2;
    float3 cube = k == 0 ? float3(s, cu, cv) : k == 1 ? float3(cv, s, cu) : float3(cu, cv, s), az = cross(ax, ay);
    float3 w = p + ax * cube.x * e.x + ay * cube.y * e.y + az * cube.z * e.z, nl = k == 0 ? float3(s, 0.0, 0.0) : k == 1 ? float3(0.0, s, 0.0) : float3(0.0, 0.0, s);
    MfV o; o.w = w; o.n = ax * nl.x + ay * nl.y + az * nl.z; o.col = mix(col, RED * 1.5, smoothstep(0.25, 0.5, hot)); o.q = float2(cube.x + cube.z, k == 1 ? 0.0 : cube.y * e.y); o.hot = hot; o.kind = k == 1 ? 1.0 : 0.0; o.pos = mfProject(F, w, u); return o;
}
static float3 msBack(float2 p, constant U& u, float dk) {
    float sun = smoothstep(0.015, 0.0, length(p - float2(0.0, 0.12)) - 0.55 - 0.04 * dk) * step(0.0, sin((p.y - u.frame * 0.05) * 90.0) + (p.y - 0.05) * 5.0);
    return mix(float3(0.010, 0.010, 0.010) + float3(0.10, 0.09, 0.08) * exp(-abs(p.y + 0.1) * 4.0), RED * 0.9, sun);
}
fragment float4 fs_mass(MfV in [[stage_in]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
    MfF F = msCam(fr[0], u.frame); float3 n = normalize(in.n), d = F.ro - in.w; float dist = length(d); float3 view = d / max(dist, 1e-3), l = normalize(float3(-0.5, 0.7, -0.45));
    float3 col = in.col; if (F.var == 10 && in.kind < 0.5 && fract(in.q.y * 0.8) < 0.45 && hash21(floor(float2(in.q.x * 3.0, in.q.y * 0.8)) + floor(in.w.xz * 0.4)) > 0.7) col = PAPER * (1.3 + 1.2 * F.dh);
    float3 c = col * (float3(1.7, 1.65, 1.55) * max(dot(n, l), 0.0) + 0.22) + PAPER * 0.35 * pow(1.0 - max(dot(n, view), 0.0), 3.0) + RED * in.hot * 1.2;
    float2 p = float2(dot(-d, F.r), dot(-d, F.up)) * F.zoom / max(dot(-d, F.f), 1.0);
    return epOut(mix(msBack(p, u, F.dk), c, exp(-pow(max(dist - 30.0, 0.0) * (F.var == 10 ? 0.0062 : 0.0045), 1.7))));
}
fragment float4 fs_skyx(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant MfF* fr [[buffer(10)]]) {
    MfF F = fr[0]; float2 p = centred(in.uv, u.res); float3 c = F.var >= 10 ? msBack(p, u, F.dk) : mfSkyOf(in.uv, u, fr);
    float a = atan2(p.y, p.x) / TAU * 160.0, cell = floor(a), r = length(p), z = fract(hash11(cell + 7.0) - u.frame * (0.25 + 0.5 * hash11(cell)) - F.dk * 0.03);
    float star = smoothstep(0.09 + 0.1 * F.dk, 0.0, abs(r * z - 0.11)) * step(abs(fract(a) - 0.5), 0.09) * step(0.45, hash11(cell + 3.0));
    if (F.var == 2 || F.var == 4 || F.var >= 5) c += PAPER * star * min(r, 1.0) * 1.3;
    return epOut(c);
}
static float msText(constant uchar* s, int len, float2 p, bool wrap) {
    if (p.y < 0.0 || p.y >= 7.0) return 0.0;
    int i = int(floor(p.x / 6.0)); if (wrap) i = ((i % len) + len) % len; else if (i < 0 || i >= len) return 0.0;
    return glyphBit(uint(s[i]), float2(floor(gmod(p.x, 6.0)), floor(p.y)));
}
// the cracktro layer: raster bars, sine scroller, the logo, the name of the part, and the cut
fragment float4 fs_fx(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant uchar* name [[buffer(1)]], constant uchar* scroll [[buffer(2)]]) {
    float2 xy = in.uv * u.res; float W = u.res.x, H = u.res.y, t = u.frame, a = 0.0; float3 c = float3(0.0);
    for (int i = 0; i < 10; i++) {                                                    // two sets of copper bars, top and bottom
        float fi = float(i), y = (i < 5 ? 0.045 : 0.955) + 0.03 * sin(u.beat * PI * 0.25 + fi * 0.7), d = abs(in.uv.y - y) / 0.008;
        if (d < 1.0) { c = mix(i % 5 < 2 ? RED * 1.6 : PAPER, INK, d * d) * (1.0 + 0.5 * exp(-fract(u.beat) * 5.0)); a = 1.0; }
    }
    float px = max(floor(H / 120.0), 2.0); float x = xy.x / px + t * 42.0;              // scroller
    float y = (xy.y - H * 0.815) / px + 5.0 * sin(x * 0.045 + t * 3.0);
    if (msText(scroll, int(u.chord), float2(x, y), true) > 0.5) { c = mix(PAPER * 1.3, RED * 1.5, step(3.5, y)); a = 1.0; }
    else if (msText(scroll, int(u.chord), float2(x - 1.0, y - 1.0), true) > 0.5) { c = INK; a = 1.0; }
    if (t < 9.0) {                                                                    // the logo: eight letters that drop in
        float q = floor(W / 60.0); float2 l = float2((xy.x - W * 0.5) / q + 24.0, (xy.y - H * 0.38) / q); int i = int(floor(l.x / 6.0));
        l.y -= -3.0 * sin(t * 4.0 + float(i) * 0.6) - 40.0 * pow(clamp(1.0 - t * 1.4 + float(i) * 0.07, 0.0, 1.0), 2.0) + 40.0 * pow(clamp(t - 8.0, 0.0, 1.0), 2.0);
        const float2 sh = float2(0.45, 0.45);
        if (msText(name, 8, l, false) > 0.5) { c = mix(PAPER * 1.5, RED * 1.6, step(0.5, fract(l.y * 0.5 - t * 2.0))); a = 1.0; }
        else if (msText(name, 8, l - sh, false) > 0.5) { c = INK; a = 1.0; }
    } else {
        float2 l = (xy - float2(px * 8.0, H * 0.12)) / px;
        if (u.st < 3.0 && msText(name, int(u.textLen), l, false) > 0.5) { c = PAPER; a = 1.0; }
    }
    float flash = exp(-u.st * 9.0) * step(1.0, t), fade = max(1.0 - smoothstep(0.0, 0.6, t), smoothstep(u.time - 0.12, u.time, u.st));
    c = mix(c, PAPER * 1.4, flash * 0.6); a = max(a, flash * 0.6);
    return float4(mix(c, float3(0.0), fade), max(a, fade));
}
