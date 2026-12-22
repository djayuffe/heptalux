// 22. SOAP OPERA - bubbles whose colours are computed, not painted: interference in a water
// film that drains, is stirred by a real fluid and thins towards black before it bursts on the beat.
static float3 filmColour(float nm, float ct) {                                // thickness, cos of refraction angle
    float3 lam = float3(612.0, 549.0, 464.0);
    float3 s = sin(TAU * 1.33 * nm * ct / lam);                              // half-wave loss included
    float damp = exp(-nm * 0.00055);
    float3 c = mix(float3(0.42), s * s, damp);
    return max(mix(float3(dot(c, float3(0.33))), c, 1.35), float3(0.0));
}
static float3 soapRoom(float3 d, constant U& u) {
    float3 a = neon(0.62 + 0.06 * u.chord), b = neon(0.95 + 0.06 * u.chord);
    float3 c = mix(a * a * 0.05, b * b * 0.07, smoothstep(-0.6, 0.8, d.y)) + 0.004;
    float2 w = float2(atan2(d.x, d.z), d.y);
    float2 q = abs(fract(float2(w.x * 0.955 + 0.15, w.y * 1.4 + 0.30)) - 0.5);        // tall window panes
    float pane = smoothstep(0.46, 0.43, q.x) * smoothstep(0.45, 0.41, q.y) * smoothstep(0.015, 0.035, q.x) * smoothstep(0.02, 0.05, q.y);
    float on = smoothstep(-0.35, -0.2, d.y) * smoothstep(0.85, 0.7, d.y) * smoothstep(-0.1, 0.35, cos(w.x * 2.0 + 0.6));
    return c + float3(1.5, 1.6, 1.8) * pane * on * (0.8 + 0.5 * u.kick);
}
static float3 soapCentre(int i, constant U& u) {
    if (i == 0) return float3(0.10 * sin(u.time * 0.7), 0.08 * sin(u.time * 0.9), 0.0);
    float f = float(i), h1 = hash11(f * 3.7 + 1.0), h2 = hash11(f * 5.3 + 2.0);
    float life = 8.0 + 8.0 * floor(h1 * 3.0), age = gmod(u.beat + floor(h2 * 8.0) * 2.0, life) / life;
    return float3((h1 - 0.5) * 6.4 + 0.3 * sin(u.time * 0.6 + f), -2.4 + 4.6 * age + 0.15 * sin(u.time + f * 2.0), (h2 - 0.5) * 4.5);
}
fragment float4 fs_soap(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]], texture2d<float> flow [[texture(0)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.10 + u.mouse.x * 2.0;
    float3 ro = float3(sin(a) * 5.2, 0.3 * sin(u.time * 0.2) + u.mouse.y * 2.0, cos(a) * 5.2);
    float3 rd = camRay(uv, ro, float3(0.0), 0.1 * sin(u.time * 0.17), 1.8);
    float3 col = soapRoom(rd, u) * 0.16;
    float vig = exp(-dot(uv, uv) * 0.5);
    col *= vig;
    // paint back to front: rank the bubbles by distance along the view axis
    float depth[12];
    for (int i = 0; i < 12; i++) depth[i] = length(soapCentre(i, u) - ro);
    for (int n = 0; n < 12; n++) {
        int i = 0;
        for (int k = 1; k < 12; k++) if (depth[k] > depth[i]) i = k;
        depth[i] = -1.0;
        float f = float(i), h1 = hash11(f * 3.7 + 1.0), h2 = hash11(f * 5.3 + 2.0), h3 = hash11(f * 7.9 + 3.0);
        float life = 8.0 + 8.0 * floor(h1 * 3.0);                            // in beats, so they burst on one
        float age = i == 0 ? 0.35 + 0.5 * u.phase : (gmod(u.beat + floor(h2 * 8.0) * 2.0, life)) / life;
        float rad = i == 0 ? 1.45 : (0.20 + 0.42 * h3) * smoothstep(0.0, 0.12, age);
        float3 c = soapCentre(i, u);
        float left = (1.0 - age) * life;                                     // beats until it pops
        float3 w = ro - c;
        float b = dot(w, rd), pd2 = dot(w, w) - b * b;
        if (b > 0.0) continue;
        if (i > 0 && left > life - 0.6) {                                    // droplets of the one that just burst
            float el = life - left;
            float3 cp = float3(c.x, 2.2, c.z);
            float3 wp = ro - cp;
            float d = length(wp - rd * dot(wp, rd));
            float an = atan2(dot(cross(rd, float3(0, 1, 0)), wp), wp.y);
            float rr = 0.45 + el * 1.1;
            col += float3(0.8, 0.9, 1.0) * smoothstep(0.05, 0.0, abs(d - rr)) * step(0.55, hash11(floor(an * 11.0) + f)) * exp(-el * 5.0);
        }
        float wob = 0.030 * sin(u.time * 5.0 + f) * (0.4 + 1.6 * u.kick);
        float r2 = rad * rad * (1.0 + wob * (3.0 * uv.y * uv.y - 1.0));
        if (pd2 > r2) continue;
        float th = sqrt(r2 - pd2);
        float aa = smoothstep(0.0, 6.0 * rad / u.res.y * 5.0, r2 - pd2);
        for (int k = 0; k < 2; k++) {                                        // back wall, then front wall
            float3 n = (w + rd * (-b + (k == 0 ? th : -th))) / rad;
            float3 m = k == 0 ? -n : n;
            float ci = clamp(-dot(m, rd), 0.0, 1.0), ct = sqrt(1.0 - (1.0 - ci * ci) / (1.33 * 1.33));
            // Film thickness: drained by gravity, stirred by the live fluid simulation of scene 9,
            // which runs for this scene too. Mirrored in longitude, so the map has no seam.
            float lon = abs(fract(atan2(n.z, n.x) / TAU + f * 0.37 + u.time * 0.012) * 2.0 - 1.0);
            float2 fuv = float2(mix(0.12, 0.88, lon), 0.5 - 0.42 * n.y);
            float mass = 1.0 - exp(-1.1 * dot(inkTap(flow, fuv).xyz, float3(0.5)));
            float nm = mix(620.0, 250.0, age) * (0.66 - 0.40 * n.y) + 480.0 * (mass - 0.30) + 60.0 * u.bass;
            nm += 90.0 * (vnoise(n * 5.0 + f + u.time * 0.2) - 0.5);
            nm *= smoothstep(-0.05, 0.25, 1.02 - n.y - 0.35 * age);          // black film gathers at the crown
            float3 fc = filmColour(max(nm, 0.0), ct);
            float fr = 0.07 + 0.93 * pow(1.0 - ci, 4.0);
            float3 env = soapRoom(reflect(rd, m), u);
            float beat = ago(hist, (n.y * 0.5 + 0.5) * 0.5).x;
            col *= mix(1.0, 1.0 - 0.45 * fr, aa);
            col += aa * fc * (env * (0.22 + fr) * 1.25 + fr * 0.30 + 0.055 + 0.16 * beat) * (k == 0 ? 0.55 : 1.0);
        }
    }
    return float4(col, 1.0);
}
