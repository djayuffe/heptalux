// Shared solver pieces: functions living on a sphere, stored in an octahedral map. Edge texels sit
// exactly on the fold, so a bilinear tap never reads across it.
static float2 octaUV(float3 n, float sz) {
    n /= abs(n.x) + abs(n.y) + abs(n.z);
    float2 p = n.xy;
    if (n.z < 0.0) p = (1.0 - float2(abs(n.y), abs(n.x))) * float2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
    return ((p * 0.5 + 0.5) * (sz - 1.0) + 0.5) / sz;
}
static float3 octaDir(uint2 g, float sz) {
    float2 p = float2(g) / (sz - 1.0) * 2.0 - 1.0;
    float3 n = float3(p.x, p.y, 1.0 - abs(p.x) - abs(p.y));
    float t = max(-n.z, 0.0);
    n.x += n.x >= 0.0 ? -t : t; n.y += n.y >= 0.0 ? -t : t;
    return normalize(n);
}
static float4 orbTap(texture2d<float> t, float3 n) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    return t.sample(smp, octaUV(n, float(t.get_width())));
}
static void orbFrame(float3 n, thread float3& a, thread float3& b) {
    a = normalize(abs(n.y) < 0.9 ? cross(n, float3(0.0, 1.0, 0.0)) : cross(n, float3(1.0, 0.0, 0.0)));
    b = cross(n, a);
}
// Six taps on a geodesic circle of radius e around n: the mean gives the Laplace-Beltrami operator
// (4 / e^2) (mean - centre), the first moment gives the tangent gradient.
static float orbLaplace(texture2d<float> t, float3 n, float e, int ch, thread float3& grad) {
    float3 a, b;
    orbFrame(n, a, b);
    float s = 0.0, ce = cos(e), se = sin(e);
    grad = float3(0.0);
    for (int i = 0; i < 6; i++) {
        float f = float(i) * PI / 3.0;
        float3 d = a * cos(f) + b * sin(f);
        float4 v = orbTap(t, n * ce + d * se);
        float x = ch == 0 ? v.x : v.y;
        s += x; grad += d * x;
    }
    grad /= 3.0 * e;
    float4 c = orbTap(t, n);
    return 4.0 / (e * e) * (s / 6.0 - (ch == 0 ? c.x : c.y));
}
// Waves about as long as the circle above alias to "flat" and would grow unseen. This removes a tenth
// of whatever a ring 0.4 e wide does not carry; the pattern itself is ten times longer and barely notices.
static float orbQuiet(texture2d<float> t, float3 n, float e) {
    float3 a, b;
    orbFrame(n, a, b);
    float s = 0.0;
    for (int i = 0; i < 4; i++) s += orbTap(t, normalize(n + (i < 2 ? a : b) * ((i & 1) == 0 ? 0.4 * e : -0.4 * e))).x;
    return 0.10 * (0.25 * s - orbTap(t, n).x);
}
