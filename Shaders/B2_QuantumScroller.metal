// 25. QUANTUM SCROLLER - the text is a potential wall in the time-dependent Schroedinger equation.
// Drums fire electron packets at it; they diffract, interfere and tunnel through the letters.
// Leapfrog on the real and imaginary parts (Visscher), so each half step works in place.
constant int QW = 768;
constant int QH = 432;
constant float QDT = 0.40;

kernel void quantum_wall(constant U& u [[buffer(0)]], device float* V [[buffer(3)]], constant uchar* text [[buffer(4)]], uint2 g [[thread_position_in_grid]]) {
    const float S = 15.0;
    float x = float(g.x) + u.st * 44.0 - 560.0, y = float(g.y) - (float(QH) - 7.0 * S) * 0.5;
    float col = floor(x / S), ch = floor(col / 6.0), on = 0.0;
    if (ch >= 0.0) on = glyphBit(uint(text[uint(gmod(ch, max(u.textLen, 1.0)))]), float2(gmod(col, 6.0) + 0.5, floor(y / S) + 0.5));
    V[g.y * uint(QW) + g.x] = on * 0.30;
}
static float quantumH(const device float* f, const device float* V, int2 g) {
    int i = g.y * QW + g.x;
    float l = f[g.x > 0 ? i - 1 : i] + f[g.x < QW - 1 ? i + 1 : i] + f[g.y > 0 ? i - QW : i] + f[g.y < QH - 1 ? i + QW : i] - 4.0 * f[i];
    return -0.5 * l + V[i] * f[i];
}
// Three electron guns: kick from the left, snare from the right, lead from above. Returns (re, im) per step.
static float2 quantumGuns(float2 p, constant U& u, float shift) {
    const float K = 0.42, W = 0.08691;                                        // lattice dispersion 1 - cos k
    float ph = gmod((u.frame + shift) * QDT * W, TAU), mid = float(QH) * 0.5;
    float2 a = p - float2(66.0, mid), b = p - float2(float(QW) - 66.0, mid), c = p - float2(float(QW) * (0.3 + 0.4 * u.note), 46.0);
    float wa = u.kick * exp(-a.x * a.x / 420.0 - a.y * a.y / 13000.0);
    float wb = u.snare * 0.8 * exp(-b.x * b.x / 420.0 - b.y * b.y / 13000.0);
    float wc = u.lead * 0.6 * exp(-c.y * c.y / 420.0 - c.x * c.x / 1500.0);
    float2 s = float2(0.0);
    if (wa > 1e-3) s += wa * float2(cos(K * p.x - ph), sin(K * p.x - ph));
    if (wb > 1e-3) s += wb * float2(cos(-K * p.x - ph), sin(-K * p.x - ph));
    if (wc > 1e-3) s += wc * float2(cos(K * p.y - ph), sin(K * p.y - ph));
    return s * 0.0085;
}
static float quantumRim(int2 g) {                                            // absorbing border
    float d = float(min(min(g.x, QW - 1 - g.x), min(g.y, QH - 1 - g.y)));
    float e = max(1.0 - d / 44.0, 0.0);
    return 1.0 - 0.055 * e * e;
}
kernel void quantum_re(constant U& u [[buffer(0)]], device float* R [[buffer(1)]], const device float* I [[buffer(2)]], const device float* V [[buffer(3)]],
                       uint2 g [[thread_position_in_grid]]) {
    int2 q = int2(g);
    int i = q.y * QW + q.x;
    if (u.frame < 0.5) { R[i] = 0.0; return; }
    R[i] = (R[i] + QDT * quantumH(I, V, q) + quantumGuns(float2(g), u, 0.0).x) * quantumRim(q);
}
kernel void quantum_im(constant U& u [[buffer(0)]], const device float* R [[buffer(1)]], device float* I [[buffer(2)]], const device float* V [[buffer(3)]],
                       uint2 g [[thread_position_in_grid]]) {
    int2 q = int2(g);
    int i = q.y * QW + q.x;
    if (u.frame < 0.5) { I[i] = 0.0; return; }
    I[i] = (I[i] - QDT * quantumH(R, V, q) + quantumGuns(float2(g), u, 0.5).y) * quantumRim(q);
}
kernel void quantum_show(const device float* R [[buffer(1)]], const device float* I [[buffer(2)]], const device float* V [[buffer(3)]],
                         texture2d<float, access::write> dst [[texture(0)]], uint2 g [[thread_position_in_grid]]) {
    uint i = g.y * uint(QW) + g.x;
    dst.write(float4(R[i], I[i], V[i], R[i] * R[i] + I[i] * I[i]), g);
}
fragment float4 fs_quantum(VOut in [[stage_in]], constant U& u [[buffer(0)]], texture2d<float> psi [[texture(0)]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 uv = centred(in.uv, u.res);
    // a tilted sheet
    float a = 0.22 * sin(u.time * 0.19) + u.mouse.x * 0.6, e = 0.42 + 0.14 * sin(u.time * 0.14) + u.mouse.y * 0.4;
    float3 ro = 2.05 * float3(sin(a) * cos(e), -sin(e), -cos(a) * cos(e));
    float3 rd = camRay(uv, ro, float3(0.0, -0.04, 0.0), 0.04 * sin(u.time * 0.3), 2.1);
    float t = -ro.z / rd.z;
    float3 bg = float3(0.004, 0.005, 0.014);
    if (t < 0.0) return float4(bg, 1.0);
    float3 p = ro + rd * t;
    float2 q = float2(p.x / 1.7778, -p.y) * 0.5 + 0.5, px = float2(1.0 / float(QW), 1.0 / float(QH));
    float fade = smoothstep(0.0, 0.05, q.x) * smoothstep(1.0, 0.95, q.x) * smoothstep(0.0, 0.08, q.y) * smoothstep(1.0, 0.92, q.y);
    if (fade <= 0.0) return float4(bg, 1.0);
    float4 s = psi.sample(smp, q);
    float hx = psi.sample(smp, q + float2(px.x, 0.0)).w - psi.sample(smp, q - float2(px.x, 0.0)).w;
    float hy = psi.sample(smp, q + float2(0.0, px.y)).w - psi.sample(smp, q - float2(0.0, px.y)).w;
    float amp = sqrt(max(s.w, 0.0));
    float3 n = normalize(float3(-hx * 5.0, hy * 5.0, -0.5)), l = normalize(float3(0.4, 0.8, -0.6));
    float3 h = neon(atan2(s.y, s.x) / TAU + 0.05 * u.chord);                 // hue is quantum phase
    float3 c = h * h * amp * (0.55 + 0.75 * max(dot(n, l), 0.0)) * 1.1;
    c += pow(max(dot(reflect(rd, n), l), 0.0), 40.0) * min(amp * 2.0, 1.0) * 0.8;
    c += pow(min(amp, 1.6), 3.0) * float3(0.55, 0.65, 0.9) * 0.25;
    // the letters: glass blocks, lit by whatever probability touches them
    float v = s.z / 0.30;
    float vx = psi.sample(smp, q + float2(px.x * 1.5, 0.0)).z - psi.sample(smp, q - float2(px.x * 1.5, 0.0)).z;
    float vy = psi.sample(smp, q + float2(0.0, px.y * 1.5)).z - psi.sample(smp, q - float2(0.0, px.y * 1.5)).z;
    float edge = min(length(float2(vx, vy)) / 0.30, 1.0);
    const int ramp[8] = {6, 14, 3, 1, 1, 3, 14, 6};
    float3 body = C64[ramp[int(gmod(floor(q.y * 432.0 / 7.5 + u.time * 7.0), 8.0))]];
    c = mix(c, c * 0.55 + body * (0.10 + 0.22 * u.kick), clamp(v, 0.0, 1.0));
    c += edge * (body * 0.30 + h * amp * 1.3 + 0.05);
    return float4(mix(bg, c + bg, fade), 1.0);
}
