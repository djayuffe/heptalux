// 19. LASER HALL - forty-two beams in drifting fog and a mirror ball. No ray marching: every
// beam is the closest approach of two lines. One compute pass places the beams and ends them where
// they hit the ball or the room, a second (640 x 360) gathers all soft light, and the sharp cores are
// instanced ribbons, so no full-resolution pixel ever loops over the beams; the spots on the walls are true facet reflections.
struct Beam { float4 o; float4 d; float4 c; };                                // d.w = length, c.w = 1 if it reaches a wall
constant float3 BALL = float3(0.0, 2.05, 1.2);
constant float BALL_R = 0.62;
constant float3 ROOM_A = float3(-7.0, -1.3, -7.2);
constant float3 ROOM_B = float3(7.0, 4.8, 5.6);

static void hallBeam(int i, constant U& u, thread float3& o, thread float3& d, thread float3& c) {
    int fan = i / 14;
    float k = (float(i % 14) - 6.5) / 6.5, f = float(fan);
    o = float3((f - 1.0) * 3.6, fan == 1 ? 3.1 : 2.6, 5.0);
    float mode = gmod(floor(u.bar * 0.5) + f, 4.0), t = u.time * 1.1 + f * 2.0;
    float spread = 0.55 + 0.35 * sin(t * 0.7);
    float yaw = k * spread, pitch = -0.42 + 0.22 * sin(t);
    if (mode > 0.5 && mode < 1.5) pitch += 0.40 * sin(k * 5.0 + t * 2.0);     // wave
    if (mode > 1.5 && mode < 2.5) { yaw = 0.45 * cos(k * PI + t * 1.5); pitch = -0.40 + 0.40 * sin(k * PI + t * 1.5); }   // cone
    if (mode > 2.5) yaw += 0.25 * sin(u.beat * PI * 0.5) * sign(k);           // scissors
    d = normalize(float3(sin(yaw + (1.0 - f) * 0.35), pitch, -cos(yaw)));
    float hue = 0.33 * f + 0.10 * u.chord + 0.06 * k;
    float gate = 0.35 + 0.9 * (fan == 1 ? u.snare : u.kick) + 0.5 * u.arp * step(0.5, fract(float(i) * 0.5 + floor(u.beat * 4.0) * 0.5));
    c = neon(hue) * neon(hue) * gate + 0.04 * gate;
}
static float roomExit(float3 o, float3 d, thread float3& n) {
    float3 a = (ROOM_A - o) / d, b = (ROOM_B - o) / d, m = max(a, b);
    float t = min(m.x, min(m.y, m.z));
    n = t == m.x ? float3(-sign(d.x), 0.0, 0.0) : (t == m.y ? float3(0.0, -sign(d.y), 0.0) : float3(0.0, 0.0, -sign(d.z)));
    return t;
}
static float ballHit(float3 o, float3 d) {
    float3 w = o - BALL;
    float b = dot(w, d), q = b * b - dot(w, w) + BALL_R * BALL_R;
    return q > 0.0 && b < 0.0 ? -b - sqrt(q) : -1.0;
}
kernel void laser_setup(constant U& u [[buffer(0)]], device Beam* beams [[buffer(1)]], uint id [[thread_position_in_grid]]) {
    float3 o, d, c, n;
    hallBeam(int(id), u, o, d, c);
    float len = roomExit(o, d, n), hit = ballHit(o, d);
    Beam b;
    b.o = float4(o, 42.0);                                                   // the count, read back so loops stay loops
    b.d = float4(d, hit > 0.0 ? min(hit, len) : len);
    b.c = float4(c, hit > 0.0 && hit < len ? 0.0 : 1.0);
    beams[id] = b;
}
// The mirror tile that faces direction n (ball frame turns with time), and the position inside it.
static float3 ballTile(float3 n, float time, thread float2& f) {
    n.xz = rot2(time * 0.5) * n.xz;
    float la = asin(clamp(n.y, -1.0, 1.0)), rows = 18.0, row = floor(la / PI * rows) + 0.5;
    float cs = max(floor(36.0 * cos(row * PI / rows)), 3.0);
    float lo = atan2(n.z, n.x), cl = floor(lo / TAU * cs) + 0.5;
    f = float2(fract(lo / TAU * cs), fract(la / PI * rows)) - 0.5;
    float ry = row * PI / rows, rx = cl * TAU / cs;
    float3 m = float3(cos(ry) * cos(rx), sin(ry), cos(ry) * sin(rx));
    m += 0.05 * (float3(hash11(row * 7.0 + cl), hash11(cl * 3.0 + row), hash11(row + cl * 5.0)) - 0.5);    // hand-glued
    m.xz = rot2(-time * 0.5) * m.xz;
    return normalize(m);
}
// Closest approach of a view ray and beam i: x = squared distance, y = along the beam, z = weight.
static float3 beamNear(float3 ro, float3 rd, float tmax, constant Beam& m, thread float3& a) {
    float3 o = m.o.xyz, d = m.d.xyz, w = ro - o;
    float b = dot(rd, d), den = max(1.0 - b * b, 1e-4), dw = dot(d, w), rw = dot(rd, w);
    float q = clamp((dw - b * rw) / den, 0.0, m.d.w);                         // along the beam, not past its end
    float t = clamp(b * q - rw, 0.0, tmax);
    a = ro + rd * t;
    q = clamp(dot(a - o, d), 0.0, m.d.w);
    float3 v = a - o - d * q;
    return float3(dot(v, v), q, exp(-t * 0.05) * rsqrt(den));
}
static int beamCount(constant Beam* beams) { return int(beams[0].o.w); }
static float coreReach(float along) { return 0.16 + 0.03 * along; }           // half width of a ribbon
static float coreLight(float3 n) { float wd = 0.010 + 0.0035 * n.y; return wd / (n.x + wd * wd) * 0.0040 * n.z; }
static float coreShare(float3 n) { float x = sqrt(n.x) / coreReach(n.y); return smoothstep(1.0, 0.45, x); }

// Soft light along a ray. alpha: mean fog density along the beams near it, which breaks up the cores.
// withCores = 0 leaves out exactly the share that the ribbons draw.
static float4 hallHaze(float3 ro, float3 rd, float tmax, constant U& u, constant Beam* beams, float withCores) {
    float3 s = float3(0.0), a;
    float dens = 0.0, sum = 1e-5;
    int count = beamCount(beams);
    for (int i = 0; i < count; i++) {
        float3 n = beamNear(ro, rd, tmax, beams[i], a);
        float fog = 0.35 + 1.0 * vnoise(a * 1.6 + float3(u.time * 0.25, -u.time * 0.12, 0.0)), k = n.z / (0.02 + n.x * 6.0);
        float wide = 0.010 / (1.0 + n.x * 14.0) * smoothstep(2.5, 0.0, n.x) * n.z;
        s += beams[i].c.xyz * (wide + coreLight(n) * (1.0 - (1.0 - withCores) * coreShare(n))) * fog;
        dens += fog * k; sum += k;
    }
    return float4(s, dens / sum);
}
// Where the beams end on the room's surfaces.
static float3 beamEnds(float3 p, constant Beam* beams) {
    float3 s = float3(0.0);
    int count = beamCount(beams);
    for (int i = 0; i < count; i++) {
        float3 e = beams[i].o.xyz + beams[i].d.xyz * beams[i].d.w - p;
        float r = dot(e, e);
        s += beams[i].c.xyz * beams[i].c.w * (0.010 / (r * 6.0 + 0.004) + 0.02 / (r + 0.25));
    }
    return s * 0.13;
}
// Three lamps bounced off the mirror tiles.
static float3 ballSpots(float3 p, constant U& u, constant float4* hist) {
    float3 s = float3(0.0), q = p - BALL;
    float dist = length(q);
    q /= dist;
    float gain = (4.0 + 26.0 * ago(hist, dist * 0.05).y) / (dist * dist + 4.0) * 0.55;
    float2 f;
    for (int i = 0; i < 3; i++) {
        float3 l = normalize(float3((float(i) - 1.0) * 5.0, 3.6, -5.5 + float(i & 1) * 8.0) - BALL);
        float3 h = q + l;
        if (dot(h, h) < 0.02) continue;
        float3 r = reflect(-l, ballTile(normalize(h), u.time, f));           // where that tile really sends the lamp
        s += neon(0.33 * float(i) + 0.10 * u.chord) * smoothstep(0.050, 0.034, length(r - q)) * gain;
    }
    return s;
}
static void hallEye(constant U& u, thread float3& ro, thread float3& ta, thread float& roll) {
    float a = 0.30 * sin(u.time * 0.23) + u.mouse.x;
    ro = float3(sin(a) * 6.0, 0.1 + 0.35 * sin(u.time * 0.31) + clamp(u.mouse.y, -0.9, 1.0), 1.0 - cos(a) * 6.4);
    ta = float3(0.0, 0.75, 1.5);
    roll = 0.08 * sin(u.time * 0.4);
}
static void hallCam(float2 uv, constant U& u, thread float3& ro, thread float3& rd) {
    float3 ta;
    float roll;
    hallEye(u, ro, ta, roll);
    rd = camRay(centred(uv, u.res), ro, ta, roll, 1.2);
}
// haze: soft light in front of whatever the ray hits. mirror: beam ends on that surface plus,
// on the wet floor, the reflected room.
kernel void laser_fog(constant U& u [[buffer(0)]], constant Beam* beams [[buffer(1)]], constant float4* hist [[buffer(2)]],
                      texture2d<float, access::write> haze [[texture(0)]], texture2d<float, access::write> mirror [[texture(1)]],
                      uint2 g [[thread_position_in_grid]]) {
    float2 uv = (float2(g) + 0.5) / float2(float(haze.get_width()), float(haze.get_height()));
    float3 ro, rd, n;
    hallCam(uv, u, ro, rd);
    float tm = ballHit(ro, rd);
    bool ball = tm > 0.0;
    if (!ball) tm = roomExit(ro, rd, n);
    haze.write(hallHaze(ro, rd, tm, u, beams, 0.0), g);
    float3 m = float3(0.0), p = ro + rd * tm;
    if (!ball) m = beamEnds(p, beams);
    if (!ball && n.y > 0.5) {
        float wet = 0.35 + 0.65 * smoothstep(0.35, 0.65, vnoise2(p.xz * 0.9));
        float3 r = normalize(float3(rd.x + 0.03 * (vnoise2(p.xz * 9.0) - 0.5), -rd.y, rd.z)), n2;
        float t2 = roomExit(p, r, n2);
        float3 q = p + r * t2;
        float3 c = hallHaze(p, r, t2, u, beams, 1.0).xyz + (beamEnds(q, beams) + ballSpots(q, u, hist)) * 0.7;
        m += c * wet * 0.42 * (0.3 + pow(1.0 - abs(rd.y), 3.0));
    }
    mirror.write(float4(m, 1.0), g);
}
struct BeamV { float4 pos [[position]]; float index [[flat]]; };

// One camera-facing ribbon per beam, clipped by the hardware.
vertex BeamV vs_beam(uint vid [[vertex_id]], uint iid [[instance_id]], constant U& u [[buffer(0)]], constant Beam* beams [[buffer(2)]]) {
    Beam b = beams[iid];
    float3 ro, ta;
    float roll;
    hallEye(u, ro, ta, roll);
    float along = vid < 2u ? 0.0 : b.d.w, side = (vid & 1u) == 0u ? -1.0 : 1.0;
    float3 p = b.o.xyz + b.d.xyz * along;
    p += normalize(cross(b.d.xyz, p - ro)) * side * coreReach(along) * 1.05;
    float3 f = normalize(ta - ro), r = normalize(cross(float3(sin(roll), cos(roll), 0.0), f)), up = cross(f, r), d = p - ro;
    float z = dot(d, f);
    BeamV o;
    o.pos = float4(dot(d, r) * 1.2 * u.res.y / u.res.x, dot(d, up) * 1.2, 0.5 * z, z);
    o.pos.xy += float2(-2.0, 2.0) * u.jitter * z;
    o.index = float(iid);
    return o;
}
fragment float4 fs_beam(BeamV in [[stage_in]], constant U& u [[buffer(0)]], constant Beam* beams [[buffer(3)]], texture2d<float> haze [[texture(0)]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float2 uv = in.pos.xy / u.res + u.jitter;
    float3 ro, rd, nw, a;
    hallCam(uv, u, ro, rd);
    float tm = ballHit(ro, rd);
    if (tm < 0.0) tm = roomExit(ro, rd, nw);
    uint i = uint(in.index + 0.5);
    float3 n = beamNear(ro, rd, tm, beams[i], a);
    return float4(beams[i].c.xyz * coreLight(n) * coreShare(n) * haze.sample(smp, uv).w, 1.0);
}
fragment float4 fs_laser(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant float4* hist [[buffer(2)]],
                         texture2d<float> haze [[texture(0)]], texture2d<float> mirror [[texture(1)]]) {
    constexpr sampler smp(filter::linear, address::clamp_to_edge);
    float3 ro, rd, col, nw;
    hallCam(in.uv, u, ro, rd);
    float tm = ballHit(ro, rd);
    if (tm > 0.0) {
        float3 p = ro + rd * tm;
        float2 f;
        float3 r = reflect(rd, ballTile((p - BALL) / BALL_R, u.time, f));
        float3 q = p + r * roomExit(p, r, nw);
        // a tile shows the point of the room it faces: look that point up where the camera sees it, else the lamps only
        float3 ta, d = q - ro;
        float roll;
        hallEye(u, ro, ta, roll);
        float3 fw = normalize(ta - ro), rt = normalize(cross(float3(sin(roll), cos(roll), 0.0), fw)), up = cross(fw, rt);
        float z = dot(d, fw);
        float2 s = float2(dot(d, rt) * u.res.y / u.res.x, dot(d, up)) * 1.2 / max(z, 0.1);
        float seen = z > 0.1 && max(abs(s.x), abs(s.y)) < 1.0 ? 1.0 : 0.0;
        float2 suv = float2(0.5 + 0.5 * s.x, 0.5 - 0.5 * s.y);
        col = (mirror.sample(smp, suv).xyz + haze.sample(smp, suv).xyz) * seen + ballSpots(q, u, hist) * 0.8;
        col = smoothstep(0.48, 0.42, max(abs(f.x), abs(f.y))) * (col + 0.02 + 0.5 * haze.sample(smp, in.uv).xyz);
    } else {
        tm = roomExit(ro, rd, nw);
        float3 p = ro + rd * tm;
        col = mirror.sample(smp, in.uv).xyz + ballSpots(p, u, hist);
        float2 g = nw.y > 0.5 ? p.xz * 0.8 : (abs(nw.y) > 0.5 ? p.xz : (abs(nw.x) > 0.5 ? p.zy : p.xy)) * 0.5;
        float2 k = abs(fract(g) - 0.5);                                      // floor tiles and wall panels
        col = col * (0.6 + 0.4 * smoothstep(0.5, 0.48, max(k.x, k.y))) + 0.002;
        col *= exp(-tm * 0.05);
    }
    return float4(col + haze.sample(smp, in.uv).xyz, 1.0);
}
