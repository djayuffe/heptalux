/* One replayer for the sample based tracker formats, written from the format descriptions. Pitch is kept as a period in
   quarter Paula units (Amiga mode) or in 1/64 semitones (linear mode); a slide of n is 4n in either. */
#include "Tracker.h"
#include "Sid.h"
#include "../third_party/hivelytracker/hvl_replay.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void hvl_play_irq(struct hvl_tune *ht);
void hvl_mixchunk(struct hvl_tune *ht, uint32 samples, int8 *buf1, int8 *buf2, int32 bufmod);

enum { MOD, STM, S3M, XM, IT };
enum { NOFF = 253, NFADE = 252, NCUT = 254, MIDC = 61, CHANS = 64, POOL = 96, DUR = TR_RATE / 400 };
/* effects, shared by all formats; EX carries the ProTracker E numbers */
enum { NONE, ARP, PUP, PDN, TPO, VIB, TPV, VBV, TRM, PAN, OFS, VSL, JMP, VOL, BRK, EX, SPD, TMP, GVL, GVS, KOF, ENV, PSL, RTG, TMR, FVB, CVL, CVS, PBR, FLT, XF, SX, DSL };

typedef struct { float *d; int len, ls, le, loop, sls, sle, sloop, vol, gvol, pan, vs, vd, vr, vt; double c5; } Smp;
typedef struct { int on, n, sus, sus2, lps, lpe, loop, hold; int x[25], y[25]; } Env;
typedef struct { uint8_t note[121], smp[121]; Env vol, pan, pit; int filt, fade, gvol, nna, dct, dca, dpan, pps, ppc, cut, res, vt, vs, vd, vr; } Ins;
typedef struct { uint8_t note, ins, fx, par, vfx, vpar; int8_t vol; } Cell;
typedef struct {
    int type, ch, nord, npat, speed, tempo, gvol, linear, useins, oldfx, link, fastvol, amiga, restart; double clock;
    int order[256], rows[256]; Cell *pat[256]; Ins *ins[256]; Smp smp[256]; int cpan[CHANS], cvol[CHANS];
} Mdl;
typedef struct { int x; } EPos;
typedef struct {
    const Smp *s; const Ins *in; int smp, ins, note, on, off, fading, chan, dir, kill, back, bg; double pos, per, tgt; int vol, cv, pan, fade; EPos ev, ep, et; int ex;
    int avp, avs, cut, res; float gl, gr, y1l, y2l; double hz, inc; float env;
} Voice;
typedef struct {
    Voice v; Cell c; uint8_t mem[40]; int vol, pan, ins, smp, cvol; int vp, tp, pp, vw, tw, pw, gliss, loopRow, loopN, delay, cut, retrig, tremor, tremOn, nna, arp, fine, ofs, noff;
    double dper, dvol, dpan; int cutoff, reso;
} Chan;
typedef struct { const uint8_t *d; size_t n; } Buf;
static int u8(Buf b, size_t o) { return o < b.n ? b.d[o] : 0; }
static int s8(Buf b, size_t o) { return (int8_t)u8(b, o); }
static int l16(Buf b, size_t o) { return u8(b, o) | u8(b, o + 1) << 8; }
static int b16(Buf b, size_t o) { return u8(b, o) << 8 | u8(b, o + 1); }
static uint32_t l32(Buf b, size_t o) { return (uint32_t)l16(b, o) | (uint32_t)l16(b, o + 2) << 16; }
static int is(Buf b, size_t o, const char *s) { size_t n = strlen(s); return o + n <= b.n && !memcmp(b.d + o, s, n); }
static int mini(int a, int b) { return a < b ? a : b; }
static int maxi(int a, int b) { return a > b ? a : b; }
static int lim(int a, int l, int h) { return a < l ? l : a > h ? h : a; }
static void name(char *out, Buf b, size_t o, int n) { int k = 0; for (int i = 0; i < n && i < 31; i++) { int c = u8(b, o + i); if (!c) break; out[k++] = c < 32 || c > 126 ? ' ' : (char)c; } while (k && out[k - 1] == ' ') k--; out[k] = 0; }

static int newpat(Mdl *m, int p, int rows) {
    if (p < 0 || p > 255) return 0;
    m->rows[p] = lim(rows, 1, 256); m->pat[p] = calloc((size_t)m->rows[p] * m->ch, sizeof(Cell));
    if (!m->pat[p]) return 0;
    for (int i = 0; i < m->rows[p] * m->ch; i++) m->pat[p][i].vol = -1;
    return 1;
}
/* pcm: bits 8/16, sign, delta. Never reads past the file. */
static void load(Smp *s, Buf b, size_t o, int len, int bits, int sgn, int delta) {
    if (o >= b.n) len = 0;
    len = (int)fmin(len, (double)(b.n - mini((int)fmin(o, 2e9), (int)fmin(b.n, 2e9))) / (bits / 8)); if (len < 0) len = 0;
    s->d = calloc((size_t)len + 4, sizeof(float)); s->len = s->d ? len : 0; int acc = 0;
    for (int i = 0; i < s->len; i++) {
        int v = bits == 16 ? l16(b, o + 2 * (size_t)i) : u8(b, o + i);
        if (delta) acc += bits == 16 ? (int16_t)v : (int8_t)v; else acc = sgn ? bits == 16 ? (int16_t)v : (int8_t)v : v - (bits == 16 ? 32768 : 128);
        s->d[i] = bits == 16 ? (int16_t)acc / 32768.0f : (int8_t)acc / 128.0f;
    }
}
static void loops(Smp *s) {
    s->le = mini(s->le, s->len); if (!s->loop || s->ls < 0 || s->le - s->ls < 2) s->loop = 0;
    s->sle = mini(s->sle, s->len); if (!s->sloop || s->sls < 0 || s->sle - s->sls < 2) s->sloop = 0;
}

/* ---------------------------------------------------------------- loaders */
static void ptfx(Cell *c, int fx, int p, int xm) {
    static const uint8_t t[16] = {ARP, PUP, PDN, TPO, VIB, TPV, VBV, TRM, PAN, OFS, VSL, JMP, VOL, BRK, EX, SPD};
    c->fx = t[fx & 15]; c->par = (uint8_t)p;
    if (fx == 0 && !p) c->fx = NONE;
    if (fx == 15 && p >= 32) c->fx = TMP;
    if (fx == 15 && !p) c->fx = NONE;
    if (fx == 13) c->par = (uint8_t)((p >> 4) * 10 + (p & 15));
    if (!xm && p == 0 && (fx == 1 || fx == 2 || fx == 10)) c->fx = NONE;
}
static int amigaNote(int per) { return per > 0 ? lim((int)floor(MIDC + 12.0 * log2(428.0 / per) + 0.5), 1, 119) : 0; }
static int plausible15(Buf b) {
    if (b.n < 600) return 0;
    int nz = 0;
    for (int i = 0; i < 15; i++) { size_t o = 20 + 30 * (size_t)i; if (u8(b, o + 24) > 15 || u8(b, o + 25) > 64 || b16(b, o + 22) > 32768) return 0; nz += b16(b, o + 22) > 0; for (int k = 0; k < 20; k++) { int c = u8(b, o + k); if (c && (c < 32 || c > 126)) return 0; } }
    int n = u8(b, 470); if (!nz || n < 1 || n > 128) return 0;
    for (int i = 0; i < 128; i++) if (u8(b, 472 + i) > 63) return 0;
    return 1;
}
static int load_mod(Mdl *m, Buf b, char *fmt, int nins) {
    size_t head = nins == 31 ? 1084 : 600; int order = nins == 31 ? 950 : 470, flt8 = 0;
    m->type = MOD; m->ch = 4; m->amiga = 1; m->clock = 7093789.2 * 2.0; m->tempo = 125; m->speed = 6; m->gvol = 128;
    if (nins == 31) {
        char id[5] = {(char)u8(b, 1080), (char)u8(b, 1081), (char)u8(b, 1082), (char)u8(b, 1083), 0};
        if (!strcmp(id, "M.K.") || !strcmp(id, "M!K!") || !strcmp(id, "M&K!") || !strcmp(id, "N.T.")) strcpy(fmt, "ProTracker");
        else if (!strcmp(id, "FLT4")) strcpy(fmt, "StarTrekker 4");
        else if (!strcmp(id, "FLT8")) { strcpy(fmt, "StarTrekker 8"); m->ch = 8; flt8 = 1; }
        else if (!strcmp(id, "CD81") || !strcmp(id, "OKTA") || !strcmp(id, "OCTA")) { strcpy(fmt, "Oktalyzer 8"); m->ch = 8; }
        else if (id[1] == 'C' && id[2] == 'H' && id[3] == 'N' && id[0] > '0' && id[0] <= '9') { m->ch = id[0] - '0'; snprintf(fmt, 24, "FastTracker %dCHN", m->ch); }
        else if (id[2] == 'C' && (id[3] == 'H' || id[3] == 'N') && id[0] >= '0' && id[0] <= '9' && id[1] >= '0' && id[1] <= '9') { m->ch = lim((id[0] - '0') * 10 + id[1] - '0', 1, 32); snprintf(fmt, 24, "FastTracker %dCH", m->ch); }
        else return 0;
        if (m->ch != 4 && !flt8) m->clock = 14317056.0;
    } else strcpy(fmt, "Soundtracker 15");
    m->nord = lim(u8(b, order), 1, 128); int top = 0;
    m->restart = u8(b, order + 1) < m->nord && nins == 31 ? u8(b, order + 1) : 0;
    for (int i = 0; i < 128; i++) { m->order[i] = u8(b, order + 2 + i); if (m->order[i] < 128) top = maxi(top, m->order[i] | flt8); }   /* unused orders count: that is how the files were written */
    if (flt8) for (int i = 0; i < 128; i++) m->order[i] >>= 1;
    int pats = flt8 ? (top + 1) / 2 : top + 1; m->npat = pats; size_t at = head;
    for (int p = 0; p < pats; p++) {
        if (!newpat(m, p, 64)) return 0;
        for (int half1 = 0; half1 <= flt8; half1++) for (int r = 0; r < 64; r++) for (int c = 0; c < (flt8 ? 4 : m->ch); c++, at += 4) {
            Cell *e = &m->pat[p][r * m->ch + c + 4 * half1]; int a = u8(b, at), d = u8(b, at + 1), f = u8(b, at + 2);
            e->note = (uint8_t)amigaNote((a & 15) << 8 | d); e->ins = (uint8_t)((nins == 31 ? a & 0xF0 : 0) | f >> 4); ptfx(e, f & 15, u8(b, at + 3), 0);
        }
    }
    for (int i = 0; i < nins; i++) {
        size_t o = 20 + 30 * (size_t)i; Smp *s = &m->smp[i + 1]; int len = 2 * b16(b, o + 22), ft = u8(b, o + 24) & 15, ls = b16(b, o + 26), ll = b16(b, o + 28);
        load(s, b, at, len, 8, 1, 0); at += (size_t)len; s->vol = mini(u8(b, o + 25), 64); s->gvol = 64; s->pan = -1; s->c5 = 8363.0 * exp2((ft > 7 ? ft - 16 : ft) / 96.0);
        s->ls = 2 * ls; if (nins == 15 && 2 * ls + 2 * ll > len) s->ls = ls; s->le = s->ls + 2 * ll; s->loop = ll > 1; loops(s);
    }
    for (int c = 0; c < m->ch; c++) m->cpan[c] = (c & 3) == 0 || (c & 3) == 3 ? 72 : 184;
    return 1;
}
static void st3fx(Cell *c, int f, int p) {
    static const uint8_t t[27] = {NONE, SPD, JMP, BRK, DSL, PDN, PUP, TPO, VIB, TMR, ARP, VBV, TPV, CVL, CVS, OFS, PSL, RTG, TRM, SX, TMP, FVB, GVL, GVS, PAN, PBR, FLT};
    c->fx = f > 0 && f <= 26 ? t[f] : NONE; c->par = (uint8_t)p;
}
static int load_stm(Mdl *m, Buf b) {
    m->type = STM; m->ch = 4; m->amiga = 1; m->clock = 14317056.0; m->tempo = 125; m->speed = maxi(u8(b, 32) >> 4, 1); m->gvol = 2 * mini(u8(b, 34), 64); m->npat = mini(u8(b, 33), 64);
    if (!u8(b, 34)) m->gvol = 128;
    for (int i = 0; i < 128; i++) { m->order[i] = u8(b, 1040 + i); if (m->order[i] >= 99) break; m->nord++; }
    size_t at = 1168;
    for (int p = 0; p < m->npat; p++) {
        if (!newpat(m, p, 64)) return 0;
        for (int r = 0; r < 256; r++, at += 4) {
            Cell *e = &m->pat[p][r]; int n = u8(b, at), i = u8(b, at + 1), f = u8(b, at + 2), v = (i & 7) | (f & 0xF0) >> 1, x = f & 15, y = u8(b, at + 3);
            if (n < 251 && (n & 15) < 12) e->note = (uint8_t)lim((n >> 4) * 12 + (n & 15) + 37, 1, 119); else if (n == 254) e->note = NCUT;
            e->ins = (uint8_t)(i >> 3); if (v <= 64) e->vol = (int8_t)v;
            st3fx(e, x <= 10 ? x : 0, y); if (x == 1) { e->par = (uint8_t)(y >> 4); if (!e->par) e->fx = NONE; } if (x == 3) e->par = (uint8_t)((y >> 4) * 10 + (y & 15));
        }
    }
    for (int i = 0; i < 31; i++) {
        size_t o = 48 + 32 * (size_t)i; Smp *s = &m->smp[i + 1]; load(s, b, (size_t)l16(b, o + 14) << 4, l16(b, o + 16), 8, 1, 0);
        s->ls = l16(b, o + 18); s->le = l16(b, o + 20); s->loop = s->le != 0xFFFF && s->le > s->ls; s->vol = mini(u8(b, o + 22), 64); s->gvol = 64; s->pan = -1; s->c5 = maxi(l16(b, o + 24), 1); loops(s);
    }
    for (int c = 0; c < 4; c++) m->cpan[c] = c & 1 ? 176 : 80;
    return m->nord > 0;
}
static int load_s3m(Mdl *m, Buf b) {
    m->type = S3M; m->amiga = 1; m->clock = 14317056.0; int no = l16(b, 0x20), ni = l16(b, 0x22), np = l16(b, 0x24), ffi = l16(b, 0x2A), map[32]; m->fastvol = l16(b, 0x28) == 0x1300 || (l16(b, 0x26) & 64); m->ch = 0;
    for (int i = 0; i < 32; i++) { int s = u8(b, 0x40 + i); map[i] = -1; if (s < 16) { map[i] = m->ch; m->cpan[m->ch++] = u8(b, 0x33) & 128 ? s & 8 ? 0xC0 : 0x40 : 128; } }
    if (!m->ch) return 0;
    m->gvol = mini(u8(b, 0x30), 64) * 2; m->speed = maxi(u8(b, 0x31), 1); m->tempo = maxi(u8(b, 0x32), 32); size_t pi = 0x60 + (size_t)no, pp = pi + 2 * (size_t)ni;
    if (u8(b, 0x35) == 252) for (int i = 0; i < 32; i++) { int v = u8(b, pp + 2 * (size_t)np + i); if (map[i] >= 0 && v & 32) m->cpan[map[i]] = (v & 15) * 17; }
    for (int i = 0; i < no && i < 256; i++) { int o = u8(b, 0x60 + i); if (o == 255) break; m->order[m->nord++] = o == 254 ? 254 : o; }
    m->npat = mini(np, 255);
    for (int p = 0; p < m->npat; p++) {
        if (!newpat(m, p, 64)) return 0;
        size_t at = (size_t)l16(b, pp + 2 * (size_t)p) << 4; if (!at) continue; at += 2;
        for (int r = 0; r < 64 && at < b.n;) {
            int w = u8(b, at++); if (!w) { r++; continue; } Cell x, *e = map[w & 31] >= 0 ? &m->pat[p][r * m->ch + map[w & 31]] : &x;
            if (w & 32) { int n = u8(b, at), i = u8(b, at + 1); at += 2; if (n == 254) e->note = NCUT; else if (n < 254 && (n & 15) < 12) e->note = (uint8_t)lim((n >> 4) * 12 + (n & 15) + 13, 1, 119); e->ins = (uint8_t)i; }
            if (w & 64) { int v = u8(b, at++); if (v <= 64) e->vol = (int8_t)v; }
            if (w & 128) { int f = u8(b, at), y = u8(b, at + 1); at += 2; st3fx(e, f, y); if (f == 3) e->par = (uint8_t)((y >> 4) * 10 + (y & 15)); if (f == 22) e->par = (uint8_t)mini(y * 2, 128); if (f == 24) { e->par = (uint8_t)mini(y * 2, 255); if (y > 128) e->fx = NONE; } }
        }
    }
    for (int i = 0; i < mini(ni, 255); i++) {
        size_t o = (size_t)l16(b, pi + 2 * (size_t)i) << 4; Smp *s = &m->smp[i + 1]; if (u8(b, o) != 1) continue;
        int fl = u8(b, o + 0x1F); if (u8(b, o + 0x1E)) continue;
        load(s, b, ((size_t)u8(b, o + 0x0D) << 16 | (size_t)l16(b, o + 0x0E)) << 4, (int)fmin(l32(b, o + 0x10), 1e8), fl & 4 ? 16 : 8, ffi == 1, 0);
        s->ls = (int)fmin(l32(b, o + 0x14), 1e8); s->le = (int)fmin(l32(b, o + 0x18), 1e8); s->loop = fl & 1; s->vol = mini(u8(b, o + 0x1C), 64); s->gvol = 64; s->pan = -1; s->c5 = fmax(l32(b, o + 0x20), 1); loops(s);
    }
    return m->nord > 0;
}
static void xmenv(Env *e, Buf b, size_t o, int n, int sus, int ls, int le, int type) {
    e->n = mini(n, 12); e->on = type & 1 && e->n > 0; e->hold = type & 2 ? 1 : 0; e->loop = type & 4 ? 1 : 0; e->sus = e->sus2 = sus; e->lps = ls; e->lpe = le;
    for (int i = 0; i < e->n; i++) { e->x[i] = l16(b, o + 4 * (size_t)i); e->y[i] = l16(b, o + 4 * (size_t)i + 2); }
    if (e->sus >= e->n) e->hold = 0;
    if (e->lpe >= e->n || e->lps > e->lpe) e->loop = 0;
}
static int load_xm(Mdl *m, Buf b) {
    m->type = XM; m->clock = 14317056.0; m->useins = 1; m->gvol = 128; size_t at = 60 + (size_t)l32(b, 60); m->nord = lim(l16(b, 64), 1, 256); m->restart = l16(b, 66); m->ch = lim(l16(b, 68), 1, CHANS); m->npat = mini(l16(b, 70), 255); int ni = mini(l16(b, 72), 255), ns = 0;
    m->linear = l16(b, 74) & 1; m->speed = maxi(l16(b, 76), 1); m->tempo = maxi(l16(b, 78), 32); for (int i = 0; i < 256; i++) m->order[i] = u8(b, 80 + i);
    for (int p = 0; p < m->npat; p++) {
        size_t h = l32(b, at); int rows = l16(b, at + 5); size_t sz = (size_t)l16(b, at + 7), q = at + h, end = q + sz; at = end; if (!newpat(m, p, rows)) return 0;
        if (sz) for (int i = 0; i < m->rows[p] * m->ch && q < end; i++) {
            Cell *e = &m->pat[p][i]; int f = u8(b, q), n = 0, in = 0, v = 0, x = 0, y = 0; if (f & 128) q++; else f = 31;
            if (f & 1) n = u8(b, q++); if (f & 2) in = u8(b, q++); if (f & 4) v = u8(b, q++); if (f & 8) x = u8(b, q++); if (f & 16) y = u8(b, q++);
            e->note = (uint8_t)(n == 97 ? NOFF : n ? lim(n + 12, 1, 119) : 0); e->ins = (uint8_t)in;
            if (x || y) switch (x) {
                case 16: e->fx = GVL; e->par = (uint8_t)mini(y * 2, 128); break; case 17: e->fx = GVS; e->par = (uint8_t)y; break; case 20: e->fx = KOF; e->par = (uint8_t)y; break; case 21: e->fx = ENV; e->par = (uint8_t)y; break;
                case 25: e->fx = PSL; e->par = (uint8_t)y; break; case 27: e->fx = RTG; e->par = (uint8_t)y; break; case 29: e->fx = TMR; e->par = (uint8_t)y; break; case 33: e->fx = XF; e->par = (uint8_t)y; break;
                default: if (x < 16) ptfx(e, x, y, 1); }
            if (v >= 0x10 && v <= 0x50) e->vol = (int8_t)(v - 16); else if (v >= 0x60) { static const uint8_t t[10] = {VSL, VSL, EX, EX, VIB, VIB, PAN, PSL, PSL, TPO}; int k = (v >> 4) - 6, z = v & 15; e->vfx = t[k]; e->vpar = (uint8_t)(k == 0 ? z : k == 1 ? z << 4 : k == 2 ? 0xB0 | z : k == 3 ? 0xA0 | z : k == 4 ? z << 4 : k == 5 ? z : k == 6 ? z * 17 : k == 7 ? z : k == 8 ? z << 4 : z << 4); if (k == 4) e->vfx = NONE; if (!z && (k < 2 || k == 7 || k == 8)) e->vfx = NONE; }
        }
    }
    for (int i = 1; i <= ni; i++) {
        size_t h = l32(b, at); int n = l16(b, at + 27); if (at >= b.n) break; Ins *x = m->ins[i] = calloc(1, sizeof(Ins)); if (!x) return 0; x->gvol = 128; x->dpan = -1; x->cut = 127;
        if (n) {
            size_t sh = l32(b, at + 29); for (int k = 0; k < 96; k++) { x->smp[k + 13] = (uint8_t)(u8(b, at + 33 + k) < n && ns + u8(b, at + 33 + k) < 254 ? ns + u8(b, at + 33 + k) + 1 : 0); } for (int k = 0; k < 121; k++) x->note[k] = (uint8_t)k;
            xmenv(&x->vol, b, at + 129, u8(b, at + 225), u8(b, at + 227), u8(b, at + 228), u8(b, at + 229), u8(b, at + 233)); xmenv(&x->pan, b, at + 177, u8(b, at + 226), u8(b, at + 230), u8(b, at + 231), u8(b, at + 232), u8(b, at + 234));
            x->vt = u8(b, at + 235); x->vr = u8(b, at + 236); x->vd = u8(b, at + 237); x->vs = u8(b, at + 238); x->fade = l16(b, at + 239); size_t q = at + h, d = q + sh * (size_t)n;
            for (int k = 0; k < n; k++, q += sh) { int len = (int)fmin(l32(b, q), 1e8), ty = u8(b, q + 14), w = ty & 16 ? 2 : 1; if (ns < 254) { Smp *s = &m->smp[++ns]; load(s, b, d, len / w, 8 * w, 1, 1); s->ls = (int)fmin(l32(b, q + 4), 1e8) / w; s->le = s->ls + (int)fmin(l32(b, q + 8), 1e8) / w; s->loop = ty & 3; s->vol = mini(u8(b, q + 12), 64); s->gvol = 64; s->pan = u8(b, q + 15); s->c5 = 8363.0 * exp2(s8(b, q + 16) / 12.0 + s8(b, q + 13) / 1536.0) ; if (s->c5 < 1.0) s->c5 = 1.0; loops(s); }   /* fine: 1/128 semitone */
                d += (size_t)len; }
            at = d;
        } else at += h;
    }
    for (int c = 0; c < m->ch; c++) m->cpan[c] = 128;
    return 1;
}
static void itpack(Smp *s, Buf b, size_t o, int len, int bits, int it215) {                         /* IT 2.14 / 2.15 sample compression */
    s->d = calloc((size_t)len + 4, sizeof(float)); if (!s->d) return; s->len = len; int done = 0, top = bits + 1, blk = bits == 16 ? 0x4000 : 0x8000;
    while (done < len && o + 2 < b.n) {
        size_t end = o + 2 + (size_t)l16(b, o), bit = (o + 2) * 8; int n = mini(blk, len - done), w = top, d1 = 0, d2 = 0;
        for (int i = 0; i < n && bit / 8 < end;) {
            uint32_t v = 0; for (int k = 0; k < w; k++, bit++) v |= (uint32_t)(u8(b, bit / 8) >> (bit & 7) & 1) << k;
            if (w < 7) { if (v == 1u << (w - 1)) { int x = 0, nb = bits == 16 ? 4 : 3; for (int k = 0; k < nb; k++, bit++) x |= (u8(b, bit / 8) >> (bit & 7) & 1) << k; x++; w = x < w ? x : x + 1; continue; } }
            else if (w < top) { int sub = bits == 16 ? 8 : 4; uint32_t bor = (uint32_t)(((1 << bits) - 1) >> (top - w)) - (uint32_t)sub; if (v > bor && v <= bor + (uint32_t)(2 * sub)) { int x = (int)(v - bor); w = x < w ? x : x + 1; continue; } }
            else { if (w > top) break; if (v & 1u << bits) { w = (int)(v & 255) + 1; continue; } }
            int x = w < bits ? (int)(v << (32 - w)) >> (32 - w) : bits == 16 ? (int16_t)v : (int8_t)v; d1 += x; if (bits == 16) d1 = (int16_t)d1; else d1 = (int8_t)d1; d2 += d1; if (bits == 16) d2 = (int16_t)d2; else d2 = (int8_t)d2;
            s->d[done + i++] = (it215 ? d2 : d1) / (bits == 16 ? 32768.0f : 128.0f);
        }
        done += n; o = end;
    }
}
static void itenv(Env *e, Buf b, size_t o) {
    int f = u8(b, o); e->on = f & 1; e->loop = f & 2 ? 1 : 0; e->hold = f & 4 ? 1 : 0; e->n = mini(u8(b, o + 1), 25); e->lps = u8(b, o + 2); e->lpe = u8(b, o + 3); e->sus = u8(b, o + 4); e->sus2 = u8(b, o + 5);
    for (int i = 0; i < e->n; i++) { e->y[i] = s8(b, o + 6 + 3 * (size_t)i); e->x[i] = l16(b, o + 7 + 3 * (size_t)i); }
    if (!e->n) e->on = 0;
    if (e->lpe >= e->n || e->lps > e->lpe) e->loop = 0;
    if (e->sus2 >= e->n || e->sus > e->sus2) e->hold = 0;
}
static int load_it(Mdl *m, Buf b) {
    m->type = IT; m->clock = 14317056.0; int no = l16(b, 0x20), ni = l16(b, 0x22), ns = l16(b, 0x24), np = l16(b, 0x26), cm = l16(b, 0x2A), fl = l16(b, 0x2C); m->useins = fl & 4; m->linear = fl & 8; m->oldfx = fl & 16; m->link = fl & 32; m->gvol = mini(u8(b, 0x30), 128); m->speed = maxi(u8(b, 0x32), 1); m->tempo = maxi(u8(b, 0x33), 32);
    size_t pi = 0xC0 + (size_t)no, ps = pi + 4 * (size_t)ni, pp = ps + 4 * (size_t)ns; m->ch = 1; m->npat = mini(np, 255); ni = mini(ni, 255); ns = mini(ns, 255);
    for (int pass = 0; pass < 2; pass++) for (int p = 0; p < m->npat; p++) {                            /* first count the channels, then read */
        size_t at = l32(b, pp + 4 * (size_t)p); int rows = at ? l16(b, at + 2) : 64; if (pass && !newpat(m, p, rows)) return 0; if (!at) continue; at += 8; int mask[64] = {0}; Cell last[64]; memset(last, 0, sizeof last); uint8_t lx[64][2] = {{0}};
        for (int r = 0; r < lim(rows, 1, 256) && at < b.n;) {
            int w = u8(b, at++); if (!w) { r++; continue; } int c = (w - 1) & 63; if (w & 128) mask[c] = u8(b, at++); int k = mask[c]; if (!pass) m->ch = maxi(m->ch, c + 1); Cell x, *e = pass ? &m->pat[p][r * m->ch + c] : &x;
            if (k & 1) { int n = u8(b, at++); last[c].note = (uint8_t)(n < 119 ? n + 1 : n == 255 ? NOFF : n == 254 ? NCUT : n < 120 ? 119 : NFADE); } if (k & 2) last[c].ins = (uint8_t)u8(b, at++);
            if (k & 4) { int v = u8(b, at++), z; last[c].vol = -1; last[c].vfx = NONE; if (v <= 64) last[c].vol = (int8_t)v; else if (v < 125) { z = v - 65; int g = z / 10, q = z % 10; static const uint8_t t[6] = {EX, EX, VSL, VSL, PDN, PUP}; last[c].vfx = t[g]; last[c].vpar = (uint8_t)(g == 0 ? 0xA0 | q : g == 1 ? 0xB0 | q : g == 2 ? q << 4 : g == 3 ? q : q * 4); if (!q) last[c].vfx = NONE; }
                else if (v >= 128 && v <= 192) { last[c].vfx = PAN; last[c].vpar = (uint8_t)mini((v - 128) * 4, 255); } else if (v >= 193 && v <= 202) { static const uint8_t g[10] = {0, 1, 4, 8, 16, 32, 64, 96, 128, 255}; last[c].vfx = TPO; last[c].vpar = g[v - 193]; } else if (v >= 203 && v <= 212) { last[c].vfx = VIB; last[c].vpar = (uint8_t)(v - 203); } }
            if (k & 8) { lx[c][0] = (uint8_t)u8(b, at); lx[c][1] = (uint8_t)u8(b, at + 1); at += 2; }
            if (k & 0x11) e->note = last[c].note; if (k & 0x22) e->ins = last[c].ins; if (k & 0x44) { e->vol = last[c].vol; e->vfx = last[c].vfx; e->vpar = last[c].vpar; } if (k & 0x88) { st3fx(e, lx[c][0], lx[c][1]); }
        }
    }
    for (int i = 0; i < no && i < 256; i++) { int o = u8(b, 0xC0 + i); if (o == 255) break; m->order[m->nord++] = o; }
    for (int i = 1; i <= ns; i++) {
        size_t o = l32(b, ps + 4 * (size_t)(i - 1)); Smp *s = &m->smp[i]; int f = u8(b, o + 0x12), cv = u8(b, o + 0x2E), bits = f & 2 ? 16 : 8, len = (int)fmin(l32(b, o + 0x30), 1e8); if (!is(b, o, "IMPS")) continue;
        if (f & 1) { if (f & 8) itpack(s, b, l32(b, o + 0x48), mini(len, (int)fmin((double)b.n * 16, 1e8)), bits, cv & 4); else load(s, b, l32(b, o + 0x48), len, bits, cv & 1, cv & 4); }
        s->gvol = mini(u8(b, o + 0x11), 64); s->vol = mini(u8(b, o + 0x13), 64); int dp = u8(b, o + 0x2F); s->pan = dp & 128 ? mini((dp & 127) * 4, 255) : -1; s->ls = (int)fmin(l32(b, o + 0x34), 1e8); s->le = (int)fmin(l32(b, o + 0x38), 1e8); s->loop = f & 16 ? f & 64 ? 2 : 1 : 0; s->c5 = fmax(l32(b, o + 0x3C), 1);
        s->sls = (int)fmin(l32(b, o + 0x40), 1e8); s->sle = (int)fmin(l32(b, o + 0x44), 1e8); s->sloop = f & 32 ? f & 128 ? 2 : 1 : 0; s->vs = u8(b, o + 0x4C); s->vd = u8(b, o + 0x4D); s->vr = u8(b, o + 0x4E); s->vt = u8(b, o + 0x4F); loops(s);
    }
    if (m->useins) for (int i = 1; i <= ni; i++) {
        size_t o = l32(b, pi + 4 * (size_t)(i - 1)); if (!is(b, o, "IMPI")) continue; Ins *x = m->ins[i] = calloc(1, sizeof(Ins)); if (!x) return 0; x->gvol = 128; x->dpan = -1; x->cut = 127;
        for (int k = 0; k < 120; k++) { x->note[k + 1] = (uint8_t)mini(u8(b, o + 0x40 + 2 * (size_t)k) + 1, 119); x->smp[k + 1] = (uint8_t)u8(b, o + 0x41 + 2 * (size_t)k); }
        if (cm >= 0x200) {
            x->nna = u8(b, o + 0x11); x->dct = u8(b, o + 0x12); x->dca = u8(b, o + 0x13); x->fade = l16(b, o + 0x14); x->pps = s8(b, o + 0x16); x->ppc = u8(b, o + 0x17) + 1; x->gvol = mini(u8(b, o + 0x18), 128); int dp = u8(b, o + 0x19); x->dpan = dp & 128 ? -1 : mini(dp * 4, 255);
            if (u8(b, o + 0x3A) & 128) x->cut = u8(b, o + 0x3A) & 127; if (u8(b, o + 0x3B) & 128) x->res = u8(b, o + 0x3B) & 127;
            itenv(&x->vol, b, o + 0x130); itenv(&x->pan, b, o + 0x182); itenv(&x->pit, b, o + 0x1D4); x->filt = u8(b, o + 0x1D4) & 128;
        } else {
            int f = u8(b, o + 0x11); x->fade = l16(b, o + 0x18) * 2; x->nna = u8(b, o + 0x1A); x->dct = u8(b, o + 0x1B) ? 1 : 0; Env *e = &x->vol; e->on = f & 1; e->loop = f & 2 ? 1 : 0; e->hold = f & 4 ? 1 : 0; e->lps = u8(b, o + 0x12); e->lpe = u8(b, o + 0x13); e->sus = u8(b, o + 0x14); e->sus2 = u8(b, o + 0x15);
            while (e->n < 25 && u8(b, o + 0x1F8 + 2 * (size_t)e->n) != 255) { e->x[e->n] = u8(b, o + 0x1F8 + 2 * (size_t)e->n); e->y[e->n] = u8(b, o + 0x1F9 + 2 * (size_t)e->n); e->n++; }
            if (!e->n) e->on = 0; if (e->lpe >= e->n || e->lps > e->lpe) e->loop = 0; if (e->sus2 >= e->n || e->sus > e->sus2) e->hold = 0;
        }
    }
    for (int c = 0; c < m->ch; c++) { int p = u8(b, 0x40 + c); m->cpan[c] = (p & 127) == 100 ? 128 : mini((p & 127) * 4, 255); m->cvol[c] = p & 128 ? 0 : mini(u8(b, 0x80 + c), 64); }
    return m->nord > 0;
}

/* ---------------------------------------------------------------- the player */
typedef struct {
    Mdl *m; Chan c[CHANS]; Voice pool[POOL]; int ord, row, tick, speed, tempo, gvol, jump, brk, pdelay, fine, loopTo; float *mix; int64_t at, cap; double carry; uint32_t rng;
} Play;
static double per_of(const Mdl *m, int note, double c5) { return m->linear ? 10000.0 - 64.0 * (note - MIDC) : 1712.0 * exp2((MIDC - note) / 12.0) * 8363.0 / c5; }
static double hz_of(const Mdl *m, double per, double c5) { return m->linear ? c5 * exp2((10000.0 - per) / 768.0) : per > 0 ? m->clock / per : 0; }
static double clampPer(const Mdl *m, double p) { return m->type == MOD && m->ch == 4 ? fmin(fmax(p, 4 * 113), 4 * 856) : m->linear ? fmin(fmax(p, 2000), 16000) : fmin(fmax(p, 64), 131072); }
static double osc(int w, int ph) { ph &= 63; switch (w & 3) { case 0: return sin(ph * M_PI / 32.0); case 1: return 1.0 - ph / 32.0; case 2: return ph < 32 ? 1.0 : -1.0; default: return sin(ph * ph * 12.9898); } }
static int env_at(const Env *e, EPos *p, int off, int *done) {                                      /* value now, then one tick on */
    int x = p->x, last = e->x[e->n - 1], y; *done = 0;
    if (x >= last) y = e->y[e->n - 1]; else { int i = 0; while (i < e->n - 1 && e->x[i + 1] <= x) i++; int dx = e->x[i + 1] - e->x[i]; y = dx > 0 ? e->y[i] + (e->y[i + 1] - e->y[i]) * (x - e->x[i]) / dx : e->y[i]; }
    int hold = e->hold && !off, n = x + 1;
    if (hold) { if (n > e->x[e->sus2]) n = e->x[e->sus]; if (e->sus == e->sus2 && x >= e->x[e->sus]) n = e->x[e->sus]; } else if (e->loop && n > e->x[e->lpe]) n = e->x[e->lps]; else if (x >= last) { n = last; *done = !e->loop; }
    p->x = n; return y;
}
static void push(Play *p, const Voice *v, int kill) {                                                  /* a voice that is no longer in the pattern */
    if (!v->on || !v->s) return;
    int best = 0; double q = 1e9;
    for (int i = 0; i < POOL; i++) { if (!p->pool[i].on) { best = i; break; } double z = p->pool[i].gl + p->pool[i].gr - (p->pool[i].kill ? 1.0 : 0.0); if (z < q) { q = z; best = i; } }
    p->pool[best] = *v; p->pool[best].bg = 1; if (kill) p->pool[best].kill = DUR;
}
static void strike(Play *p, Chan *c, int ci, int note, int ofs) {
    Mdl *m = p->m; const Ins *in = m->useins ? m->ins[c->ins] : 0; int sn = in ? in->smp[note] : m->useins ? 0 : c->ins, real = in ? in->note[note] : note;
    if (m->useins && !in) return;
    const Smp *s = &m->smp[sn]; if (!s->d || !s->len) { push(p, &c->v, 1); c->v.on = 0; return; }
    if (m->type == IT && m->useins) {
        for (int i = 0; i < POOL + 1; i++) { Voice *v = i < POOL ? &p->pool[i] : &c->v; if (!v->on || v->kill || v->chan != ci || !v->in || v->in != in) continue; int d = in->dct; if ((d == 1 && v->note == note) || (d == 2 && v->smp == sn) || d == 3) { if (in->dca == 0) v->kill = DUR; else if (in->dca == 1) v->off = 1; else v->fading = 1; } }
        int n = c->nna >= 0 ? c->nna : c->v.in ? c->v.in->nna : 0; if (n == 2) { c->v.off = 1; if (!c->v.in || !c->v.in->vol.on) c->v.fading = 1; if (c->v.in && c->v.in->vol.loop) c->v.fading = 1; } if (n == 3) c->v.fading = 1; push(p, &c->v, n == 0);
    } else push(p, &c->v, 1);
    Voice *v = &c->v; int cut = v->cut, res = v->res; memset(v, 0, sizeof *v); v->s = s; v->in = in; v->smp = sn; v->ins = c->ins; v->note = note; v->on = 1; v->chan = ci; v->dir = 1; v->fade = m->type == IT ? 1024 : 65536; v->per = per_of(m, real, s->c5); v->tgt = v->per; v->pos = ofs < s->len ? ofs : m->type == MOD || m->type == XM ? s->len : 0; v->cut = in && in->cut < 127 ? in->cut : m->type == IT && !in ? cut ? cut : 127 : 127; v->res = in ? in->res : res; if (v->pos >= s->len) v->on = s->loop;
    if (v->pos >= s->len && v->on) v->pos = s->ls;
    if (!(c->vw & 4)) c->vp = 0; if (!(c->tw & 4)) c->tp = 0; c->retrig = 0; c->tremor = 0; c->cutoff = v->cut; c->reso = v->res;
}
static int memo(Chan *c, int slot, int par) { if (par) c->mem[slot] = (uint8_t)par; return c->mem[slot]; }
static int slot_of(const Mdl *m, int fx) {                                                             /* which effects share a memory */
    if (m->type == S3M || m->type == STM) return fx == TPO ? 1 : fx == VIB || fx == FVB ? 2 : fx == OFS ? 3 : 0;
    if (m->type == IT) switch (fx) { case DSL: case VBV: case TPV: return 4; case PUP: case PDN: return 5; case TPO: return m->link ? 5 : 1; case FVB: return 2; default: break; }
    return 6 + fx % 32;
}
static void vslide(int *v, int par, int top) { int u = par >> 4, d = par & 15; *v = lim(*v + (u ? u : -d), 0, top); }
static void dslide(const Mdl *m, int *v, int par, int tick, int top) {                                 /* the Dxy of Scream and Impulse Tracker */
    int u = par >> 4, d = par & 15;
    if (d == 15 && u) { if (!tick) *v += u; } else if (u == 15 && d) { if (!tick) *v -= d; } else if (tick || m->fastvol) *v += d ? -d : u;
    *v = lim(*v, 0, top);
}
static void toneporta(Play *p, Chan *c, int par) { Voice *v = &c->v; if (!v->on || !par) return; double d = 4.0 * par; if (v->per < v->tgt) v->per = fmin(v->per + d, v->tgt); else v->per = fmax(v->per - d, v->tgt); (void)p; }
static void effect(Play *p, Chan *c, int ci, int fx, int par, int tick, int col) {
    Mdl *m = p->m; Voice *v = &c->v; int raw = par, st3 = m->type == S3M || m->type == STM || m->type == IT;
    if (fx == NONE) return;
    if (fx == SX) { par = memo(c, slot_of(m, SX), par); int a = par >> 4, y = par & 15; static const uint8_t t[16] = {0, 3, 5, 4, 7, 0, 0, 0, 8, 0, 0, 6, 12, 13, 14, 0};
        if (a == 6 && !tick) p->fine += y; if (a == 5) c->pw = y; if (a == 10 && !tick) c->ofs = y;
        if (a == 7 && !tick) { if (y < 3) { for (int i = 0; i < POOL; i++) if (p->pool[i].on && p->pool[i].chan == ci) { if (y == 0) p->pool[i].kill = DUR; else if (y == 1) p->pool[i].off = 1; else p->pool[i].fading = 1; } } else if (y < 7) c->nna = y - 3; }
        if (!t[a]) return; fx = EX; par = t[a] << 4 | y; }
    switch (fx) {
        case ARP: if (st3) par = memo(c, slot_of(m, ARP), par); if (tick) { int k = tick % 3; c->arp = k == 1 ? par >> 4 : k == 2 ? par & 15 : 0; } break;
        case PUP: case PDN: { par = m->type == MOD || (m->type == IT && col) ? par : memo(c, slot_of(m, fx), par); double s = fx == PUP ? -4.0 : 4.0; int e = par >> 4, y = par & 15; if (!v->on) break;
            if (st3 && !col && m->type != STM && e >= 14) { if (!tick) v->per += s * (e == 15 ? y : y * 0.25); } else if (tick) v->per += s * par; v->per = clampPer(m, v->per); if (v->per != v->per) v->on = 0; v->tgt = st3 ? v->tgt : v->tgt; break; }
        case TPO: par = memo(c, slot_of(m, TPO), par); if (tick) toneporta(p, c, par); break;
        case TPV: if (tick) toneporta(p, c, c->mem[slot_of(m, TPO)]); if (st3) dslide(m, &c->vol, memo(c, slot_of(m, DSL), raw), tick, 64); else if (tick) vslide(&c->vol, m->type == XM ? memo(c, slot_of(m, TPV), raw) : raw, 64); break;
        case VBV: case VIB: case FVB: { int s = slot_of(m, VIB); if (fx != VBV) { if (par >> 4) c->mem[s] = (uint8_t)((c->mem[s] & 15) | (par & 0xF0)); if (par & 15) c->mem[s] = (uint8_t)((c->mem[s] & 0xF0) | (par & 15)); } par = c->mem[s];
            if (tick || (m->type == IT && !m->oldfx)) { double d = osc(c->vw, c->vp) * (par & 15) * (fx == FVB ? 2.0 : m->type == IT && !m->oldfx ? 4.0 : 8.0); if (m->type == IT && fx == FVB && !m->oldfx) d *= 0.5; c->dper += d; c->vp += par >> 4; } else c->dper += osc(c->vw, c->vp) * (par & 15) * (m->type == MOD ? 0.0 : 8.0) * 0.0;
            if (fx == VBV) { if (st3) dslide(m, &c->vol, memo(c, slot_of(m, DSL), raw), tick, 64); else if (tick) vslide(&c->vol, m->type == XM ? memo(c, slot_of(m, VBV), raw) : raw, 64); } break; }
        case TRM: { int s = slot_of(m, TRM); if (par >> 4) c->mem[s] = (uint8_t)((c->mem[s] & 15) | (par & 0xF0)); if (par & 15) c->mem[s] = (uint8_t)((c->mem[s] & 0xF0) | (par & 15)); par = c->mem[s]; if (tick) { c->dvol += osc(c->tw, c->tp) * (par & 15) * (m->type == IT ? 2.0 : 4.0); c->tp += par >> 4; } break; }
        case PAN: if (!tick) c->pan = par; break;
        case OFS: break;                                                                                /* used when the note is struck */
        case VSL: if (!col && m->type == XM) par = memo(c, slot_of(m, VSL), par); if (tick) vslide(&c->vol, par, 64); break;
        case DSL: dslide(m, &c->vol, memo(c, slot_of(m, DSL), par), tick, 64); break;
        case JMP: if (!tick) { p->jump = par; if (p->brk < 0) p->brk = 0; } break;
        case VOL: if (!tick) c->vol = mini(par, 64); break;
        case BRK: if (!tick) p->brk = par; break;
        case SPD: if (!tick && par) p->speed = par; break;
        case TMP: if (par >= 32) { if (!tick) p->tempo = par; } else if (m->type == IT && tick) { par = memo(c, slot_of(m, TMP), par); p->tempo = lim(p->tempo + (par & 16 ? par & 15 : -(par & 15)), 32, 255); } break;
        case GVL: if (!tick) p->gvol = mini(par, 128); break;
        case GVS: par = memo(c, slot_of(m, GVS), par); if (m->type == XM) { if (tick) { int u = par >> 4, d = par & 15; p->gvol = lim(p->gvol + 2 * (u ? u : -d), 0, 128); } } else dslide(m, &p->gvol, par, tick, 128); break;
        case CVL: if (!tick && par <= 64) c->cvol = par; break;
        case CVS: dslide(m, &c->cvol, memo(c, slot_of(m, CVS), par), tick, 64); break;
        case KOF: if (tick == par) { v->off = 1; if (!v->in || !v->in->vol.on) c->vol = 0; } break;
        case ENV: if (!tick) { v->ev.x = par; v->ep.x = par; } break;
        case PSL: par = col ? par : memo(c, slot_of(m, PSL), par); if (m->type == XM) { if (tick) c->pan = lim(c->pan + (par >> 4 ? -(par >> 4) * (col ? 1 : -1) : (par & 15) * (col ? 1 : -1) ) * (col ? -1 : 1), 0, 255); } else { int z = 63 - c->pan / 4; dslide(m, &z, par, tick, 63); c->pan = lim((63 - z) * 4 + (c->pan & 3), 0, 255); } break;
        case RTG: par = memo(c, slot_of(m, RTG), par); if ((par & 15) && ++c->retrig > (par & 15) - (0) ) { c->retrig = 1; if (v->on && tick) { static const int8_t a[16] = {0, -1, -2, -4, -8, -16, 0, 0, 0, 1, 2, 4, 8, 16, 0, 0}; int k = par >> 4; Voice old = *v; push(p, &old, 1); v->pos = 0; v->dir = 1; c->vol = lim(k == 6 ? c->vol * 2 / 3 : k == 7 ? c->vol / 2 : k == 14 ? c->vol * 3 / 2 : k == 15 ? c->vol * 2 : c->vol + a[k], 0, 64); } } break;
        case TMR: { par = memo(c, slot_of(m, TMR), par); int on = (par >> 4) + 1, off = (par & 15) + 1; if (m->type == IT && !m->oldfx) { on = maxi(on - 1, 1); off = maxi(off - 1, 1); } c->tremOn = c->tremor % (on + off) < on ? 1 : -1; c->tremor++; break; }
        case PBR: { int s = slot_of(m, PBR); if (par >> 4) c->mem[s] = (uint8_t)((c->mem[s] & 15) | (par & 0xF0)); if (par & 15) c->mem[s] = (uint8_t)((c->mem[s] & 0xF0) | (par & 15)); par = c->mem[s]; c->dpan += osc(c->pw, c->pp / 4) * (par & 15) * 8.0; c->pp += par >> 4; break; }
        case FLT: if (!tick) { if (par < 128) c->cutoff = v->cut = par; else if (par < 144) c->reso = v->res = (par - 128) * 8; } break;
        case XF: if (!tick && v->on) { int s = 38 + ((par >> 4) == 2), y = memo(c, s, par & 15); if (par >> 4 == 1) v->per -= y; if (par >> 4 == 2) v->per += y; v->per = clampPer(m, v->per); } break;
        case EX: { int a = par >> 4, y = par & 15; switch (a) {
            case 1: case 2: if (!tick && v->on) { if (m->type == XM) y = memo(c, a == 1 ? 34 : 35, y); v->per = clampPer(m, v->per + (a == 1 ? -4.0 : 4.0) * y); } break;
            case 3: c->gliss = y; break; case 4: c->vw = y; break; case 7: c->tw = y; break;
            case 5: if (!tick && v->on && c->c.note && c->c.note < 120 && v->s) { if (st3) { static const int hz[16] = {7895, 7941, 7985, 8046, 8107, 8169, 8232, 8280, 8363, 8413, 8463, 8529, 8581, 8651, 8723, 8757}; v->per = per_of(m, c->c.note, hz[y]); } else { double ft = m->type == XM ? (y - 8) / 96.0 : (y > 7 ? y - 16 : y) / 96.0; if (m->linear) v->per -= ft * 768.0; else v->per = per_of(m, c->c.note, 8363.0 * exp2(ft)); } v->tgt = v->per; } break;
            case 6: if (!tick) { if (!y) c->loopRow = p->row; else { if (!c->loopN) c->loopN = y; else c->loopN--; if (c->loopN) p->loopTo = c->loopRow; else if (m->type != MOD) c->loopRow = p->row + 1; } } break;
            case 8: if (!tick) c->pan = y * 17; break;
            case 9: if (y && tick && tick % y == 0 && v->on) { Voice old = *v; push(p, &old, 1); v->pos = 0; v->dir = 1; } break;
            case 10: case 11: if (!tick) { if (m->type == XM && !col) y = memo(c, a == 10 ? 36 : 37, y); if (m->type == IT && col) y = memo(c, 36 + (a == 11), y); c->vol = lim(c->vol + (a == 10 ? y : -y), 0, 64); } break;
            case 12: if (tick == (st3 && !y ? 1 : y)) { if (st3 && v->on) { Voice old = *v; push(p, &old, 1); v->on = 0; } else c->vol = 0; } break;
            case 14: if (!tick && !p->pdelay) p->pdelay = -y; break; default: break; } break; }
        default: break;
    }
}
static int delayOf(const Mdl *m, const Cell *e) { (void)m; return (e->fx == EX || e->fx == SX) && e->par >> 4 == 13 ? e->par & 15 : 0; }
static void playcell(Play *p, Chan *c, int ci, void (*hit)(void *, int, int, int), void *hu) {
    Mdl *m = p->m; const Cell *e = &c->c; int n = e->note, porta = e->fx == TPO || e->fx == TPV || e->vfx == TPO; Voice *v = &c->v;
    if (e->ins) {
        int old = c->ins, ok = m->useins ? m->ins[e->ins] != 0 : m->smp[e->ins].len > 0; c->ins = e->ins; const Ins *in = m->useins ? m->ins[e->ins] : 0; int nn = n && n < 121 ? n : v->on ? v->note : MIDC, sn = m->useins ? in ? in->smp[nn] : 0 : e->ins; const Smp *s = &m->smp[sn];
        if (ok) { c->vol = s->vol; if (m->type == XM || m->type == IT) { if (in && in->dpan >= 0) c->pan = in->dpan; if (s->pan >= 0) c->pan = s->pan; } if (m->type == XM && v->on) { v->off = 0; v->fade = 65536; v->ev.x = v->ep.x = 0; v->avp = v->avs = 0; } }
        if (!n && old != e->ins && ok && m->type != XM && v->on) { if (m->type == IT) strike(p, c, ci, v->note, 0); else if (m->type == MOD && s->d) { v->s = s; v->smp = sn; v->ins = c->ins; if (v->pos >= s->len) v->pos = s->loop ? s->ls : 0; } }
    }
    if (n == NCUT) { if (v->on) { push(p, v, 1); v->on = 0; } }
    else if (n == NOFF) { v->off = 1; if (m->type == XM && (!v->in || !v->in->vol.on)) c->vol = 0; if (m->type == IT && (!v->in || !v->in->vol.on || v->in->vol.loop)) v->fading = 1; }
    else if (n == NFADE) v->fading = 1;
    else if (n && c->ins) {
        const Ins *in = m->useins ? m->ins[c->ins] : 0; int real = in ? in->note[n] : n;
        if (porta && v->on) { int sn = in ? in->smp[n] : c->ins; v->tgt = per_of(m, real, m->smp[sn].c5 > 0 ? v->s->c5 : 8363.0); v->note = n; if (m->type == IT && v->off) { v->off = 0; v->fading = 0; v->fade = 1024; } }
        else { int o = 0; if (e->fx == OFS) { int par = m->type == IT || m->type == S3M || m->type == XM || m->type == MOD ? memo(c, slot_of(m, OFS), e->par) : e->par; o = par * 256 + c->ofs * 65536; } strike(p, c, ci, n, o); }
        hit(hu, ci, n, c->ins);
    }
    if (e->vol >= 0) c->vol = e->vol;
}
static float herm(const float *d, int i, float f, int len) {
    float a = d[i > 0 ? i - 1 : 0], b = d[i], c = d[i + 1 < len ? i + 1 : i], e = d[i + 2 < len ? i + 2 : i + 1 < len ? i + 1 : i], m = 0.5f * (c - a), k = b - c + m + 0.5f * (e - b), q = m + k; return ((k * f - q) * f + 0.5f * (c - a)) * f + b;
}
static void voicemix(Play *p, Voice *v, int n, float gl, float gr) {
    const Smp *s = v->s; float *o = p->mix + p->at * 2; double inc = v->inc; int use2 = s->sloop && !v->off, loop = use2 ? s->sloop : s->loop, a = use2 ? s->sls : s->ls, z = loop ? use2 ? s->sle : s->le : s->len;
    int filt = v->cut < 127 || v->res > 0; float fa = 1, fb = 0, fc = 0;
    if (filt) { double fr = fmin(110.0 * exp2(0.25 + v->cut / 24.0), TR_RATE * 0.45), r = TR_RATE / (2 * M_PI * fr), dm = pow(10.0, -v->res * (24.0 / 128.0) / 20.0), d = dm * r + dm - 1.0, e = r * r; d = fmin(d, 2.0) < -0.99 ? -0.99 : d; double q = 1.0 + d + e; fa = (float)(1.0 / q); fb = (float)((d + e + e) / q); fc = (float)(-e / q); }
    for (int i = 0; i < n; i++) {
        if (v->pos >= z || (v->dir < 0 && v->pos < a)) {
            if (!loop) { v->on = 0; return; }
            if (loop == 2) { double w = z - a, q = fmod(v->pos - a, 2 * w); if (q < 0) q += 2 * w; if (v->dir < 0) q = -(v->pos - a); if (q >= w) { v->dir = -1; v->pos = z - (q - w) - 1e-6; } else { v->dir = 1; v->pos = a + q; } if (v->pos < a) v->pos = a; if (v->pos >= z) v->pos = z - 1e-6; } else { v->pos = a + fmod(v->pos - a, z - a); }
        }
        int k = (int)v->pos; float f = (float)(v->pos - k), x;
        if (loop == 1 && k + 2 >= z && k >= a) { const float *d = s->d; int w = z - a; float A = k > 0 ? d[k > a ? k - 1 : z - 1] : d[k], B = d[k], C = d[a + (k + 1 - a) % w], E = d[a + (k + 2 - a) % w], m = 0.5f * (C - A), q = B - C + m + 0.5f * (E - B), r = m + q; x = ((q * f - r) * f + m) * f + B; } else x = herm(s->d, k, f, s->len);
        if (filt) { x = x * fa + v->y1l * fb + v->y2l * fc; v->y2l = v->y1l; v->y1l = x; }
        float kf = 1.0f; if (v->kill) { kf = (float)v->kill / DUR; if (--v->kill == 0) { v->on = 0; return; } }
        v->gl += (gl - v->gl) * 0.012f; v->gr += (gr - v->gr) * 0.012f; o[2 * i] += x * v->gl * kf; o[2 * i + 1] += x * v->gr * kf; v->pos += inc * v->dir;
    }
}
static void tickvoice(Play *p, Voice *v, Chan *c, int n) {
    Mdl *m = p->m; const Ins *in = v->in; const Smp *s = v->s; double env = 64, pan = v->bg ? v->pan : c->pan, per = v->per; int done = 0, cv = v->bg ? v->cv : c->cvol, vol = v->bg ? v->vol : (int)lim((int)(c->vol + c->dvol), 0, 64);
    if (!v->bg) { v->vol = vol; v->pan = c->pan; v->cv = cv; if (c->tremOn < 0) vol = 0; per += c->dper; pan += c->dpan; }
    double c5 = s->c5, semis = v->bg ? 0 : c->arp;
    if (in) {
        if (in->vol.on) { env = env_at(&in->vol, &v->ev, v->off, &done); if (m->type == IT) { if (done) { if (env <= 0) v->kill = v->kill ? v->kill : DUR; else if (v->off) v->fading = 1; } if (v->off && in->vol.loop) v->fading = 1; } }
        if (in->pan.on) { int d2, y = env_at(&in->pan, &v->ep, v->off, &d2); if (m->type == XM) y = y * 2 - 64; else y *= 2; pan += y / 64.0 * (128.0 - fabs(pan - 128.0)); }
        if (in->pit.on) { int d2, y = env_at(&in->pit, &v->et, v->off, &d2); if (in->filt) v->cut = lim((y + 32) * 2 * c->cutoff / 127 , 0, 127); else semis += y * 0.5; }
        if ((m->type == XM ? v->off : v->fading) && in->fade) { v->fade -= m->type == XM ? 2 * in->fade : in->fade; if (v->fade <= 0) { v->fade = 0; v->on = 0; return; } }
        if (m->type == IT && in->pps) pan += (v->note - in->ppc) * in->pps / 2.0;
    }
    int vd = m->type == XM && in ? in->vd : s->vd, vs = m->type == XM && in ? in->vs : s->vs, vr = m->type == XM && in ? in->vr : s->vr, vt = m->type == XM && in ? in->vt : s->vt;
    if (vd) { double k = 1; if (m->type == XM) { if (vr) { if (!v->off) v->avs++; k = fmin((double)v->avs / vr, 1.0); } per += -sin(v->avp * M_PI / 128.0) * vd * k * (vt == 1 ? 0 : 1) * 1.0 + (vt == 1 ? ((v->avp & 255) < 128 ? 1 : -1) * vd * k : 0); v->avp += vs; } else { v->avs = mini(v->avs + vr, vd * 256); semis += osc(vt, v->avp / 4) * v->avs / 256.0 / 64.0; v->avp += vs; } }
    double hz = hz_of(m, per, c5) * exp2(semis / 12.0); if (c->gliss && !v->bg && (c->c.fx == TPO || c->c.fx == TPV)) { double q = 12.0 * log2(hz / c5); hz = c5 * exp2(floor(q + 0.5) / 12.0); }
    if (!(hz > 1.0) || hz > 4e6) { v->hz = 0; return; }
    v->hz = hz; v->inc = hz / TR_RATE; double g = vol / 64.0 * cv / 64.0 * s->gvol / 64.0 * (in ? in->gvol / 128.0 : 1.0) * p->gvol / 128.0 * env / 64.0 * v->fade / (m->type == IT ? 1024.0 : 65536.0); pan = fmin(fmax(pan, 0.0), 255.0) / 255.0; v->env = (float)g;
    voicemix(p, v, n, (float)(g * sqrt(1.0 - pan)), (float)(g * sqrt(pan)));
}

/* ---------------------------------------------------------------- recording */
typedef struct { Track *t; double now; int cap; int role[256]; } Rec;
static void hit(void *u, int ch, int note, int ins) {
    Rec *r = u; Track *t = r->t; if (ch >= TR_VOICES) return;
    if (t->events == r->cap) { int n = r->cap ? r->cap * 2 : 1024; float *q = realloc(t->ev, (size_t)n * 16); if (!q) return; t->ev = q; r->cap = n; }
    float *e = t->ev + 4 * t->events++; e[0] = (float)r->now; e[1] = (float)ch; e[2] = (float)note; e[3] = (float)ins + (float)r->role[ins & 255] / 256.0f;
}
static int alloc_track(Track *t, int voices) {
    int f = TR_MAXSEC * TR_FRAMES; t->voices = mini(voices, TR_VOICES);
    t->wave = calloc((size_t)f * t->voices, TR_WAVE); t->info = calloc((size_t)f * (1 + 2 * t->voices) + 2, 16); t->row = calloc((size_t)f + 2, sizeof(float)); return t->wave && t->info && t->row;
}
/* info: [0] = frames per second, frames, voices, events; [1] = rows, seconds, 0, 0. Each frame: (row, index of the first event still to come, level, tempo),
   then per voice (Hz, volume, instrument, seconds since its note), (seconds to its next note, that note, note now, notes so far). */
static float *frameat(Track *t, int f, int v) { return t->info + 4 * (2 + (size_t)f * (1 + 2 * t->voices) + (v < 0 ? 0 : 1 + 2 * v)); }
static void snap(const Voice *v, int8_t *w) {
    const Smp *s = v->s; int use2 = s->sloop && !v->off, loop = use2 ? s->sloop : s->loop, a = use2 ? s->sls : s->ls, n = (use2 ? s->sle : s->le) - a; double p0, st;
    if (loop && n <= 1024) { p0 = a; st = n / (double)TR_WAVE; } else { p0 = floor(v->pos); st = 4.0; }
    for (int i = 0; i < TR_WAVE; i++) { double q = p0 + st * i; int k = (int)q; if (loop && k >= a + n) k = a + (k - a) % n; float x = k < s->len ? s->d[k] : 0, y = k + 1 < s->len ? s->d[k + 1] : x; w[i] = (int8_t)lim((int)((x + (y - x) * (q - floor(q))) * 127), -127, 127); }
}
static void classify(const Mdl *m, int *role) {                                                      /* what an unknown instrument is for, by its sound */
    for (int i = 1; i < 256; i++) {
        const Smp *s = &m->smp[i]; if (m->useins) { const Ins *in = m->ins[i]; if (!in) continue; int k = in->smp[MIDC] ? in->smp[MIDC] : in->smp[49]; s = &m->smp[k]; } if (!s->d || s->len < 8) continue;
        int zc = 0, n = mini(s->len, 12000); double e = 0; for (int k = 1; k < n; k++) { zc += (s->d[k] >= 0) != (s->d[k - 1] >= 0); e += s->d[k] * s->d[k]; } double z = zc * 0.5 / n * s->c5;
        if (s->loop) role[i] = z < 180 ? TR_BASS : s->le - s->ls > 2048 ? TR_CHORD : TR_LEAD; else role[i] = z < 260 ? s->len / s->c5 < 0.9 ? TR_KICK : TR_BASS : z < 2300 ? s->len / s->c5 < 0.8 ? TR_SNARE : TR_CHORD : s->len / s->c5 < 0.18 ? TR_HAT : TR_OPEN; (void)e;
    }
}
static int finish(Track *t, float *mix, int64_t len, Rec *r) {
    t->len = len; t->seconds = len / (double)TR_RATE; t->pcm = malloc((size_t)(len + 2) * 4); if (!t->pcm) return 0;
    double e = 0, dc[2] = {0, 0}, lx[2] = {0, 0}; for (int64_t i = 0; i < len; i++) for (int k = 0; k < 2; k++) { double x = mix[2 * i + k]; dc[k] = 0.9990 * (dc[k] + x - lx[k]); lx[k] = x; mix[2 * i + k] = (float)dc[k]; e += dc[k] * dc[k]; }     /* 8 Hz high pass */
    double g = 0.215 / fmax(sqrt(e / fmax(2.0 * len, 1)), 1e-5);                                       /* one loudness for all, and a soft ceiling */
    for (int64_t i = 0; i < 2 * len; i++) { double x = mix[i] * g; x = fabs(x) < 0.7 ? x : copysign(0.7 + 0.28 * tanh((fabs(x) - 0.7) / 0.28), x); t->pcm[i] = (int16_t)lrint(x * 32000); }
    t->pcm[2 * len] = t->pcm[2 * len + 1] = t->pcm[2 * len + 2] = t->pcm[2 * len + 3] = 0;
    for (int v = 0; v < t->voices; v++) {
        int k = 0, last = -1, count = 0; for (int f = 0; f < t->frames; f++) {
            double now = f / (double)TR_FRAMES + 1e-4; while (k < t->events && (t->ev[4 * k + 1] != v || t->ev[4 * k] <= now)) { if (t->ev[4 * k + 1] == v) { last = k; count++; } k++; }
            float *a = frameat(t, f, v), *b = a + 4; a[2] = last < 0 ? 0 : floorf(t->ev[4 * last + 3]); a[3] = last < 0 ? 99.0f : (float)(now - t->ev[4 * last]); b[0] = k < t->events ? (float)(t->ev[4 * k] - now) : 99.0f; b[1] = k < t->events ? t->ev[4 * k + 2] : 0; b[2] = last < 0 ? 0 : t->ev[4 * last + 2]; b[3] = (float)count; }
    }
    int k = 0; for (int f = 0; f < t->frames; f++) { float *a = frameat(t, f, -1); while (k < t->events && t->ev[4 * k] <= f / (double)TR_FRAMES + 1e-4) k++; a[0] = t->row[f]; a[1] = (float)k; double q = 0; int64_t i0 = (int64_t)f * TR_RATE / TR_FRAMES, i1 = i0 + TR_RATE / TR_FRAMES; for (int64_t i = i0; i < i1 && i < len; i++) q += abs(t->pcm[2 * i]) + abs(t->pcm[2 * i + 1]); a[2] = (float)(q / 65536.0 / (TR_RATE / TR_FRAMES)); }
    float *h = t->info; h[0] = TR_FRAMES; h[1] = (float)t->frames; h[2] = (float)t->voices; h[3] = (float)t->events; h[4] = (float)t->rows; h[5] = (float)t->seconds; (void)r; return t->events > 0 && t->frames > 0;
}
static int run(Mdl *m, int roles, Track *t) {
    Play *p = calloc(1, sizeof *p); uint8_t (*seen)[32] = calloc(256, 32); int ok = 0; Rec r = {.t = t}; if (!p || !seen) goto out;
    p->cap = (int64_t)TR_MAXSEC * TR_RATE; if (!(p->mix = calloc((size_t)p->cap * 2 + 16, sizeof(float))) || !alloc_track(t, m->ch)) goto out;
    if (roles) for (int i = 0; i < TR_ROLES; i++) r.role[i] = i; if (roles) { for (int i = 7; i < 32; i++) r.role[i] = i < 9 ? TR_CHORD : TR_LEAD; } else classify(m, r.role);
    p->m = m; p->speed = m->speed; p->tempo = m->tempo; p->gvol = m->gvol; p->jump = p->brk = p->loopTo = -1; for (int c = 0; c < m->ch; c++) { p->c[c].pan = m->cpan[c]; p->c[c].cvol = m->type == IT ? m->cvol[c] : 64; p->c[c].nna = -1; p->c[c].v.cut = 127; }
    int frame = 0; double rows = 0; int64_t rowAt = 0;
    for (;;) {
        while (p->ord < m->nord && (m->order[p->ord] >= m->npat || !m->pat[m->order[p->ord]])) p->ord++;
        if (p->ord >= m->nord) break;
        int pn = m->order[p->ord]; if (p->row >= m->rows[pn]) p->row = 0;
        int looping = 0; for (int c = 0; c < m->ch; c++) looping |= p->c[c].loopN; if (seen[p->ord][p->row >> 3] >> (p->row & 7) & 1 && !looping) break; seen[p->ord][p->row >> 3] |= (uint8_t)(1 << (p->row & 7));
        p->jump = p->brk = p->loopTo = -1; p->pdelay = 0; p->fine = 0; rowAt = p->at; int reps = 1, stop = 0;
        for (int rep = 0; rep < reps && !stop; rep++) for (p->tick = 0; p->tick < p->speed + p->fine; p->tick++) {
            r.now = p->at / (double)TR_RATE;
            for (int c = 0; c < m->ch; c++) {
                Chan *x = &p->c[c]; x->dper = x->dvol = x->dpan = 0; x->arp = 0; x->tremOn = 0;
                if (!p->tick && !rep) x->c = m->pat[pn][p->row * m->ch + c];
                int dl = delayOf(m, &x->c); if (p->tick == dl && !rep) playcell(p, x, c, hit, &r);
                int tk = p->tick + (rep ? 1000 * p->speed : 0); (void)tk; effect(p, x, c, x->c.vfx, x->c.vpar, rep && !p->tick ? p->speed : p->tick, 1); effect(p, x, c, x->c.fx, x->c.par, rep && !p->tick ? p->speed : p->tick, 0);
            }
            if (!p->tick && !rep && p->pdelay < 0) reps = 1 - p->pdelay;
            double want = 2.5 * TR_RATE / p->tempo + p->carry; int n = (int)want; p->carry = want - n; if (p->at + n > p->cap) { stop = 2; break; }
            for (int c = 0; c < m->ch; c++) if (p->c[c].v.on && p->c[c].v.s) tickvoice(p, &p->c[c].v, &p->c[c], n);
            for (int i = 0; i < POOL; i++) if (p->pool[i].on) tickvoice(p, &p->pool[i], &p->c[p->pool[i].chan], n);
            double rowlen = reps * (p->speed + p->fine);
            while (frame < TR_MAXSEC * TR_FRAMES && (int64_t)frame * TR_RATE / TR_FRAMES < p->at + n) {
                double in = ((double)((int64_t)frame * TR_RATE / TR_FRAMES) - (double)p->at) / n; t->row[frame] = (float)(rows + (rep * (p->speed + p->fine) + p->tick + fmax(in, 0)) / rowlen); frameat(t, frame, -1)[3] = (float)p->tempo;
                for (int c = 0; c < t->voices; c++) { Voice *v = &p->c[c].v; float *f = frameat(t, frame, c); if (v->on && v->s && v->hz > 0) { int note = v->note; double base = m->useins && v->in ? v->s->c5 * 0 + v->hz : v->hz; (void)note; f[0] = (float)(261.63 * base / v->s->c5); f[1] = fminf(v->env, 1.0f); snap(v, t->wave + ((size_t)frame * t->voices + c) * TR_WAVE); } }
                frame++;
            }
            p->at += n;
        }
        if (stop) break;
        rows += 1; (void)rowAt;
        if (p->loopTo >= 0) p->row = p->loopTo; else if (p->jump >= 0 || p->brk >= 0) { p->ord = p->jump >= 0 ? p->jump : p->ord + 1; p->row = maxi(p->brk, 0); for (int c = 0; c < m->ch; c++) p->c[c].loopRow = 0; } else if (++p->row >= m->rows[pn]) { p->row = 0; p->ord++; for (int c = 0; c < m->ch; c++) p->c[c].loopRow = 0; }
    }
    t->frames = (int)(p->at * TR_FRAMES / TR_RATE); t->row[t->frames] = (float)rows; t->rows = (int)rows; ok = finish(t, p->mix, p->at, &r);
out: if (p) free(p->mix); free(p); free(seen); return ok;
}
static int run_hvl(Buf b, int roles, Track *t) {
    static int once; if (!once) { hvl_InitReplayer(); once = 1; }
    struct hvl_tune *h = hvl_ParseTune(b.d, (uint32)b.n, TR_RATE, 2); if (!h) return 0;
    snprintf(t->format, sizeof t->format, "%s", b.d[0] == 'H' ? "HivelyTracker" : b.d[3] == 0 ? "THX" : "AHX"); snprintf(t->title, sizeof t->title, "%.31s", h->ht_Name);
    int per = TR_RATE / 50 / h->ht_SpeedMultiplier, ok = 0, frame = 0, mult = h->ht_SpeedMultiplier; int64_t at = 0, cap = (int64_t)TR_MAXSEC * TR_RATE; float *mix = calloc((size_t)cap * 2 + 16, sizeof(float)); int16_t *tmp = malloc((size_t)per * 4); Rec r = {.t = t}; double rows = 0; int lastRow = -1, lastPos = -1;
    for (int i = 0; i < 256; i++) r.role[i] = !roles ? 0 : i <= TR_BASS ? i : i < 9 ? TR_CHORD : TR_LEAD;
    if (!roles) for (int i = 1; i <= h->ht_InstrumentNr; i++) { const struct hvl_instrument *x = &h->ht_Instruments[i]; int noise = 0, fix = 0; for (int k = 0; k < x->ins_PList.pls_Length; k++) { noise += x->ins_PList.pls_Entries[k].ple_Waveform == 4; fix += x->ins_PList.pls_Entries[k].ple_Fixed; } r.role[i] = noise && fix > 1 ? noise * 2 > x->ins_PList.pls_Length ? TR_SNARE : TR_KICK : noise ? TR_HAT : x->ins_WaveLength >= 4 ? TR_BASS : TR_LEAD; }
    if (mix && tmp && alloc_track(t, h->ht_Channels) && hvl_InitSubsong(h, 0)) {
        while (!h->ht_SongEndReached && at + per <= cap && frame < TR_MAXSEC * TR_FRAMES) {
            int step = h->ht_StepWaitFrames == 0; hvl_play_irq(h); if (h->ht_SongEndReached && at) break;
            int pos = h->ht_PosNr, nr = h->ht_NoteNr; if (step) { if (lastRow >= 0) rows += 1; lastRow = nr; lastPos = pos; r.now = at / (double)TR_RATE; for (int v = 0; v < h->ht_Channels; v++) { const struct hvl_step *s = &h->ht_Tracks[h->ht_Positions[pos].pos_Track[v]][nr]; int ins = s->stp_Instrument, nt = s->stp_Note; if (nt && ins) hit(&r, v, lim(nt + h->ht_Positions[pos].pos_Transpose[v] + 24, 1, 119), ins); } }
            hvl_mixchunk(h, (uint32)per, (int8 *)tmp, (int8 *)(tmp + 1), 4); for (int i = 0; i < per * 2; i++) mix[at * 2 + i] = tmp[i] / 32768.0f;
            int sp = maxi(h->ht_Tempo, 1);
            while ((int64_t)frame * TR_RATE / TR_FRAMES < at + per) { t->row[frame] = (float)(rows + 1.0 - (h->ht_StepWaitFrames + 1.0) / sp); if (t->row[frame] < rows) t->row[frame] = (float)rows; frameat(t, frame, -1)[3] = 750.0f * mult / sp;
                for (int v = 0; v < t->voices; v++) { const struct hvl_voice *c = &h->ht_Voices[v]; const int8 *s = c->vc_MixSource ? c->vc_MixSource : c->vc_VoiceBuffer; int len = 4 << mini(c->vc_WaveLength, 5), noise = c->vc_Waveform == 3, raw[TR_WAVE]; int8_t *w = t->wave + ((size_t)frame * t->voices + v) * TR_WAVE; for (int j = 0; j < TR_WAVE; j++) raw[j] = s[noise ? j * 2 : j * len / TR_WAVE]; for (int j = 0; j < TR_WAVE; j++) { int a = 0; for (int d = -3; d <= 3; d++) a += raw[(j + d + TR_WAVE) % TR_WAVE] * (4 - abs(d)); w[j] = (int8_t)(a / 16); }
                    float *f = frameat(t, frame, v); f[0] = c->vc_VoicePeriod > 0 ? (float)(AMIGA_PAULA_PAL_CLK / (double)c->vc_VoicePeriod / len) : 0; f[1] = c->vc_VoiceVolume / 64.0f; }
                frame++; }
            at += per;
        }
        (void)lastPos; rows = floor(rows + 1.0); t->frames = (int)(at * TR_FRAMES / TR_RATE); t->row[t->frames] = (float)rows; t->rows = (int)rows; ok = finish(t, mix, at, &r);
    }
    free(tmp); free(mix); hvl_FreeTune(h); return ok;
}
/* PSID: the tune's own 6510 code runs once a frame, the SID runs every cycle. What the player leaves in zero page says which
   instrument it struck: $e0.. note, $f3 wrapped, $f4/$f5 rows, $f6.. strikes, $f9.. instrument (tools/sidplayer.asm). */
static int run_sid(Buf b, Track *t) {
    if (b.n < 0x7E) return 0;
    unsigned off = (unsigned)(b.d[6] << 8 | b.d[7]), load = (unsigned)(b.d[8] << 8 | b.d[9]), init = (unsigned)(b.d[10] << 8 | b.d[11]), play = (unsigned)(b.d[12] << 8 | b.d[13]);
    if (off + 2 >= b.n) return 0; if (!load) { load = (unsigned)(b.d[off] | b.d[off + 1] << 8); off += 2; } if (load + (b.n - off) > 0xD000 || !play) return 0;
    C64 *c = calloc(1, sizeof *c); int64_t cap = (int64_t)TR_MAXSEC * TR_RATE; float *mix = calloc((size_t)cap * 2 + 16, sizeof(float)); int ok = 0; Rec r = {.t = t};
    if (!c || !mix || !alloc_track(t, 3)) goto out;
    memcpy(c->m + load, b.d + off, b.n - off); if (!c64call(c, (uint16_t)init)) goto out;
    strcpy(t->format, "PSID, 6581"); snprintf(t->title, sizeof t->title, "%.31s", (const char *)b.d + 0x16);
    for (int i = 0; i < 256; i++) r.role[i] = i <= TR_BASS ? i : i < 9 ? TR_CHORD : TR_LEAD;
    Sid sid; sidReset(&sid); const uint8_t *reg = c->m + 0xD400; uint8_t struck[3] = {0};
    int64_t at = 0; int frame = 0, group = 0; float dsum = 0, fsum = 0, acc = 0; int an = 0; uint32_t phase = 0;
    while (!c->m[0xF3] && at < cap - 2 * TR_RATE / 50 && frame < TR_MAXSEC * TR_FRAMES - 4) {
        if (!c64call(c, (uint16_t)play)) goto out;
        if (c->m[0xF3]) break;
        r.now = at / (double)TR_RATE;
        for (int v = 0; v < 3; v++) if (c->m[0xF6 + v] != struck[v]) { struck[v] = c->m[0xF6 + v]; hit(&r, v, lim(c->m[0xE0 + v] + 11, 1, 119), c->m[0xF9 + v]); }
        for (int k = 0; k < 19656; k++) {                                                       /* one PAL frame */
            float d, f; sidCycle(&sid, reg, &d, &f); dsum += d; fsum += f;
            if (++group == 4) {                                                                 /* filter at 246 kHz, then down to 48 */
                float y = (dsum * 0.25f + sidFilter(&sid, reg, fsum * 0.25f, 4)) * (reg[0x18] & 15) / 15.0f; dsum = fsum = 0; group = 0; acc += y; an++;
                phase += 4 * TR_RATE; if (phase >= 985248) { phase -= 985248; if (at < cap) { mix[2 * at] = mix[2 * at + 1] = acc / an; at++; } acc = 0; an = 0; }
            }
        }
        int rows = c->m[0xF4] | c->m[0xF5] << 8;
        while ((int64_t)frame * TR_RATE / TR_FRAMES < at) {
            t->row[frame] = (float)rows;
            for (int v = 0; v < 3; v++) {
                const uint8_t *q = reg + 7 * v; float *f = frameat(t, frame, v); int8_t *w = t->wave + ((size_t)frame * 3 + v) * TR_WAVE;
                f[0] = (float)((q[0] | q[1] << 8) * 985248.0 / 16777216.0); f[1] = sid.v[v].env / 255.0f;
                uint32_t l = sid.v[v].lfsr;
                for (int j = 0; j < TR_WAVE; j++) { if (q[4] & 0x80) l = ((l << 1) | (((l >> 22) ^ (l >> 17)) & 1)) & 0x7FFFFF; w[j] = (int8_t)(((int)sidWave(q, (uint32_t)j << 18, sid.v[(v + 2) % 3].acc, l) - 0x800) / 17); }
            }
            frame++;
        }
    }
    t->frames = (int)(at * TR_FRAMES / TR_RATE); t->rows = c->m[0xF4] | c->m[0xF5] << 8; t->row[t->frames] = (float)t->rows;
    if (t->frames > 1 && t->rows > 0) {                                              /* rows with their fraction, and the tempo they make */
        for (int f = 0, first = 0; f <= t->frames; f++) if (f == t->frames || t->row[f] != t->row[first]) { float a = t->row[first], z = t->row[f]; for (int i = first; i < f; i++) t->row[i] = a + (z - a) * (float)(i - first) / (float)(f - first); first = f; }
        for (int f = 0; f < t->frames; f++) frameat(t, f, -1)[3] = (float)(t->rows / (at / (double)TR_RATE) * 15.0);
    }
    ok = finish(t, mix, at, &r);
out: free(c); free(mix); return ok;
}
void tr_free(Track *t) { free(t->pcm); free(t->wave); free(t->info); free(t->ev); free(t->row); memset(t, 0, sizeof *t); }
int tr_render(const uint8_t *data, size_t size, int roles, Track *t) {
    Buf b = {data, size}; memset(t, 0, sizeof *t); int ok = 0;
    if (size < 64) return 0;
    if (is(b, 0, "PSID")) ok = run_sid(b, t);
    else if ((is(b, 0, "THX") && data[3] < 3) || (is(b, 0, "HVL") && data[3] < 2)) ok = run_hvl(b, roles, t);
    else {
        Mdl *m = calloc(1, sizeof *m); if (!m) return 0; for (int i = 0; i < CHANS; i++) { m->cvol[i] = 64; m->cpan[i] = 128; }
        if (is(b, 0, "Extended Module: ")) { ok = load_xm(m, b); strcpy(t->format, "FastTracker 2 XM"); name(t->title, b, 17, 20); }
        else if (is(b, 0, "IMPM")) { ok = load_it(m, b); strcpy(t->format, "Impulse Tracker IT"); name(t->title, b, 4, 26); }
        else if (is(b, 0x2C, "SCRM")) { ok = load_s3m(m, b); strcpy(t->format, "Scream Tracker 3 S3M"); name(t->title, b, 0, 28); }
        else if (u8(b, 28) == 0x1A && u8(b, 29) == 2 && (is(b, 20, "!Scream!") || is(b, 20, "BMOD2STM") || is(b, 20, "WUZAMOD!"))) { ok = load_stm(m, b); strcpy(t->format, "Scream Tracker 2 STM"); name(t->title, b, 0, 20); }
        else { ok = load_mod(m, b, t->format, 31); if (!ok && plausible15(b)) ok = load_mod(m, b, t->format, 15); name(t->title, b, 0, 20); }
        if (ok) ok = run(m, roles, t);
        for (int i = 0; i < 256; i++) { free(m->pat[i]); free(m->ins[i]); free(m->smp[i].d); } free(m);
    }
    if (!ok) tr_free(t);
    return ok;
}
int tr_file(const char *path, int roles, Track *t) {
    memset(t, 0, sizeof *t); FILE *f = fopen(path, "rb"); if (!f) return 0;
    fseek(f, 0, SEEK_END); long n = ftell(f); rewind(f); uint8_t *d = n > 0 && n < 1 << 28 ? calloc((size_t)n + 256, 1) : 0; int ok = d && fread(d, 1, (size_t)n, f) == (size_t)n; fclose(f);
    if (ok) ok = tr_render(d, (size_t)n, roles, t); free(d); return ok;
}
double tr_rows(const Track *t, double s) { double x = fmin(fmax(s * TR_FRAMES, 0), t->frames); int i = (int)x; if (i >= t->frames) return t->row[t->frames]; return t->row[i] + (t->row[i + 1] - t->row[i]) * (x - i); }
double tr_since(const Track *t, double s, int role, int *note) {
    int lo = 0, hi = t->events; while (lo < hi) { int k = (lo + hi) / 2; if (t->ev[4 * k] <= s + 1e-5) lo = k + 1; else hi = k; }
    for (int i = lo - 1; i >= 0 && s - t->ev[4 * i] < 12.0; i--) { float x = t->ev[4 * i + 3]; if ((int)lrintf((x - floorf(x)) * 256) == role) { if (note) *note = (int)t->ev[4 * i + 2]; return fmax(s - t->ev[4 * i], 0.0); } }
    return 1e9;
}
