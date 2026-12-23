// 34. SOLAR STORM - a Sun that runs on physics: resistive magnetohydrodynamics on a 96^3 cube, twisted flux
// tubes pushed up through the surface, plasma that streams along the field, condenses and rains back.
// Nothing here starts an eruption; the tubes are timed so that the solver tends to answer on the bar.
// Taken over from the SOLARSTORM simulator. Units: solar radii, 1000 km/s, 695.7 s, 10^6 K.
constant float SUNG = 0.19078;                                              // gravity
constant float SUNGAS = 0.01643;                                            // p = SUNGAS * rho * T
constant int SUNN = 96;                                                     // matches kSun in main.m
struct SunP {
    int n, regions; uint frame, seed;
    float dt, time, L, h;
    float eta, etaA, visc, vA;                                             // background and anomalous resistivity, viscosity, Alfven speed cap
    float dipole, activity, rot, heat;
};
struct SunTube { float4 pos, axis, shape, ext; };                            // unit vector + field, tube axis + twist, (R, a, depth, rise speed), (age, spin, 1, 0)
struct SunView { float4 ro, f, r, up; float2 res; float time, expo; int mode, shot; float zoom, gain; };
static void frameOf(float3 n, thread float3& a, thread float3& b) {
    a = normalize(abs(n.y) < 0.9 ? cross(n, float3(0.0, 1.0, 0.0)) : cross(n, float3(1.0, 0.0, 0.0)));
    b = cross(n, a);
}
static float3 cellPos(uint3 g, constant SunP& u) { return (float3(g) + 0.5) * u.h - u.L; }
constant float SUNLIGHT = 1.35;                                            // 384k tracers carry the light of a million
// Resistive MHD on a cube around the Sun. State: V = (velocity, ln density), A = (vector potential, T).
// B = curl A with the same central differences everywhere, so div B = 0 holds to rounding.
#define SUNAT(x, y, z) (((z) * u.n + (y)) * u.n + (x))
struct SunNb { int c, x0, x1, y0, y1, z0, z1; };
static SunNb around(uint3 g, constant SunP& u) {
    int x = int(g.x), y = int(g.y), z = int(g.z), m = u.n - 1;
    SunNb o;
    o.c = SUNAT(x, y, z);
    o.x0 = SUNAT(x > 0 ? x - 1 : 0, y, z); o.x1 = SUNAT(x < m ? x + 1 : m, y, z);
    o.y0 = SUNAT(x, y > 0 ? y - 1 : 0, z); o.y1 = SUNAT(x, y < m ? y + 1 : m, z);
    o.z0 = SUNAT(x, y, z > 0 ? z - 1 : 0); o.z1 = SUNAT(x, y, z < m ? z + 1 : m);
    return o;
}
static float3 curlOf(device const float4* f, SunNb k, float h) {
    float3 dx = f[k.x1].xyz - f[k.x0].xyz, dy = f[k.y1].xyz - f[k.y0].xyz, dz = f[k.z1].xyz - f[k.z0].xyz;
    return float3(dy.z - dz.y, dz.x - dx.z, dx.y - dy.x) * (0.5 / h);
}
// Twisted flux tube, a torus standing upright under the surface (after Fan & Gibson 2004).
static float3 tubeField(float3 x, SunTube r) {
    float3 e = cross(r.pos.xyz, r.axis.xyz), y = x - r.pos.xyz * r.shape.z;
    float ze = dot(y, e);
    float3 sv = y - e * ze;
    float s = max(length(sv), 0.05), a = r.shape.y, d = s - r.shape.x, w = (d * d + ze * ze) / (a * a);
    if (w > 9.0) return float3(0.0);
    sv /= s;
    float k = r.pos.w * exp(-w) / s;
    return k * a * cross(e, sv) - k * r.axis.w * (d * e - ze * sv);
}
// Horizontal flows of the photosphere: differential rotation (relative to 14.713 deg/day at the equator),
// spots turning about themselves, supergranulation.
static float3 surfaceFlow(float3 x, constant SunP& u, constant SunTube* reg) {
    float3 n = normalize(x);
    float s2 = n.y * n.y, w = -(2.396 * s2 + 1.787 * s2 * s2) * u.rot;
    float3 v = w * cross(float3(0.0, 1.0, 0.0), x);
    for (int i = 0; i < u.regions; i++) {
        float3 t = reg[i].axis.xyz * reg[i].shape.x;
        for (int k = 0; k < 2; k++) {
            float3 c = normalize(reg[i].pos.xyz + (k == 0 ? t : -t)), d = n - c;
            v += reg[i].ext.y * exp(-dot(d, d) / (reg[i].shape.y * reg[i].shape.y * 2.0)) * cross(c, n);
        }
    }
    float3 q = n * 9.0 + float3(0.0, u.time * 0.05, 0.0), g;
    float f0 = vnoise(q);
    g = float3(vnoise(q + float3(0.1, 0, 0)), vnoise(q + float3(0, 0.1, 0)), vnoise(q + float3(0, 0, 0.1))) - f0;
    g -= n * dot(g, n);
    return v + g * 0.05;
}
static float3 dipoleField(float3 x, float m) {
    float r2 = dot(x, x), r = sqrt(r2);
    return m * (3.0 * x.y * x / r2 - float3(0.0, 1.0, 0.0)) / (r2 * r);
}
kernel void storm_init(constant SunP& u [[buffer(0)]], device float4* V [[buffer(1)]], device float4* A [[buffer(2)]], uint3 g [[thread_position_in_grid]]) {
    float3 x = cellPos(g, u);
    float r = max(length(x), 0.25);
    int c = SUNAT(int(g.x), int(g.y), int(g.z));
    float s = r < 1.0 ? 0.0 : SUNG / (SUNGAS * 1.5) * (1.0 / r - 1.0);
    V[c] = float4(0.0, 0.0, 0.0, s);
    A[c] = float4(u.dipole * cross(float3(0.0, 1.0, 0.0), x) / (r * r * r), 1.5);
}
kernel void storm_field(constant SunP& u [[buffer(0)]], device const float4* A [[buffer(2)]], device float4* B [[buffer(3)]], uint3 g [[thread_position_in_grid]]) {
    SunNb k = around(g, u);
    B[k.c] = float4(curlOf(A, k, u.h), 0.0);
}
kernel void storm_momentum(constant SunP& u [[buffer(0)]], device const float4* V [[buffer(1)]], device const float4* A [[buffer(2)]], device const float4* B [[buffer(3)]],
                         device float4* W [[buffer(4)]], constant SunTube* reg [[buffer(6)]], uint3 g [[thread_position_in_grid]]) {
    float3 x = cellPos(g, u);
    float r = length(x);
    SunNb k = around(g, u);
    float4 c = V[k.c];
    if (r < 1.0) {                                                         // the photosphere drives, it is not driven
        float3 v = r > 0.8 ? surfaceFlow(x, u, reg) : float3(0.0);
        W[k.c] = float4(v, c.w);
        return;
    }
    float4 x0 = V[k.x0], x1 = V[k.x1], y0 = V[k.y0], y1 = V[k.y1], z0 = V[k.z0], z1 = V[k.z1];
    float i2 = 0.5 / u.h;
    float3 b = B[k.c].xyz, J = curlOf(B, k, u.h), v = c.xyz;
    float rho = exp(c.w), T = A[k.c].w;
    float3 gs = float3(x1.w - x0.w, y1.w - y0.w, z1.w - z0.w) * i2;
    float3 gT = float3(A[k.x1].w - A[k.x0].w, A[k.y1].w - A[k.y0].w, A[k.z1].w - A[k.z0].w) * i2;
    float3 f = cross(J, b) / (rho + dot(b, b) / (u.vA * u.vA));             // Boris-type limit: Alfven waves run at vA at most
    f -= SUNGAS * (gT + T * gs);
    f -= SUNG * x / (r * r * r);
    float3 adv = (v.x * (x1 - x0) + v.y * (y1 - y0) + v.z * (z1 - z0)).xyz * i2;
    float3 lap = (x0 + x1 + y0 + y1 + z0 + z1 - 6.0 * c).xyz;
    float speed = length(v);
    v += u.dt * (f - adv) + lap * min(u.visc + 0.5 * speed * u.dt / u.h, 0.15);
    v *= 1.0 / (1.0 + u.dt * 1.5 * smoothstep(1.10, 1.0, r));               // friction in the dense low atmosphere
    float q = length(v);
    if (q > 3.0) v *= 3.0 / q;
    W[k.c] = float4(v, c.w);
}
kernel void storm_induction(constant SunP& u [[buffer(0)]], device const float4* W [[buffer(4)]], device const float4* A [[buffer(2)]], device const float4* B [[buffer(3)]],
                          device float4* V [[buffer(1)]], device float4* A2 [[buffer(5)]], constant SunTube* reg [[buffer(6)]], uint3 g [[thread_position_in_grid]]) {
    float3 x = cellPos(g, u);
    float r = length(x);
    SunNb k = around(g, u);
    float4 a = A[k.c], c = W[k.c];
    float3 b = B[k.c].xyz, v = c.xyz;
    float4 lap = A[k.x0] + A[k.x1] + A[k.y0] + A[k.y1] + A[k.z0] + A[k.z1] - 6.0 * a;
    if (r < 1.0) {
        if (r > 0.8) {                                                     // rising tubes push their field through the surface: dA/dt = u x B_tube
            float3 e = cross(v, b);
            for (int i = 0; i < u.regions; i++) e += cross(reg[i].pos.xyz * reg[i].shape.w, tubeField(x, reg[i]));
            a.xyz += u.dt * e + lap.xyz * u.dt * 2.5e-4 / (u.h * u.h);        // turbulent diffusion lets old flux decay
        }
        V[k.c] = float4(v, 0.0);
        A2[k.c] = float4(a.xyz, 1.5);
        return;
    }
    float i2 = 0.5 / u.h;
    float4 x0 = W[k.x0], x1 = W[k.x1], y0 = W[k.y0], y1 = W[k.y1], z0 = W[k.z0], z1 = W[k.z1];
    float div = (x1.x - x0.x + y1.y - y0.y + z1.z - z0.z) * i2;
    float3 gs = float3(x1.w - x0.w, y1.w - y0.w, z1.w - z0.w) * i2;
    float3 gT = float3(A[k.x1].w - A[k.x0].w, A[k.y1].w - A[k.y0].w, A[k.z1].w - A[k.z0].w) * i2;
    float3 J = curlOf(B, k, u.h);
    float bb = length(b), j = length(J), sheet = smoothstep(0.35, 1.0, j * u.h / (bb + 0.03));      // current sheets reconnect
    float upw = min(0.5 * length(v) * u.dt / u.h, 0.12);
    float res = u.etaA * sheet;
    float ls = x0.w + x1.w + y0.w + y1.w + z0.w + z1.w - 6.0 * c.w;
    float s = c.w - u.dt * (dot(v, gs) + div) + ls * (0.004 + upw);
    float T = a.w, rho = exp(c.w);
    // conduction along the field only: compare with the plasma one and a half cells up and down the line
    float3 bn = b / max(bb, 1e-4) * 1.0;
    float3 w = abs(bn);
    float tot = w.x + w.y + w.z + 1e-4;
    float along = (w.x * (A[k.x0].w + A[k.x1].w) + w.y * (A[k.y0].w + A[k.y1].w) + w.z * (A[k.z0].w + A[k.z1].w)) / tot - 2.0 * T;
    float cond = 0.10 * min(T * T / 30.0, 1.0) + 0.01;
    float heat = 0.45 * (res * j * j) / (SUNGAS * (rho + 0.02)) + u.heat * bb * bb * exp(-(r - 1.0) * 6.0) / (rho + 0.05);
    T += u.dt * (-dot(v, gT) - 0.10 * T * div + heat - (T - 1.4) * 0.10 - 0.25 * rho * T) + along * cond + (lap.w) * (0.004 + upw);
    a.xyz += u.dt * (cross(v, b) - res * J) + lap.xyz * (u.eta * u.dt / (u.h * u.h));
    // the last cells copy their inner neighbours: plasma and waves leave the cube instead of piling up
    float far1 = max(abs(x.x), max(abs(x.y), abs(x.z)));
    if (far1 > u.L - 2.0 * u.h) {
        int m = u.n - 3;
        int q = SUNAT(clamp(int(g.x), 2, m), clamp(int(g.y), 2, m), clamp(int(g.z), 2, m));
        v = W[q].xyz;
        float out1 = dot(v, x);
        if (out1 < 0.0) v -= x * out1 / dot(x, x);
        s = W[q].w - 0.02; T = A[q].w;
        a.xyz = A[q].xyz + (a.xyz - A[q].xyz) * 0.98;
    }
    V[k.c] = float4(v, clamp(s, -9.0, 2.0));
    A2[k.c] = float4(a.xyz, clamp(T, 0.02, 40.0));
}
// Publishing the solver state for sampling, plasma tracers, field lines and the measured budgets.
constexpr sampler vsmp(filter::linear, address::clamp_to_edge);
static float3 boxUV(float3 x, constant SunP& u) { return (x + u.L) / (2.0 * u.L); }
kernel void storm_publish(constant SunP& u [[buffer(0)]], device const float4* V [[buffer(1)]], device const float4* A [[buffer(2)]], device const float4* B [[buffer(3)]],
                        texture3d<float, access::write> flow [[texture(0)]], texture3d<float, access::write> mag [[texture(1)]], uint3 g [[thread_position_in_grid]]) {
    int c = SUNAT(int(g.x), int(g.y), int(g.z));
    flow.write(V[c], g);
    mag.write(float4(B[c].xyz, A[c].w), g);
}
// Temperature response of each channel; T in MK. Shapes are simplified from the published AIA curves.
static float peakAt(float T, float t0, float w) { float q = log(max(T, 1e-3) / t0) / w; return exp(-q * q); }
static float response(int mode, float T) {
    if (mode == 1) return peakAt(T, 0.010, 0.75);                            // H-alpha
    if (mode == 2) return peakAt(T, 0.080, 1.05);                            // 304
    if (mode == 3) return peakAt(T, 0.85, 0.42);                             // 171
    if (mode == 4) return peakAt(T, 1.55, 0.40) + 0.25 * peakAt(T, 19.0, 0.35);   // 193
    if (mode == 5) return peakAt(T, 11.0, 0.45) + 0.30 * peakAt(T, 0.45, 0.45);   // 131
    if (mode == 6) return 1.7 * sqrt(T) * exp(-17.0 / max(T, 0.05));          // soft X-rays: next to nothing below 3 MK, 1 near 10 MK
    return 0.0;
}
// x = position + temperature, s = speed along the field, density, strand, age (< 0: waiting)
struct Tracer { float4 x, s; };
kernel void storm_plasma(constant SunP& u [[buffer(0)]], device Tracer* tr [[buffer(1)]],
                        texture3d<float> flow [[texture(0)]], texture3d<float> mag [[texture(1)]], uint id [[thread_position_in_grid]]) {
    Tracer p = tr[id];
    float fid = float(id & 1023u), fig = float(id >> 10u);
    if (u.frame == 0u) {
        p.x = float4(0.0);
        p.s = float4(0.0, 0.0, 0.0, -10.0 * hash31(float3(fid, fig, 1.5)));
    }
    float dt = u.dt;
    if (p.s.w < 0.0) {
        p.s.w += dt;
        if (p.s.w >= 0.0) {                                                // enter at a footpoint; thousands share each strand
            float strand = floor(hash31(float3(fid, fig, 3.5)) * 2600.0), epoch = floor(u.time / 14.0 + hash11(strand));
            float3 n = float3(0.0, 1.0, 0.0);
            float4 m = float4(0.0);
            bool ok = false;
            for (int i = 0; i < 6 && !ok; i++) {
                float z = 2.0 * hash31(float3(strand, epoch, float(i))) - 1.0, a = TAU * hash31(float3(epoch, strand, float(i) + 9.0)), q = sqrt(1.0 - z * z);
                n = float3(q * cos(a), z, q * sin(a));
                m = mag.sample(vsmp, boxUV(n * 1.05, u));
                ok = length(m.xyz) > 0.12 + 1.1 * hash31(float3(strand + 5.0, epoch, float(i)));
            }
            if (!ok) { p.s.w = -3.0; tr[id] = p; return; }
            float3 e1, e2;
            frameOf(n, e1, e2);
            float a = TAU * hash31(float3(fid, fig, 8.5)), w = 0.0032 * sqrt(hash31(float3(fig, fid, 2.5)));
            float b = length(m.xyz), up = dot(m.xyz, n) > 0.0 ? 1.0 : -1.0, h = hash31(float3(fid, fig, u.time));
            p.x = float4((n + (e1 * cos(a) + e2 * sin(a)) * w) * 1.012, clamp(m.w, 0.6, 20.0));
            p.s = float4(up * (0.16 + 0.22 * h + 0.10 * min(b, 2.0)), 0.35 + 0.55 * min(b, 3.0) * h, strand, 0.0);
        }
        tr[id] = p;
        return;
    }
    float3 x = p.x.xyz;
    for (int k = 0; k < 2; k++) {
        float hd = 0.5 * dt;
        float4 m = mag.sample(vsmp, boxUV(x, u)), f = flow.sample(vsmp, boxUV(x, u));
        float3 b = m.xyz / max(length(m.xyz), 1e-4);
        float r = length(x), T = p.x.w, n = p.s.y;
        float3 mid = x + 0.5 * hd * (b * p.s.x + f.xyz - b * dot(f.xyz, b));
        m = mag.sample(vsmp, boxUV(mid, u));
        b = m.xyz / max(length(m.xyz), 1e-4);
        // forces along the field: gravity, held up by the pressure of plasma that is still hot; drag by the surrounding corona
        float hold = clamp(T / 0.7, 0.0, 1.0), gp = -SUNG * dot(mid, b) / (r * r * r);
        p.s.x += hd * (gp * (1.0 - 0.94 * hold) + (dot(f.xyz, b) - p.s.x) * 0.35 * hold / (0.3 + n));
        x += hd * (b * p.s.x + f.xyz - b * dot(f.xyz, b));
        // radiation cools dense plasma faster, the cooler it is: a runaway that ends in condensation
        float loss = n * n * 1.9 / pow(max(T, 0.05), 0.6), gain = 0.30 / (0.6 + n) * (m.w - T) * smoothstep(0.15, 0.6, T);
        T += hd * (gain - loss);
        p.x.w = clamp(T, 0.012, 40.0);
        p.s.y = clamp(n * (1.0 + hd * 0.9 * smoothstep(0.6, 0.1, T)), 0.05, 6.0);  // condensing
    }
    p.x.xyz = x;
    p.s.w += dt;
    float r = length(x);
    if (r < 1.004 && p.s.w > 0.4) p.s.w = -6.0 * hash31(float3(fid, fig, u.time));
    else if (max(abs(x.x), max(abs(x.y), abs(x.z))) > u.L * 0.97) p.s.w = -6.0 * hash31(float3(fig, fid, u.time));
    else if (p.s.w > 60.0) p.s.w = -1.0;
    tr[id] = p;
}
// Field lines for the topology view: 192 lines, both ways from the surface, second-order steps.
kernel void storm_lines(constant SunP& u [[buffer(0)]], device float4* pts [[buffer(1)]], constant SunTube* reg [[buffer(6)]], texture3d<float> mag [[texture(1)]], uint id [[thread_position_in_grid]]) {
    float f = float(id), z = 1.0 - (2.0 * f + 1.0) / 192.0, a = f * 2.39996, q = sqrt(1.0 - z * z);
    float3 x = float3(q * cos(a), z, q * sin(a)) * 1.03;
    if (u.regions > 0 && id % 2u == 0u) {                                     // half of them start in active regions
        int k = int(id / 2u) % u.regions;
        x = normalize(reg[k].pos.xyz + 0.42 * float3(hash11(f) - 0.5, hash11(f + 31.0) - 0.5, hash11(f + 67.0) - 0.5) + reg[k].axis.xyz * 0.6 * (hash11(f + 5.0) - 0.5)) * 1.03;
    }
    float3 b = mag.sample(vsmp, boxUV(x, u)).xyz;
    float sg = dot(b, x) > 0.0 ? 1.0 : -1.0;
    bool live = true;
    for (uint i = 0u; i < 1024u; i++) {
        pts[id * 1024u + i] = float4(x, live ? sg * length(b) : 0.0);
        if (!live) continue;
        float3 m = x + sg * 0.003 * b / max(length(b), 1e-4);
        float3 bm = mag.sample(vsmp, boxUV(m, u)).xyz;
        x += sg * 0.006 * bm / max(length(bm), 1e-4);
        b = mag.sample(vsmp, boxUV(x, u)).xyz;
        live = dot(x, x) > 1.0 && max(abs(x.x), max(abs(x.y), abs(x.z))) < u.L * 0.97;
    }
}
// Granulation: the Kuramoto-Sivashinsky equation on the sphere (octahedral map). Cells swell, split and
// die at narrow dark lanes; where the solver's magnetic field is strong the instability is switched off,
// the surface cools and a spot appears.
constant float CELLK = 150.0;
constant float CELLE = 0.0101;
kernel void storm_cells_a(constant SunP& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], texture3d<float> mag [[texture(2)]],
                    uint2 g [[thread_position_in_grid]]) {
    float3 n = octaDir(g, float(dst.get_width())), gr;
    if (u.frame == 0u) { dst.write(float4(2.0 * (vnoise(n * 43.0) - 0.5), 0.0, 0.0, 0.0), g); return; }
    float b = abs(dot(mag.sample(vsmp, boxUV(n * 1.035, u)).xyz, n));
    float l = orbLaplace(src, n, CELLE, 0, gr) / (CELLK * CELLK);
    dst.write(float4(src.read(g).x, l, 0.5 * dot(gr, gr) / (CELLK * CELLK), b), g);
}
kernel void storm_cells_b(constant SunP& u [[buffer(0)]], texture2d<float> src [[texture(0)]], texture2d<float, access::write> dst [[texture(1)]], uint2 g [[thread_position_in_grid]]) {
    float3 n = octaDir(g, float(dst.get_width())), gr, a, b;
    float4 c = src.read(g);
    float ll = u.frame == 0u ? 0.0 : orbLaplace(src, n, CELLE, 1, gr) / (CELLK * CELLK), spot = smoothstep(1.1, 2.4, c.w);
    float v = c.x + 0.10 * (-(1.0 - 1.9 * spot) * c.y - ll + c.z - 0.06 * c.x - 0.88 - 0.5 * spot);
    frameOf(n, a, b);
    float s = 0.0;
    for (int i = 0; i < 4; i++) s += orbTap(src, n + (i < 2 ? a : b) * ((i & 1) == 0 ? 0.4 * CELLE : -0.4 * CELLE)).x;
    v += 0.10 * (0.25 * s - orbTap(src, n).x);
    dst.write(float4(clamp(v, -14.0, 14.0), 0.0, 0.0, c.w), g);
}
// The score: when tubes rise, and which instrument looks where. Written by the GPU before every solver step.
constant int SUNT = 5;
constant float SUN_TUBES[30] = {   // birth, longitude, latitude, flux, twist, rise speed
    0.0,  1.45,  0.30, 0.90,  2.0, 0.040,    0.0, -0.37,  0.29, 0.55, 0.7, 0.040,
    0.5,  0.27, -0.31, 0.35,  1.2, 0.040,    9.5, -0.15, -0.24, 1.00, 0.5, 0.050,
   18.5, -1.35,  0.26, 0.95,  2.1, 0.040 };
constant int SUN_SHOTS[10] = { 7, 5, 8, 3, 0, 2, 1, 4, 6, 3 };                  // two bars each
kernel void storm_setup(constant U& hx [[buffer(0)]], device SunP* o [[buffer(1)]], device SunTube* reg [[buffer(2)]], device SunView* vw [[buffer(3)]], uint id [[thread_position_in_grid]]) {
    SunP p;
    p.n = SUNN; p.regions = 0; p.frame = uint(hx.frame); p.seed = 1u;
    p.L = 2.6; p.h = 2.0 * p.L / float(SUNN); p.vA = 1.2; p.dt = 0.36 * p.h / p.vA; p.time = hx.frame * p.dt;
    p.eta = 2e-4; p.etaA = 0.01; p.visc = 0.02; p.dipole = 0.12; p.activity = 1.0; p.rot = 0.007; p.heat = 0.02 * (1.0 + 1.5 * hx.kick);   // the drum warms the corona
    for (int i = 0; i < SUNT; i++) {
        float age = p.time - SUN_TUBES[i * 6];
        if (age < 0.0) continue;
        float la = SUN_TUBES[i * 6 + 2], flux = SUN_TUBES[i * 6 + 3], twist = SUN_TUBES[i * 6 + 4], rise = SUN_TUBES[i * 6 + 5], s2 = sin(la) * sin(la);
        float lo = SUN_TUBES[i * 6 + 1] - (2.396 * s2 + 1.787 * s2 * s2) * p.rot * age, tilt = -0.5 * la, hale = la < 0.0 ? -1.0 : 1.0;      // Joy's and Hale's laws
        float3 n = float3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo)), ea = float3(cos(lo), 0.0, -sin(lo)), no = cross(n, ea);
        float a = 0.095 + 0.040 * flux, R = 0.15 + 0.13 * flux, d0 = 1.0 - R - 1.5 * a, d1 = 1.0 - 0.1 * a, d = min(d0 + rise * age, d1);
        SunTube t;
        t.pos = float4(n, 6.0 + 9.0 * flux);
        t.axis = float4(hale * (cos(tilt) * ea + sin(tilt) * no), twist);
        t.shape = float4(R, a, d, d < d1 ? rise : 0.0);
        t.ext = float4(age, d < d1 ? 0.0 : 0.10 * twist * exp(-0.05 * age), 1.0, 0.0);
        reg[p.regions] = t;
        p.regions += 1;
    }
    o[0] = p;
    // camera: a cut every two bars, a slow push in between, always on the Sun or on the limb above a tube
    float shot = floor(hx.beat / 8.0), q = hx.beat / 8.0 - shot;
    int k = int(gmod(shot, 10.0));
    SunView v;
    v.mode = SUN_SHOTS[k]; v.shot = k; v.res = hx.res; v.time = hx.time; v.gain = q * 8.0; v.zoom = 3.4;
    float lon = 0.0, lat = 0.12, dist = 6.6;
    float3 ta = float3(0.0);
    float side = 0.0;                                                        // > 0: look along the limb at the tube
    int at = 0;
    if (k == 0) { lon = 0.45 - 0.35 * q; dist = 5.8 - 1.2 * q; }
    if (k == 1) { side = 2.3 - 0.4 * q; }
    if (k == 2) { lon = 0.05; dist = 6.6 + 0.6 * q; }
    if (k == 3) { side = 1.7 - 0.3 * q; }
    if (k == 4) { lon = -0.25 + 0.15 * q; lat = -0.32; dist = 2.0 - 0.6 * q; ta = 0.96 * float3(sin(-0.15) * cos(-0.24), sin(-0.24), cos(-0.15) * cos(-0.24)); }
    if (k == 5) { lon = 0.35 - 0.2 * q; lat = -0.05; dist = 4.7 - 0.7 * q; }
    if (k == 6) { lon = -0.25; dist = 4.9 - 0.3 * q; }
    if (k == 7) { side = 2.5 - 0.4 * q; at = 4; }
    if (k == 8) { lon = -0.10 + 0.15 * q; dist = 5.6 - 0.5 * q; }
    if (k == 9) { lon = -0.9 + 0.5 * q; dist = 4.0 + 1.8 * q * q; lat = 0.18; }
    lon += hx.mouse.x * 0.8; lat = clamp(lat + hx.mouse.y * 0.8, -1.4, 1.4);
    float3 ro;
    if (side > 0.0) {
        float lo = SUN_TUBES[at * 6 + 1], la = SUN_TUBES[at * 6 + 2], away = lo > 0.0 ? -1.0 : 1.0;
        float3 n = float3(cos(la) * sin(lo), sin(la), cos(la) * cos(lo)), ea = float3(cos(lo), 0.0, -sin(lo));
        ta = n * 1.10;
        ro = ta + normalize(ea * away + n * 0.10 + float3(hx.mouse.x * 0.3, 0.10 + 0.05 * q + hx.mouse.y * 0.3, 0.0)) * side;
    } else ro = ta + dist * float3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon));
    float3 f = normalize(ta - ro), r = normalize(cross(f, float3(0.0, 1.0, 0.0)));
    v.ro = float4(ro, 0.0); v.f = float4(f, 0.0); v.r = float4(r, 0.0); v.up = float4(cross(r, f), 0.0);
    v.expo = 1.25 * (1.0 + 0.16 * hx.kick);
    vw[0] = v;
}
// The corona is smooth, so its line-of-sight integral is taken once per 3 x 3 block of 1080p pixels: optically thin
// emission n^2 G(T), or electrons scattering sunlight for the coronagraph.
kernel void storm_haze(constant SunP& u [[buffer(0)]], constant SunView& v [[buffer(1)]], texture3d<float> flow [[texture(0)]], texture3d<float> mag [[texture(1)]],
                       texture2d<float, access::write> dst [[texture(2)]], uint2 g [[thread_position_in_grid]]) {
    int mode = v.mode;
    if (mode == 0 || mode == 7) { dst.write(float4(0.0), g); return; }
    float2 uv = (float2(g) + 0.5) / float2(float(dst.get_width()), float(dst.get_height()));
    float2 q = float2((uv.x * 2.0 - 1.0) * v.res.x / v.res.y, 1.0 - uv.y * 2.0);
    float3 ro = v.ro.xyz, rd = normalize(q.x * v.r.xyz + q.y * v.up.xyz + v.zoom * v.f.xyz);
    float3 inv = 1.0 / (rd + float3(rd.x < 0.0 ? -1e-6 : 1e-6, rd.y < 0.0 ? -1e-6 : 1e-6, rd.z < 0.0 ? -1e-6 : 1e-6));
    float3 a = (-u.L - ro) * inv, e = (u.L - ro) * inv, lo = min(a, e), hi = max(a, e);
    float t0 = max(max(lo.x, max(lo.y, lo.z)), 0.0), t1 = min(hi.x, min(hi.y, hi.z));
    float4 sum = float4(0.0);
    if (t1 > t0) {
        const int N = 96;
        float jit = hash31(float3(float2(g), fract(v.time) * 61.0)), bq = dot(ro, rd), mid = clamp(-bq, t0, t1);
        float dip = sqrt(max(bq * bq - dot(ro, ro) + 1.0, 0.0)), in1 = clamp(mid - dip, t0, mid), out1 = clamp(mid + dip, mid, t1);      // where the ray meets the surface
        for (int i = 0; i < N; i++) {
            float w = (float(i) + 0.3 + 0.4 * jit) / float(N) * 2.0 - 1.0, span = w < 0.0 ? in1 - t0 : t1 - out1;
            float t = (w < 0.0 ? in1 : out1) + span * w * abs(w), ds = 4.0 * abs(w) * span / float(N);      // samples crowd towards the surface
            float3 x = ro + rd * t;
            float r2 = dot(x, x);
            float r = sqrt(r2), cut = smoothstep(u.L * 0.97, u.L * 0.80, r), rho = exp(flow.sample(vsmp, boxUV(x, u)).w), s;
            if (mode == 8) {
                float calm = exp(SUNG / (SUNGAS * 1.5) * (1.0 / r - 1.0)), d = max(rho / calm - 1.35, 0.0) * ds * cut * exp(-(r - 1.0) * 0.35);
                s = rho * ds / r2 * cut;
                if (w < 0.0) sum.z += d; else sum.w += d;
            } else s = rho * rho * response(mode, mag.sample(vsmp, boxUV(x, u)).w) * ds;
            if (w < 0.0) sum.x += s; else sum.y += s;
        }
    }
    dst.write(sum, g);
}
constant uchar SUN_NAMES[144] = {
    'W','H','I','T','E',' ','L','I','G','H','T',' ',' ',' ',' ',' ',
    'H','-','A','L','P','H','A',' ','6','5','6','3',' ','A',' ',' ',
    'E','U','V',' ','3','0','4',' ','A',' ',' ',' ',' ',' ',' ',' ',
    'E','U','V',' ','1','7','1',' ','A',' ',' ',' ',' ',' ',' ',' ',
    'E','U','V',' ','1','9','3',' ','A',' ',' ',' ',' ',' ',' ',' ',
    'E','U','V',' ','1','3','1',' ','A',' ',' ',' ',' ',' ',' ',' ',
    'S','O','F','T',' ','X','-','R','A','Y',' ','1','-','8',' ','A',
    'M','A','G','N','E','T','O','G','R','A','M',' ',' ',' ',' ',' ',
    'C','O','R','O','N','A','G','R','A','P','H',' ',' ',' ',' ',' ' };
// False colours in the style each instrument is usually shown in.
static float3 tintOf(int mode, float x) {
    x = max(x, 0.0);
    if (mode == 1) return float3(1.0, 0.16, 0.05) * x + float3(0.0, 0.45, 0.25) * x * x;
    if (mode == 2) return float3(1.0, 0.30, 0.06) * x + float3(0.0, 0.35, 0.18) * x * x;
    if (mode == 3) return float3(1.0, 0.58, 0.13) * x + float3(0.0, 0.16, 0.22) * x * x;
    if (mode == 4) return float3(0.95, 0.62, 0.32) * x + float3(0.0, 0.18, 0.22) * x * x;
    if (mode == 5) return float3(0.10, 0.72, 0.80) * x + float3(0.45, 0.20, 0.15) * x * x;
    if (mode == 6) return float3(0.45, 0.62, 1.0) * x + float3(0.35, 0.25, 0.0) * x * x;
    return float3(0.55, 0.70, 1.0) * x;
}
// Continuum colour of a black body, normalised at 5772 K.
static float3 blackbody(float T) {
    float3 k = float3(14388.0 / 0.61, 14388.0 / 0.55, 14388.0 / 0.465);
    return (exp(k / 5772.0) - 1.0) / (exp(k / T) - 1.0) * float3(1.0, 0.93, 0.82);
}
// Magnetic fine structure below the solver's grid: penumbral filaments run along the horizontal field.
static float strands(float3 n, float3 bt, float scale) {
    float s = 0.0;
    float3 d = bt / max(length(bt), 1e-3);
    for (int i = -4; i <= 4; i++) s += vnoise((n + d * float(i) * 0.006) * scale);
    return s / 9.0;
}
fragment float4 fs_storm(VOut in [[stage_in]], constant SunP& u [[buffer(5)]], constant SunView& v [[buffer(6)]], texture2d<float> haze [[texture(0)]],
                         texture2d<float> cells [[texture(1)]], texture3d<float> mag [[texture(2)]]) {
    float2 q = float2((in.uv.x * 2.0 - 1.0) * v.res.x / v.res.y, 1.0 - in.uv.y * 2.0);
    float3 ro = v.ro.xyz, rd = normalize(q.x * v.r.xyz + q.y * v.up.xyz + v.zoom * v.f.xyz);
    float b = dot(ro, rd), c2 = dot(ro, ro), disc = b * b - c2 + 1.0;
    float3 col = float3(0.0), near = ro - rd * b;
    float dc = length(near), tS = disc > 0.0 && -b > 0.0 ? -b - sqrt(disc) : 1e9;
    int mode = v.mode;
    if (tS > 1e8) {
        float3 g = rd * 140.0, id = floor(g);
        float hs = hash31(id);
        if (hs > 0.993) { float s = smoothstep(0.5, 0.0, length(fract(g) - 0.5)); col += s * s * 0.35; }
        if (mode != 0 && mode != 8) col *= 0.0;
    } else {
        float3 n = ro + rd * tS;
        float mu = clamp(-dot(n, rd), 0.0, 1.0);
        float4 s = orbTap(cells, n);
        float3 ea, eb;
        frameOf(n, ea, eb);                                                 // cells are judged against their surroundings, not on an absolute scale
        s.x -= 0.25 * (orbTap(cells, n + ea * 0.045).x + orbTap(cells, n - ea * 0.045).x + orbTap(cells, n + eb * 0.045).x + orbTap(cells, n - eb * 0.045).x) - 1.2;
        float3 B = mag.sample(vsmp, boxUV(n * 1.035, u)).xyz;
        float br = dot(B, n), ab = abs(br);
        float3 bt = B - n * br;
        float fil = strands(n, bt, 260.0), edge = 0.35 * (fil - 0.5) + 0.12 * (vnoise(n * 60.0) - 0.5);
        float pen = smoothstep(1.15, 1.40, ab + edge * 2.4), umb = smoothstep(1.95, 2.15, ab + edge * 1.8);
        float gran = clamp(s.x * 0.10, -0.9, 0.9);
        float dots = smoothstep(0.80, 0.90, vnoise(n * 150.0 + 7.0)) * umb;     // umbral dots
        float T = 5772.0 + 640.0 * gran * (1.0 - pen) - pen * (620.0 + 900.0 * (0.62 - fil)) - umb * 1500.0 + dots * 650.0;
        if (mode == 0) {
            float3 limb = 1.0 - float3(0.47, 0.57, 0.72) * (1.0 - mu) - float3(0.20) * (1.0 - mu) * (1.0 - mu) * 0.6;     // limb darkening, stronger in blue
            col = blackbody(max(T, 3200.0)) * limb * 0.42;
            col += smoothstep(0.4, 1.2, ab) * (1.0 - pen) * smoothstep(0.5, 0.1, mu) * 0.10;     // faculae show towards the limb
        } else if (mode == 7) {
            float g = clamp(0.5 + br * 0.45, 0.0, 1.0);
            col = float3(0.008 + 0.80 * g * g * g) + (abs(br) > 1.0 ? (br > 0.0 ? float3(0.25, 0.12, -0.2) : float3(-0.05, 0.08, 0.30)) : float3(0.0));
            col += (fil - 0.5) * 0.16 * smoothstep(0.05, 0.3, ab);
        } else if (mode < 7) {
            // chromosphere and transition region: network from the cell lanes, plage where the field is strong
            float net = smoothstep(0.5, -4.5, s.x), plage = smoothstep(0.35, 1.9, ab) * (1.0 - 0.75 * umb);
            float thin = mode == 1 ? 0.42 : mode == 2 ? 0.30 : mode == 3 ? 0.10 : mode == 4 ? 0.05 : 0.025;
            float lum = thin * (0.30 + 0.35 * net + 1.5 * plage * (0.6 + 0.8 * fil) + 0.06 * gran);
            lum *= mode == 1 ? mu * 0.6 + 0.4 : 1.0 + 1.1 * pow(1.0 - mu, 3.0);
            col = tintOf(mode, lum);
        }
    }
    // the corona was gathered beforehand: the part in front of the closest approach, and the part behind it
    float4 hz = haze.sample(vsmp, in.uv);
    if (mode == 8) {
        float k = (hz.x + hz.y) * pow(max(dc, 1.0), 4.2) * 0.42;             // the usual radial filter
        float occ = smoothstep(1.17, 1.20, dc);
        float ray = 0.75 + 0.5 * strands(near / max(dc, 1.0), near, 26.0);
        col = tintOf(8, (k * ray * 0.55 + (hz.z + hz.w) * 0.30) * occ) + col * occ * 0.5;
        col += float3(0.8) * smoothstep(0.008, 0.0, abs(dc - 1.0)) * 0.6;
    } else if (mode >= 1 && mode != 7) {
        float k = mode == 3 ? 0.95 : mode == 4 ? 0.85 : mode == 5 ? 9.0 : mode == 6 ? 26.0 : 0.6;
        col += tintOf(mode, (hz.x + (tS > 1e8 ? hz.y : 0.0)) * k);
    }
    if (tS > 1e8 && mode < 7 && dc < 1.05 && mode > 0) {                       // spicules: jets a few thousand km tall, one per lane crossing
        float3 n = near / dc, a, b2;
        frameOf(n, a, b2);
        float h = 0.004 + 0.016 * pow(clamp(0.5 - 0.08 * orbTap(cells, n).x + 0.5 * vnoise(n * 420.0 + u.time * 0.4), 0.0, 1.0), 2.0);
        col += tintOf(mode, (mode <= 2 ? 0.45 : 0.05) * exp(-(dc - 1.0) / h));
    }
    // the instrument's name, typed at the cut
    float cell = v.res.y / 360.0;
    float2 lp = float2(in.uv.x * v.res.x - v.res.y * 0.045, (0.075 - in.uv.y) * v.res.y) / cell;
    float ch = floor(lp.x / 6.0);
    if (lp.y >= 0.0 && lp.y < 7.0 && ch >= 0.0 && ch < min(16.0, v.gain * 14.0))
        col += tintOf(mode == 0 || mode == 7 ? 8 : mode, 0.9) * glyphBit(uint(SUN_NAMES[mode * 16 + int(ch)]), floor(float2(lp.x - ch * 6.0, 7.0 - lp.y)));
    return float4(col * v.expo, 1.0);
}
static PV sunPlace(float3 x, float3 col, float size, constant SunView& v, constant U& hx) {
    PV o;
    float3 d = x - v.ro.xyz;
    float z = dot(d, v.f.xyz), len = length(d), b = dot(v.ro.xyz, d) / len, disc = b * b - dot(v.ro.xyz, v.ro.xyz) + 1.0;
    bool hid = z < 0.02 || (disc > 0.0 && -b - sqrt(disc) < len - 0.004);
    o.pos = hid ? float4(0.0, 0.0, -1.0, 1.0) : float4(dot(d, v.r.xyz) * v.zoom / z * v.res.y / v.res.x, dot(d, v.up.xyz) * v.zoom / z, 0.5, 1.0);
    if (!hid) o.pos.xy = shake(o.pos.xy, hx);
    o.size = clamp(size * v.res.y / 1080.0, 1.0, 6.0);
    o.col = hid ? float3(0.0) : col;
    return o;
}
// Every tracer is a short streak along its field line, two vertices.
vertex PV vs_plasma(uint vid [[vertex_id]], constant U& hx [[buffer(0)]], constant SunP& u [[buffer(4)]], constant SunView& v [[buffer(5)]], const device Tracer* tr [[buffer(6)]], texture3d<float> mag [[texture(1)]]) {
    Tracer p = tr[vid >> 1u];
    int mode = v.mode;
    if (p.s.w < 0.0 || mode == 7 || mode == 0) return sunPlace(float3(0.0), float3(0.0), 1.0, v, hx);
    float r = length(p.x.xyz), T = p.x.w, n = p.s.y;
    float e = mode == 8 ? 0.10 * n * smoothstep(1.15, 1.3, r) : n * n * response(mode, T);
    if (mode == 8) {                                                         // nothing shows in front of the occulting disc
        float3 rd = normalize(p.x.xyz - v.ro.xyz);
        e *= smoothstep(1.17, 1.20, length(v.ro.xyz - rd * dot(v.ro.xyz, rd)));
    }
    float gain = mode == 1 ? 0.022 : mode == 2 ? 0.24 : mode == 3 ? 0.75 : mode == 4 ? 0.70 : mode == 5 ? 0.9 : mode == 6 ? 1.0 : 0.25;
    // where rain strikes the chromosphere it flashes
    float hit = T < 0.2 ? smoothstep(1.02, 1.005, r) * smoothstep(0.0, 0.3, abs(p.s.x)) * 2.0 : 0.0;
    float d = length(p.x.xyz - v.ro.xyz), close1 = smoothstep(0.05, 0.6, d);
    float3 m = mag.sample(vsmp, boxUV(p.x.xyz, u)).xyz;
    float len = T < 0.2 ? 0.006 : 0.012;                                     // condensations are short, hot plasma fills the strand
    float3 x = p.x.xyz + m / max(length(m), 1e-4) * len * ((vid & 1u) == 0u ? 1.0 : -1.0);
    float px = v.zoom / d * 2.0 * len * 540.0;                               // length on screen, so a streak keeps its light when it is stretched
    return sunPlace(x, tintOf(mode, 1.0) * (e + hit * response(mode, 0.09)) * gain * SUNLIGHT * v.res.y / 1080.0 / max(px, 1.0) * close1 * smoothstep(0.0, 0.5, p.s.w) * v.expo, 1.0, v, hx);
}
fragment float4 fs_streak(PV in [[stage_in]]) { return float4(in.col, 1.0); }
vertex PV vs_field(uint id [[vertex_id]], constant U& hx [[buffer(0)]], constant SunView& v [[buffer(5)]], const device float4* pts [[buffer(3)]]) {
    if (v.mode != 7) { PV o; o.pos = float4(0.0, 0.0, -1.0, 1.0); o.size = 1.0; o.col = float3(0.0); return o; }
    float4 p = pts[id];
    float a = min(abs(p.w) * 1.5, 1.0);
    return sunPlace(p.xyz, p.w == 0.0 ? float3(0.0) : (p.w > 0.0 ? float3(1.0, 0.45, 0.15) : float3(0.2, 0.5, 1.0)) * (0.10 + 0.35 * a), 1.6, v, hx);
}
