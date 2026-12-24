// The sculpture of scene One Bit: an hourglass of touching atoms in a room 128 atoms wide. One unit is 1 / 2^32 of the room.
#include <math.h>
#include <stdint.h>
enum { HX_ATOMS = 65536 };
static int hx_atoms(uint32_t *out) {                                         // x, y, z, material: 0 brass, 1 glass, 2 sand
    int n = 0;
    for (int y = -47; y <= 47; y++) for (int z = -32; z <= 32; z++) for (int x = -32; x <= 32; x++) {
        double r = sqrt((double)(x * x + z * z)), h = fabs((double)y), a = atan2(z, x), bulb = h > 40 ? 0 : 1.6 + 24.0 * pow(sin(M_PI * 0.5 * fmin(h / 27.0, 1.0)), 1.6);
        if (h > 33 && h <= 40) bulb = 25.6 - 0.10 * (h - 33) * (h - 33);
        int m = -1;
        if (h > 40 && h <= 44 && r < 30.5 - (h > 43 ? 1.5 : 0)) m = 0;       // the two plates
        if (h <= 40) {
            double k = fmod(a / (2 * M_PI) * 3 + 3.5, 1.0) - 0.5;
            if (fabs(r - 28.2) < 1.6 + 0.8 * (((int)h % 14) < 2) && fabs(k) * 2 * M_PI * r / 3 < 1.7 + 0.8 * (((int)h % 14) < 2)) m = 0;   // three pillars
            double rib = fabs(fmod(a / (2 * M_PI) * 18 + 18.5, 1.0) - 0.5) * 2 * M_PI * r / 18;
            if (fabs(r - bulb - 0.8) < 0.72 && (rib < 0.55 || (int)(h + 2) % 9 == 0)) m = 1;      // glass, as a cage one can look through
            if (y < 0 && r < bulb - 1.0 && y < -40 + 21 - 0.62 * r) m = 2;    // fallen sand
            if (y > 0 && r < bulb - 1.0 && y < 17 + 0.35 * r && y > 1) m = 2; // sand still to fall
            if (y <= 1 && y > -20 && r < 1.2) m = 2;                          // the thread of sand in the neck
        }
        if (m < 0 || n >= HX_ATOMS) continue;
        out[n * 4] = (uint32_t)(int64_t)llround(x * 1.02 * 33554432.0);
        out[n * 4 + 1] = (uint32_t)(int64_t)llround(y * 1.02 * 33554432.0);
        out[n * 4 + 2] = (uint32_t)(int64_t)llround(z * 1.02 * 33554432.0);
        out[n * 4 + 3] = (uint32_t)m;
        n++;
    }
    return n;
}
// How the film runs: steps done at a given moment, and the places where time turns round. Bars are 2 s, 480 steps.
// 0-2 rest, 2-6 forwards, 6-10 back (exactly home), 12-14 forwards, one atom is moved by one unit, 14-16 back, 19-24 forwards
enum { HX_A = 1920, HX_B = HX_A + 1919, HX_C = HX_B + 959, HX_D = HX_C + 959, HX_E = HX_D + 1920 };
static double hx_slow(double x) { x = fmin(fmax(x, 0), 1); return 1.5 * x - 0.5 * x * x * x; }       // comes to a halt at 1
static int hx_bit_steps(double bar) {
    if (bar < 6) return (int)(HX_A * hx_slow((bar - 2) / 4));
    if (bar < 12) return HX_A + (int)((HX_B - HX_A) * (1 - hx_slow((10 - bar) / 4)) + 1e-9);
    if (bar < 14) return HX_B + (int)((HX_C - HX_B) * hx_slow((bar - 12) / 2));
    if (bar < 19) return HX_C + (int)((HX_D - HX_C) * (1 - hx_slow((16 - bar) / 2)) + 1e-9);
    return HX_D + (int)((HX_E - HX_D) * hx_slow((bar - 19) / 5));
}
