/* A MOS 6510 (documented opcodes) and a 6581 SID, enough to run a PSID tune, cycle by cycle. Header only, used by Tracker.c. */
#include <math.h>
#include <stdint.h>
#include <string.h>
typedef struct { uint8_t m[65536], a, x, y, s, p; uint16_t pc; } C64;
enum { sidC = 1, sidZ = 2, sidI = 4, sidD = 8, sidV = 64, sidN = 128 };
static inline uint8_t c64nz(C64 *c, uint8_t v) { c->p = (uint8_t)((c->p & ~(sidN | sidZ)) | (v & 128) | (v ? 0 : sidZ)); return v; }
static inline void c64adc(C64 *c, uint8_t v) { unsigned r = c->a + v + (c->p & sidC); c->p = (uint8_t)((c->p & ~(sidC | sidV)) | (r > 255) | ((~(c->a ^ v) & (c->a ^ r) & 128) ? sidV : 0)); c->a = c64nz(c, (uint8_t)r); }
static inline void c64cmp(C64 *c, uint8_t r, uint8_t v) { c->p = (uint8_t)((c->p & ~sidC) | (r >= v)); c64nz(c, (uint8_t)(r - v)); }
/* run from addr until the routine returns; 0 on an opcode that is not there or a routine that never ends */
static int c64call(C64 *c, uint16_t addr) {
    uint8_t *m = c->m; c->pc = addr; c->s = 0xFD; m[0x1FF] = 0xFF; m[0x1FE] = 0xFE;           /* returns to $ffff */
    for (int n = 0; n < 100000; n++) {
        if (c->pc == 0xFFFF) return 1;
        uint8_t op = m[c->pc++], v; uint16_t ea = 0; int cc = op & 3, bbb = (op >> 2) & 7, aaa = op >> 5;
#define B8 (m[c->pc++])
#define W16 (c->pc += 2, (uint16_t)(m[(uint16_t)(c->pc - 2)] | m[(uint16_t)(c->pc - 1)] << 8))
#define ZPW(z) ((uint16_t)(m[(uint8_t)(z)] | m[(uint8_t)((z) + 1)] << 8))
#define PUSH(q) (m[0x100 + c->s--] = (uint8_t)(q))
#define PULL (m[0x100 + ++c->s])
#define BR(cond) { int8_t d = (int8_t)B8; if (cond) c->pc = (uint16_t)(c->pc + d); continue; }
        switch (op) {
        case 0x00: return 0;
        case 0x20: { uint16_t t = W16, r = (uint16_t)(c->pc - 1); PUSH(r >> 8); PUSH(r); c->pc = t; continue; }
        case 0x60: { uint8_t lo = PULL, hi = PULL; c->pc = (uint16_t)((lo | hi << 8) + 1); continue; }
        case 0x4C: c->pc = W16; continue;
        case 0x10: BR(!(c->p & sidN)) case 0x30: BR(c->p & sidN) case 0x50: BR(!(c->p & sidV)) case 0x70: BR(c->p & sidV)
        case 0x90: BR(!(c->p & sidC)) case 0xB0: BR(c->p & sidC) case 0xD0: BR(!(c->p & sidZ)) case 0xF0: BR(c->p & sidZ)
        case 0x18: c->p &= ~sidC; continue; case 0x38: c->p |= sidC; continue; case 0x58: c->p &= ~sidI; continue; case 0x78: c->p |= sidI; continue;
        case 0xB8: c->p &= ~sidV; continue; case 0xD8: c->p &= ~sidD; continue; case 0xEA: continue;
        case 0x48: PUSH(c->a); continue; case 0x68: c->a = c64nz(c, PULL); continue; case 0x08: PUSH(c->p | 0x30); continue; case 0x28: c->p = PULL; continue;
        case 0xAA: c->x = c64nz(c, c->a); continue; case 0x8A: c->a = c64nz(c, c->x); continue; case 0xA8: c->y = c64nz(c, c->a); continue; case 0x98: c->a = c64nz(c, c->y); continue;
        case 0xBA: c->x = c64nz(c, c->s); continue; case 0x9A: c->s = c->x; continue;
        case 0xE8: c->x = c64nz(c, c->x + 1); continue; case 0xC8: c->y = c64nz(c, c->y + 1); continue; case 0xCA: c->x = c64nz(c, c->x - 1); continue; case 0x88: c->y = c64nz(c, c->y - 1); continue;
        }
        /* addressing: the regular grid of the instruction set */
        if (cc == 1) switch (bbb) { case 0: ea = ZPW(B8 + c->x); break; case 1: ea = B8; break; case 2: ea = c->pc++; break; case 3: ea = W16; break; case 4: { uint8_t z = B8; ea = (uint16_t)(ZPW(z) + c->y); break; } case 5: ea = (uint8_t)(B8 + c->x); break; case 6: ea = (uint16_t)(W16 + c->y); break; default: ea = (uint16_t)(W16 + c->x); }
        else { int usey = cc == 2 && (aaa == 4 || aaa == 5);
            switch (bbb) { case 0: ea = c->pc++; break; case 1: ea = B8; break; case 2: break; case 3: ea = W16; break; case 5: ea = (uint8_t)(B8 + (usey ? c->y : c->x)); break; case 7: ea = (uint16_t)(W16 + (usey ? c->y : c->x)); break; default: return 0; } }
        if (cc == 1) switch (aaa) { case 0: c->a = c64nz(c, c->a | m[ea]); break; case 1: c->a = c64nz(c, c->a & m[ea]); break; case 2: c->a = c64nz(c, c->a ^ m[ea]); break; case 3: c64adc(c, m[ea]); break; case 4: m[ea] = c->a; break; case 5: c->a = c64nz(c, m[ea]); break; case 6: c64cmp(c, c->a, m[ea]); break; default: c64adc(c, (uint8_t)~m[ea]); }
        else if (cc == 2) {
            v = bbb == 2 ? c->a : m[ea];
            if (aaa == 4) m[ea] = c->x; else if (aaa == 5) c->x = c64nz(c, m[ea]); else if (aaa == 6) m[ea] = c64nz(c, v - 1); else if (aaa == 7) m[ea] = c64nz(c, v + 1);
            else { unsigned carry = c->p & sidC, out = aaa < 2 ? v >> 7 : v & 1u; v = (uint8_t)(aaa == 0 ? v << 1 : aaa == 1 ? v << 1 | carry : aaa == 2 ? v >> 1 : v >> 1 | carry << 7); c->p = (uint8_t)((c->p & ~sidC) | out); c64nz(c, v); if (bbb == 2) c->a = v; else m[ea] = v; }
        } else if (cc == 0) switch (aaa) { case 1: c->p = (uint8_t)((c->p & ~(sidN | sidV | sidZ)) | (m[ea] & 0xC0) | (c->a & m[ea] ? 0 : sidZ)); break; case 4: m[ea] = c->y; break; case 5: c->y = c64nz(c, m[ea]); break; case 6: c64cmp(c, c->y, m[ea]); break; case 7: c64cmp(c, c->x, m[ea]); break; default: return 0; }
        else return 0;
    }
    return 0;
}
#undef B8
#undef W16
#undef ZPW
#undef PUSH
#undef PULL
#undef BR
typedef struct { uint32_t acc, lfsr; int env, rate, exp, state, gate; } SidVoice;
typedef struct { SidVoice v[3]; float lp, bp; } Sid;
static const uint16_t sidRate[16] = {9, 32, 63, 95, 149, 220, 267, 313, 392, 977, 1954, 3126, 3907, 11720, 19532, 31251};
static void sidReset(Sid *s) { memset(s, 0, sizeof *s); for (int i = 0; i < 3; i++) { s->v[i].lfsr = 0x7FFFF8; s->v[i].state = 2; } }
static inline unsigned sidNoise(uint32_t l) { return ((l >> 11) & 0x800) | ((l >> 10) & 0x400) | ((l >> 7) & 0x200) | ((l >> 5) & 0x100) | ((l >> 4) & 0x80) | ((l >> 1) & 0x40) | ((l << 1) & 0x20) | ((l << 2) & 0x10); }
/* the 12-bit waveform at accumulator acc; combined waveforms as the AND of their parts */
static inline unsigned sidWave(const uint8_t *r, uint32_t acc, uint32_t ring, uint32_t lfsr) {
    unsigned ctl = r[4], out = 0xFFF, pw = (unsigned)(r[2] | (r[3] & 15) << 8); if (!(ctl & 0xF0)) return 0x800;
    if (ctl & 0x10) { uint32_t t = ctl & 4 ? acc ^ ring : acc; out &= (((t & 0x800000) ? ~acc : acc) >> 11) & 0xFFF; }
    if (ctl & 0x20) out &= acc >> 12;
    if (ctl & 0x40) out &= (acc >> 12) >= pw || (ctl & 8) ? 0xFFF : 0;
    if (ctl & 0x80) out &= sidNoise(lfsr);
    return out;
}
/* one 1 MHz cycle: oscillators and envelopes; *direct and *filtered get the two halves of the mix */
static inline void sidCycle(Sid *s, const uint8_t *r, float *direct, float *filtered) {
    int msb[3];
    for (int i = 0; i < 3; i++) {
        SidVoice *v = &s->v[i]; const uint8_t *q = r + 7 * i; uint32_t old = v->acc;
        if (q[4] & 8) v->acc = 0; else v->acc = (v->acc + (uint32_t)(q[0] | q[1] << 8)) & 0xFFFFFF;
        msb[i] = !(old & 0x800000) && (v->acc & 0x800000);
        if (!(old & 0x080000) && (v->acc & 0x080000)) v->lfsr = ((v->lfsr << 1) | (((v->lfsr >> 22) ^ (v->lfsr >> 17)) & 1)) & 0x7FFFFF;
        int g = q[4] & 1; if (g && !v->gate) { v->state = 0; } else if (!g && v->gate) v->state = 2; v->gate = g;
        int idx = v->state == 0 ? q[5] >> 4 : v->state == 1 ? q[5] & 15 : q[6] & 15;
        v->rate = (v->rate + 1) & 0x7FFF;                                              /* the counter that causes the ADSR bug */
        if (v->rate == sidRate[idx]) {
            v->rate = 0;
            int period = v->env >= 93 ? 1 : v->env >= 54 ? 2 : v->env >= 26 ? 4 : v->env >= 14 ? 8 : v->env >= 6 ? 16 : 30;
            if (v->state == 0) { v->exp = 0; if (++v->env >= 255) { v->env = 255; v->state = 1; } }
            else if (++v->exp >= period) { v->exp = 0; if (v->env > 0 && !(v->state == 1 && v->env <= (q[6] >> 4) * 17)) v->env--; }
        }
    }
    for (int i = 0; i < 3; i++) if ((r[7 * i + 4] & 2) && msb[(i + 2) % 3]) s->v[i].acc = 0;          /* hard sync */
    *direct = *filtered = 0;
    for (int i = 0; i < 3; i++) {
        float x = ((int)sidWave(r + 7 * i, s->v[i].acc, s->v[(i + 2) % 3].acc, s->v[i].lfsr) - 0x800) * (float)s->v[i].env * (1.0f / (2048.0f * 255.0f * 3.0f));
        if (r[0x17] & (1 << i)) *filtered += x; else if (!(i == 2 && (r[0x18] & 0x80))) *direct += x;
    }
}
/* The filter, once per output sample group: dt cycles of input already averaged. Corner frequency against the cutoff register's
   high byte, damping against resonance and the 0.84 passband gain were measured with filtered noise from libsidplayfp's 6581. */
static inline float sidFilter(Sid *s, const uint8_t *r, float in, int dt) {
    static const float at[13] = {0, 8, 16, 32, 48, 64, 80, 96, 112, 128, 160, 192, 256}, hzAt[13] = {355, 390, 465, 645, 1350, 2370, 4130, 6270, 8680, 9500, 13200, 16600, 19000};
    float fc = r[0x16] + (r[0x15] & 7) / 8.0f; int i = 0; while (i < 11 && fc >= at[i + 1]) i++;
    float hz = hzAt[i] + (hzAt[i + 1] - hzAt[i]) * (fc - at[i]) / (at[i + 1] - at[i]), res = (r[0x17] >> 4) / 15.0f;
    float w = 2.0f * sinf(3.14159265f * hz * dt / 985248.0f), damp = 1.8f - res * (1.95f - 0.67f * res);
    s->lp += w * s->bp; float hp = in - s->lp - damp * s->bp; s->bp += w * hp;
    return 0.84f * ((r[0x18] & 0x10 ? s->lp : 0) + (r[0x18] & 0x20 ? s->bp : 0) + (r[0x18] & 0x40 ? hp : 0));
}
