// 1. RASTER HORIZON - copper bars as an accretion disc, and a ring scroller,
// both seen through integrated Schwarzschild light paths (horizon r = 1).
static float3 horizonDisc(float3 hit, float3 rd, constant U& u, constant float4* hist, thread float& alpha) {
    float r = length(hit.xz);
    float q = (r - 2.5) / 4.0;
    alpha = 0.0;
    if (q < 0.0 || q > 1.0) return float3(0.0);
    float ang = atan2(hit.z, hit.x);
    float3 c = float3(0.0);
    // bouncing copper bars, 9 stepped shades each like real raster lines
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float centre = 0.5 + 0.43 * sin(u.time * 0.8 + fi * 0.62 + 0.25 * sin(ang + u.time * 0.3));
        float d = abs(q - centre) / 0.088;
        if (d < 1.0) {
            float shade = floor((1.0 - d) * 9.0 + 0.5) / 9.0;
            float3 hue = neon(fi / 6.0 + u.time * 0.02);
            float a = smoothstep(0.0, 0.25, shade);
            float3 bar = mix(hue * hue * shade * 1.6, float3(1.8), pow(shade, 5.0));
            c = mix(c, bar, a); alpha = max(alpha, a);
        }
    }
    // fine dust lanes on a Keplerian shear
    float w = 2.6 / pow(r, 1.5);
    float a1 = ang + u.time * w * 2.0;
    float lane = fbm3(float3(r * 5.0, cos(a1) * 2.5, sin(a1) * 2.5));
    float dust = smoothstep(0.35, 0.8, lane);
    float3 warm = mix(float3(1.0, 0.25, 0.05), float3(0.35, 0.55, 1.4), 1.0 - q);
    c += warm * dust * 0.55 * (1.0 - alpha * 0.7);
    alpha = max(alpha, dust * 0.5);
    float edge = smoothstep(0.0, 0.05, q) * smoothstep(1.0, 0.85, q);
    // relativistic beaming
    float3 vel = normalize(float3(hit.z, 0.0, -hit.x));
    float beta = 0.62 / sqrt(r - 1.0);
    // Doppler times gravitational redshift; the shift moves hue as well as brightness
    float dop = sqrt(1.0 - beta * beta) / (1.0 + beta * dot(vel, rd)) * sqrt(1.0 - 1.0 / r) * 1.18;
    c *= pow(float3(dop), float3(-0.9, 0.0, 0.9));
    alpha *= edge;
    float4 ev = ago(hist, (r - 2.5) * 0.16);                    // beats roll outwards over the disc
    return c * edge * dop * dop * dop * (0.80 + 1.5 * ev.x + 0.6 * ev.y);
}

static float3 horizonText(float3 hit, constant U& u, constant uchar* text, thread float& alpha) {
    alpha = 0.0;
    float R = 8.5, cs = 0.185;
    float ang = atan2(hit.x, -hit.z);
    float x = (ang + PI) / TAU;
    float cells = floor(TAU * R / cs / 6.0);             // characters round the ring
    float cx = x * cells * 6.0 + u.time * 13.0;
    float wob = 0.35 * sin(ang * 3.0 + u.time * 1.7);
    float cy = 3.5 - (hit.y - wob) / cs;
    float len = max(u.textLen, 1.0);
    uint idx = uint(gmod(floor(cx / 6.0), len));
    float2 cell = float2(gmod(cx, 6.0), cy);
    float on = glyphBit(uint(text[idx]), cell);
    if (on < 0.5) return float3(0.0);
    float2 f = fract(cell) - 0.5;
    float dotm = smoothstep(0.52, 0.36, max(abs(f.x), abs(f.y)));
    alpha = 0.35 + 0.65 * dotm;
    float line = floor(cy * 2.0) / 14.0;
    // blue - light blue - cyan - white and back, the classic charset raster
    const int ramp[14] = {6, 6, 14, 14, 3, 13, 1, 1, 13, 3, 14, 14, 6, 6};
    float3 c = C64[ramp[int(gmod(floor(line * 14.0 + u.time * 9.0 + ang * 4.0), 14.0))]];
    return (c * 1.25 + 0.06) * dotm * (0.75 + 0.9 * u.snare);
}

static float3 horizonSky(float3 d) {
    float n = fbm3(d * 2.5 + 4.0);
    float m = fbm3(d * 5.0 - 2.0);
    float3 c = float3(0.05, 0.015, 0.11) * smoothstep(0.3, 0.8, n) * 2.0 + float3(0.0, 0.05, 0.08) * smoothstep(0.4, 0.8, m);
    float3 g = d * 90.0, id = floor(g);
    float h = hash31(id + 7.0);
    if (h > 0.985) {
        float s = smoothstep(0.45, 0.0, length(fract(g) - 0.5));
        c += s * s * neon(h * 91.0) * 1.2 + s * s;
    }
    return c;
}

fragment float4 fs_horizon(VOut in [[stage_in]], constant U& u [[buffer(0)]], constant uchar* text [[buffer(1)]], constant float4* hist [[buffer(2)]]) {
    float2 uv = centred(in.uv, u.res);
    float a = u.time * 0.13 + u.mouse.x * 1.5;
    float el = 0.20 + 0.16 * sin(u.time * 0.21) + u.mouse.y * 0.6;
    float dist = 15.5 - 1.5 * sin(u.time * 0.17);
    float3 ro = dist * float3(sin(a) * cos(el), sin(el), -cos(a) * cos(el));
    float3 v = camRay(uv, ro, float3(0.0), 0.12 * sin(u.time * 0.23), 1.75);
    float3 p = ro;
    float3 hv = cross(p, v);
    float h2 = dot(hv, hv);
    float3 col = float3(0.0);
    float tr = 1.0;
    float R = 8.5;
    bool eaten = false;
    float glow = 0.0, last = 0.0;
    for (int i = 0; i < 130; i++) {
        float r2 = dot(p, p), r = sqrt(r2);
        if (r < 1.0) { eaten = true; break; }
        if ((r > 17.5 && dot(p, v) > 0.0) || tr < 0.02) break;
        float dt = clamp(0.130 * r, 0.045, 1.2);                          // leapfrog: second order, so the steps can be long
        v += -1.5 * h2 * p / (r2 * r2 * r) * (0.5 * (dt + last));
        last = dt;
        float3 q = p + v * dt;
        glow += dt * exp(-abs(r - 1.5) * 5.0);
        float c0 = length(p.xz) - R, c1 = length(q.xz) - R;
        if (c0 * c1 < 0.0) {
            float3 hit = mix(p, q, c0 / (c0 - c1));
            if (abs(hit.y) < 1.2) {
                float al; float3 c = horizonText(hit, u, text, al);
                col += tr * c; tr *= 1.0 - al;
            }
        }
        if (p.y * q.y < 0.0) {
            float3 hit = mix(p, q, p.y / (p.y - q.y));
            float al; float3 c = horizonDisc(hit, normalize(v), u, hist, al);
            col += tr * c; tr *= 1.0 - al;
        }
        p = q;
    }
    if (!eaten) {
        col += tr * horizonSky(normalize(v));
        col += tr * glow * float3(0.55, 0.30, 0.95) * 0.10 * (1.0 + 2.0 * u.kick);
    }
    return float4(col, 1.0);
}
