/* Writes the music as files other programs can open: MIDI for every scene, and an XM module for every scene the synth plays.
   Notes come from the same tables the show plays from; the instruments of an XM are recorded from the same synth, one part at a time.
   usage: export-scores OUTDIR names.txt [first last] */
#define HX_TUNE_CONST
#include "../Sources/Synth.c"
#include <ctype.h>
#include <stdio.h>
#include <stdlib.h>

enum { P_KICK, P_SNARE, P_HAT, P_OPEN, P_PERC, P_BASS, P_ARP, P_LEAD, P_ECHO, P_PAD, P_ROLL, PARTS };
static const char *const kPart[PARTS] = {"kick", "snare", "hat", "open hat", "percussion", "bass", "arpeggio", "lead", "lead echo", "pad", "noise roll"};
typedef struct { int step, dur, part, midi, chord; float vel; } Ev;                        /* step and dur in sixteenths; midi -1 = stop */
typedef struct { Ev *e; int n, cap; } List;
static void put(List *l, Ev e) { if (l->n == l->cap) l->e = realloc(l->e, sizeof(Ev) * (size_t)(l->cap = l->cap ? l->cap * 2 : 1024)); l->e[l->n++] = e; }
static const int kOrder[8] = {0, 2, 1, 3, 2, 1, 3, 2};

static void score(int k, List *l) {
    const Tune *s = &T[k]; int spb = s->beats * 4, steps = s->bars * spb;
    for (int i = 0; i < steps; i++) {
        int bar = i / spb, st = i % spb, brk = in_break(s, i * 0.25); const int *ch = s->prog[(bar / s->chordBars) & 3], *iv = kChord[ch[1]], root = s->key + ch[0], ci = (bar / s->chordBars) & 3;
        for (int d = 0; d < NDRUM; d++) if (s->drum[d] && i >= s->enter[d] * spb && !brk && (phrase_mask(s, s->drum[d], d, bar) >> st) & 1u) put(l, (Ev){i, 1, d, 0, 0, d == HAT ? (i & 3) == 0 ? 1.0f : (i & 3) == 2 ? 0.8f : 0.5f : 1.0f});
        if (i >= steps - 8) { float r = 1.0f - (float)(steps - i) / 8.0f + 0.06f; put(l, (Ev){i, 1, P_ROLL, 0, 0, r * r}); }
        int bn = s->bassPat[st]; if (i >= s->enter[5] * spb && !brk) {
            if (bn > R || (bn == H && i == s->enter[5] * spb)) { int n; if (bass_note(s, i * 0.25, &n) < 1e8) { int d = 1; while (i + d < steps - 8 && s->bassPat[(i + d) % spb] == H) d++; put(l, (Ev){i, d, P_BASS, 33 + root + n, ci, 1}); } }
            else if (bn == H && st == 0 && bar % s->chordBars == 0) { int n; if (bass_note(s, i * 0.25, &n) < 1e8) { int d = 1; while (i + d < steps - 8 && s->bassPat[(i + d) % spb] == H) d++; put(l, (Ev){i, d, P_BASS, 33 + root + n, ci, 1}); } }   /* held over a change of chord: the synth follows it */
        }
        if (s->arp && i >= s->enter[6] * spb && !brk && (s->arpMask >> st) & 1u) { int chord = s->arp == A_CHIP || s->arp == A_STAB; put(l, (Ev){i, 2, P_ARP, 33 + root + s->arpOct + (chord ? 0 : iv[kOrder[i & 7]] + ((i >> 3) & 1 ? 12 : 0)), ci, 1}); }
        if (!(i & 1) && s->lead != L_NONE && i >= s->enter[7] * spb && i * 0.25 < s->bars * s->beats - 0.5) { int j = i / 2, n = s->leadPat[j % s->leadLen], first = s->enter[7] * s->beats * 2;
            if (n == H && j == first) lead_note(s, i * 0.25, &n);
            if (n > R) { int d = 1; while ((i + 2 * d) * 0.25 < s->bars * s->beats - 0.5 && s->leadPat[(j + d) % s->leadLen] == H) d++; put(l, (Ev){i, 2 * d, P_LEAD, 57 + s->key + n, ci, 1}); int e = (int)lrint(s->echoBeats * 4); if (e > 0 && i + e < steps && s->wet > 0) put(l, (Ev){i + e, 2 * d, P_ECHO, 57 + s->key + n, ci, 1}); } }
        if (s->pad > 0 && st == 0 && bar % s->chordBars == 0) put(l, (Ev){i, spb * (bar + s->chordBars > s->bars ? s->bars - bar : s->chordBars), P_PAD, 45 + root, ci, 1});
    }
}

/* ---------------------------------------------------------------- recording one part of the synth */
enum { FS = 24000 };
typedef struct { float *d; int n, loop, midi; float peak; } Rec;
static Rec record(int k, int part, int semi, const int *chord, double sec) {               /* one note, dry, from the middle of the song */
    Tune keep = T[k], *s = &T[k]; int bar = s->bars / 2 & ~7; double b0;
    if (bar + 4 >= s->bars || bar == s->bars - 5) bar = 0;
    for (int d = 0; d < NDRUM; d++) { s->enter[d] = 0; if (d != part) s->drum[d] = 0; else s->drum[d] = 1; }
    s->enter[5] = s->enter[6] = s->enter[7] = 0; s->verb = 0; s->wet = 0; s->key = 0; if (part != P_BASS) { s->bassLv = 0; for (int i = 0; i < 32; i++) s->bassPat[i] = R; }      /* its sub oscillator ignores the level */
    if (part != P_ARP) s->arp = 0; if (part != P_LEAD) s->lead = L_NONE; if (part != P_PAD) s->pad = 0;
    for (int i = 0; i < 4; i++) { s->prog[i][0] = 0; s->prog[i][1] = chord ? chord[1] : MAJ; }
    if (part == P_BASS) { for (int i = 0; i < 32; i++) s->bassPat[i] = H; s->bassPat[0] = semi; }
    if (part == P_ARP) { s->arpMask = 1; s->key = semi - s->arpOct; }
    if (part == P_LEAD) { s->leadLen = 64; for (int i = 0; i < 64; i++) s->leadPat[i] = H; s->key = semi - 24; bar = s->bars / 4 > 0 ? s->bars / 4 : 1; s->leadPat[bar * s->beats * 2 % 64] = 0; }      /* a quarter in: its overtone at half strength */
    if (part == P_PAD) { s->key = semi - 12; s->chordBars = s->bars; bar = 0; }
    b0 = bar * s->beats; if (part == P_ROLL) b0 = s->bars * s->beats - 0.25;
    double spb = 60.0 / s->bpm, start = hx_scene_start(k), end = start + s->bars * s->beats * spb; int n = (int)(sec * 48000) + 64, pre = part == P_PAD ? (int)(5.6 * 48000) : 0;                                    /* the pad filter is at its mean there */
    float *l = calloc((size_t)(n > pre ? n : pre) + 128, 4), *r = calloc((size_t)(n > pre ? n : pre) + 128, 4); Rec q = {0};
    if (start + b0 * spb + sec > end - 0.001) n = (int)((end - start - b0 * spb) * 48000) - 8;
    memset(&S, 0, sizeof S); S.rng = 0x1234567u + (uint32_t)k; S.trim = kTrim[k]; S.gain = 0.85f; S.bassHz = (float)hz(semi); S.leadHz = (float)hz(semi);
    atomic_store(&g_seek, (int64_t)-1); atomic_store(&g_pos, (int64_t)ceil((start + b0 * spb) * SR) + 1);
    if (pre) hx_render(pre, l, r);
    hx_render(n, l, r); T[k] = keep;
    q.n = n / 2; q.d = calloc((size_t)q.n + 8, 4);
    for (int i = 0; i < q.n; i++) { double a = 0, w = 0; for (int j = -23; j <= 23; j++) { int z = 2 * i + j; double c = j ? sin(M_PI * j * 0.48) / (M_PI * j) : 0.48, h = c * (0.5 + 0.5 * cos(M_PI * j / 24.0)); w += h; if (z >= 0 && z < n) a += h * 0.5 * (l[z] + r[z]); } q.d[i] = (float)(a / w); }
    free(l); free(r); q.midi = 33 + semi;
    if (part == P_PAD) { int x = FS / 5, m = q.n - x; if (m > 2 * x) { for (int i = 0; i < x; i++) { float f = (float)i / x; q.d[i] = q.d[i] * sqrtf(f) + q.d[m + i] * sqrtf(1 - f); } q.n = m; q.loop = 1; } }
    for (int i = 0; i < q.n; i++) q.peak = fmaxf(q.peak, fabsf(q.d[i]));
    if (!q.loop) { int e = q.n; while (e > 200 && fabsf(q.d[e - 1]) < q.peak * 0.006f) e--; q.n = e; for (int i = 0; i < 240 && i < q.n; i++) q.d[q.n - 1 - i] *= i / 240.0f; }
    return q;
}

/* ---------------------------------------------------------------- XM */
typedef struct { uint8_t *d; size_t n, cap; } Out;
static void w8(Out *o, int v) { if (o->n == o->cap) o->d = realloc(o->d, o->cap = o->cap ? o->cap * 2 : 65536); o->d[o->n++] = (uint8_t)v; }
static void w16(Out *o, int v) { w8(o, v); w8(o, v >> 8); }
static void w32(Out *o, uint32_t v) { w16(o, (int)(v & 65535)); w16(o, (int)(v >> 16)); }
static void ws(Out *o, const char *s, int n) { for (int i = 0; i < n; i++) w8(o, *s ? *s++ : 0); }
static void wa(Out *o, const Out *b) { for (size_t i = 0; i < b->n; i++) w8(o, b->d[i]); }
static int save(const char *path, Out *o) { FILE *f = fopen(path, "wb"); if (!f) return 0; int ok = fwrite(o->d, 1, o->n, f) == o->n; ok &= !fclose(f); free(o->d); return ok; }
typedef struct { Rec s[16]; int ns, lo[16], hi[16], used; float gain; } Inst;             /* a sample per zone or per chord */

static int xm(int k, const char *path, const char *title) {
    List l = {0}; score(k, &l); Tune *s = &T[k]; int spb = s->beats * 4; double step = 15.0 / s->bpm; if (s->bpm != floor(s->bpm) || s->bpm > 255 || s->bpm < 32) return 0;
    static Inst in[PARTS]; memset(in, 0, sizeof in); int lo[PARTS], hi[PARTS], hold[PARTS] = {0}, base = 0;
    for (int p = 0; p < PARTS; p++) lo[p] = 999, hi[p] = -1;
    for (int i = 0; i < l.n; i++) { Ev e = l.e[i]; in[e.part].used = 1; if (e.midi < lo[e.part]) lo[e.part] = e.midi; if (e.midi > hi[e.part]) hi[e.part] = e.midi; if (e.dur > hold[e.part]) hold[e.part] = e.dur; }
    static const double len[5] = {1.0, 0.6, 0.2, 0.4, 0.5};
    for (int p = 0; p < 5; p++) if (in[p].used) { in[p].s[0] = record(k, p, 0, 0, fmin(len[p], s->beats * 60.0 / s->bpm * 0.98)); in[p].ns = 1; }
    if (in[P_ROLL].used) { in[P_ROLL].s[0] = record(k, P_ROLL, 0, 0, step * 0.95); in[P_ROLL].ns = 1; }
    for (int p = P_BASS; p <= P_LEAD; p++) if (in[p].used) {
        if (p == P_ARP && (s->arp == A_CHIP || s->arp == A_STAB)) {                        /* the chord is in the sample: one for each chord */
            for (int c = 0; c < 4; c++) { int dup = 0; for (int j = 0; j < c; j++) dup |= s->prog[j][0] == s->prog[c][0] && s->prog[j][1] == s->prog[c][1]; if (dup) continue; Inst *q = &in[p]; q->s[q->ns] = record(k, p, s->key + s->prog[c][0] + s->arpOct, s->prog[c], fmin(0.6, s->beats * 60.0 / s->bpm * 0.98)); q->lo[q->ns] = c; q->ns++; }
            continue;
        }
        int zone = p == P_BASS ? 6 : 8; for (int a = lo[p]; a <= hi[p] && in[p].ns < 16; a += zone) {
            int used = 0; double need = 0; for (int i = 0; i < l.n; i++) { Ev e = l.e[i]; if ((e.part == p || (p == P_LEAD && e.part == P_ECHO)) && e.midi >= a && e.midi < a + zone) { used = 1; need = fmax(need, e.dur * step * exp2((e.midi - a - zone / 2) / 12.0)); } } if (!used) continue;
            need = fmin(need + 0.03, p == P_BASS ? s->beats * 60.0 / s->bpm * 0.98 : p == P_LEAD ? 2.0 : 1.2); if (p == P_ARP) need = 1.0; Inst *q = &in[p]; q->s[q->ns] = record(k, p, a + zone / 2 - 33, 0, need); q->lo[q->ns] = a; q->hi[q->ns] = a + zone - 1; q->ns++; }
    }
    if (in[P_PAD].used) { for (int c = 0; c < 4; c++) { int dup = 0; for (int j = 0; j < c; j++) dup |= s->prog[j][1] == s->prog[c][1]; if (dup) continue; Inst *q = &in[P_PAD]; int m = 0, cnt = 0; for (int j = 0; j < 4; j++) if (s->prog[j][1] == s->prog[c][1]) m += s->prog[j][0], cnt++; q->s[q->ns] = record(k, P_PAD, s->key + m / cnt + 12, s->prog[c], fmin(1.2, (s->bars - 1) * s->beats * 60.0 / s->bpm - 1.2)); q->lo[q->ns] = s->prog[c][1]; q->ns++; } }
    if (in[P_ECHO].used) { in[P_ECHO] = in[P_LEAD]; in[P_ECHO].used = 1; in[P_ECHO].ns = 0; }
    float top = 0; for (int p = 0; p < PARTS; p++) for (int i = 0; i < in[p].ns; i++) in[p].gain = fmaxf(in[p].gain, in[p].s[i].peak); for (int p = P_BASS; p <= P_PAD; p++) if (s->drum[KICK]) in[p].gain *= 0.82f;       /* what the kick takes from them in the show */
    for (int p = 0; p < PARTS; p++) top = fmaxf(top, in[p].gain);
    int map[PARTS] = {0}, chn[PARTS] = {0}, ni = 0, nc = 0; for (int p = 0; p < PARTS; p++) if (in[p].used) { if (p != P_ECHO) map[p] = ++ni; chn[p] = nc++; } map[P_ECHO] = map[P_LEAD]; base = nc;
    if (base & 1) nc++;
    int rows = s->bars * spb; uint8_t (*g)[16][3] = calloc((size_t)rows, sizeof *g);     /* note, instrument, volume column */
    for (int i = 0; i < l.n; i++) {
        Ev e = l.e[i]; uint8_t *c = g[e.step][chn[e.part]]; Inst *q = &in[e.part]; float v = e.vel; int key;
        if (e.part < P_BASS || e.part == P_ROLL) key = 49; else if (e.part == P_ARP && q->ns && !q->hi[0]) { int z = 0; for (int j = 0; j < q->ns; j++) if (s->prog[q->lo[j]][0] == s->prog[e.chord][0] && s->prog[q->lo[j]][1] == s->prog[e.chord][1]) z = j; key = 40 + z; }
        else if (e.part == P_PAD) { int z = 0; for (int j = 0; j < q->ns; j++) if (q->lo[j] == s->prog[e.chord][1]) z = j; key = 1 + 24 * z + 12 + (e.midi - q->s[z].midi); } else key = e.midi - 11;
        if (key < 1 || key > 96) continue;
        if (e.part == P_ECHO) v = 0.8f * s->wet * 0.9f;
        c[0] = (uint8_t)key; c[1] = (uint8_t)map[e.part]; c[2] = v < 0.995f ? (uint8_t)(16 + (int)fmaxf(1, 64 * v + 0.5f)) : 0;
        if (e.part >= P_BASS && e.part != P_ARP && e.part != P_ROLL && e.step + e.dur < rows) { uint8_t *z = g[e.step + e.dur][chn[e.part]]; if (!z[0]) { if (e.part == P_PAD) z[0] = 97; else z[2] = 16; } }
    }
    for (int i = 0; i < l.n; i++) { Ev e = l.e[i]; if (e.step + e.dur < rows) { uint8_t *z = g[e.step + e.dur][chn[e.part]]; if (z[0] && z[0] < 97 && z[2] == 16) z[2] = 0; } }
    /* identical bars share a pattern */
    int *pat = calloc((size_t)s->bars, sizeof(int)), *src = calloc((size_t)s->bars, sizeof(int)), np = 0; for (int b = 0; b < s->bars; b++) { int j = 0; while (j < np && memcmp(g[src[j] * spb], g[b * spb], (size_t)spb * sizeof *g)) j++; if (j == np) src[np++] = b; pat[b] = j; }
    Out o = {0}; ws(&o, "Extended Module: ", 17); char t[32]; snprintf(t, sizeof t, "%s", title); ws(&o, t, 20); w8(&o, 0x1A); ws(&o, "HEPTALUX", 20); w16(&o, 0x104); w32(&o, 276); w16(&o, s->bars); w16(&o, 0); w16(&o, nc); w16(&o, np); w16(&o, ni); w16(&o, 1); w16(&o, 6); w16(&o, (int)s->bpm); for (int i = 0; i < 256; i++) w8(&o, i < s->bars ? pat[i] : 0);
    for (int p = 0; p < np; p++) { Out d = {0}; for (int r = 0; r < spb; r++) for (int c = 0; c < nc; c++) { uint8_t *z = g[src[p] * spb + r][c]; int m = 128 | (z[0] ? 1 : 0) | (z[1] && z[0] ? 2 : 0) | (z[2] ? 4 : 0); w8(&d, m); if (m & 1) w8(&d, z[0]); if (m & 2) w8(&d, z[1]); if (m & 4) w8(&d, z[2]); } w32(&o, 9); w8(&o, 0); w16(&o, spb); w16(&o, (int)d.n); wa(&o, &d); free(d.d); }
    for (int p = 0; p < PARTS; p++) if (in[p].used && p != P_ECHO) {
        Inst *q = &in[p]; w32(&o, 263); ws(&o, kPart[p], 22); w8(&o, 0); w16(&o, q->ns); w32(&o, 40); int chord = p == P_ARP && !q->hi[0];
        for (int n = 1; n <= 96; n++) { int z = 0; if (p == P_PAD) z = (n - 1) / 24; else if (chord) z = n - 40; else if (p >= P_BASS && p != P_ROLL) for (int j = 0; j < q->ns; j++) if (n + 11 >= q->lo[j]) z = j; w8(&o, z < 0 ? 0 : z >= q->ns ? q->ns - 1 : z); }
        int beat = (int)(0.67 * 50.0 * 60.0 / s->bpm * s->bpm / 125.0 + 0.5); int ex[4] = {0, beat, 0, 0}, ey[4] = {0, 64, 0, 0}; for (int i = 0; i < 12; i++) { w16(&o, p == P_PAD && i < 2 ? ex[i] : 0); w16(&o, p == P_PAD && i < 2 ? ey[i] : 0); } for (int i = 0; i < 24; i++) w16(&o, 0);
        w8(&o, p == P_PAD ? 2 : 0); w8(&o, 0); w8(&o, 1); for (int i = 0; i < 5; i++) w8(&o, 0); w8(&o, p == P_PAD ? 3 : 0); w8(&o, 0); for (int i = 0; i < 4; i++) w8(&o, 0); w16(&o, p == P_PAD ? 5000 : 0); for (int i = 0; i < 22; i++) w8(&o, 0);
        int vol = (int)ceilf(64 * q->gain / top); if (vol < 1) vol = 1; float amp = q->gain / top * 64.0f / vol;
        for (int j = 0; j < q->ns; j++) { Rec *r = &q->s[j]; int key = p < P_BASS || p == P_ROLL ? 49 : p == P_PAD ? 1 + 24 * j + 12 : chord ? 40 + j : r->midi - 11; double x = 12 * log2(FS / 8363.0) - (key - 49); int rel = (int)lrint(x), fine = (int)lrint((x - rel) * 128); if (fine > 127) fine = 127;
            w32(&o, (uint32_t)r->n * 2); w32(&o, 0); w32(&o, r->loop ? (uint32_t)r->n * 2 : 0); w8(&o, vol); w8(&o, fine); w8(&o, 16 | (r->loop ? 1 : 0)); w8(&o, p == P_HAT ? 150 : p == P_OPEN ? 110 : p == P_ARP ? 100 : p == P_LEAD ? 140 : 128); w8(&o, rel); w8(&o, 0); ws(&o, kPart[p], 22); }
        for (int j = 0; j < q->ns; j++) { Rec *r = &q->s[j]; int last = 0; for (int i = 0; i < r->n; i++) { int v = (int)lrintf(fmaxf(-1, fminf(1, r->d[i] / (q->gain / (p >= P_BASS && p <= P_PAD && s->drum[KICK] ? 0.82f : 1.0f)) * amp)) * 32000); w16(&o, (v - last) & 65535); last = v; } }
    }
    for (int p = 0; p < PARTS; p++) if (p != P_ECHO) for (int j = 0; j < in[p].ns; j++) free(in[p].s[j].d);
    free(g); free(pat); free(src); free(l.e); return save(path, &o);
}

/* ---------------------------------------------------------------- MIDI, format 1, a sixteenth is 120 ticks */
typedef struct { int tick, st, a, b; } Msg;
static int cmp(const void *x, const void *y) { const Msg *a = x, *b = y; if (a->tick != b->tick) return a->tick - b->tick; int p = (a->st & 0xF0) == 0x90, q = (b->st & 0xF0) == 0x90; return p != q ? p - q : a->a - b->a; }
static void b32(Out *o, uint32_t v) { for (int i = 24; i >= 0; i -= 8) w8(o, (int)(v >> i) & 255); }
static void vlq(Out *o, uint32_t v) { for (int s = 21; s > 0; s -= 7) if (v >> s) w8(o, (int)(v >> s & 127) | 128); w8(o, (int)(v & 127)); }
typedef struct { Msg *m; int n, cap; } Msgs;
static void msg(Msgs *l, int t, int st, int a, int b) { if (l->n == l->cap) l->m = realloc(l->m, sizeof(Msg) * (size_t)(l->cap = l->cap ? l->cap * 2 : 256)); l->m[l->n++] = (Msg){t, st, a, b}; }
static void note(Msgs *l, int ch, int t0, int t1, int n, float v) { while (n > 127) n -= 12; while (n < 0) n += 12; if (t1 <= t0) t1 = t0 + 30; int q = (int)(127 * v); q = q < 1 ? 1 : q > 127 ? 127 : q; msg(l, t0, 0x90 | ch, n, q); msg(l, t1, 0x80 | ch, n, 0); }
static void track(Out *o, const char *name, int prog, int ch, Msgs *l, int end) {
    Out d = {0}; vlq(&d, 0); w8(&d, 0xFF); w8(&d, 3); vlq(&d, (uint32_t)strlen(name)); ws(&d, name, (int)strlen(name)); if (prog >= 0 && ch != 9) { vlq(&d, 0); w8(&d, 0xC0 | ch); w8(&d, prog); }
    qsort(l->m, (size_t)l->n, sizeof(Msg), cmp); int t = 0; for (int i = 0; i < l->n; i++) { vlq(&d, (uint32_t)(l->m[i].tick - t)); t = l->m[i].tick; w8(&d, l->m[i].st); w8(&d, l->m[i].a); w8(&d, l->m[i].b); }
    vlq(&d, (uint32_t)(end > t ? end - t : 0)); w8(&d, 0xFF); w8(&d, 0x2F); w8(&d, 0); ws(o, "MTrk", 4); b32(o, (uint32_t)d.n); wa(o, &d); free(d.d); free(l->m); memset(l, 0, sizeof *l);
}
static void head(Out *o, int tracks, const char *title, double bpm, int beats) {
    ws(o, "MThd", 4); b32(o, 6); w8(o, 0); w8(o, 1); w8(o, 0); w8(o, tracks + 1); w8(o, 480 >> 8); w8(o, 480 & 255); Out d = {0}; vlq(&d, 0); w8(&d, 0xFF); w8(&d, 3); vlq(&d, (uint32_t)strlen(title)); ws(&d, title, (int)strlen(title));
    uint32_t us = (uint32_t)lrint(60e6 / bpm); vlq(&d, 0); w8(&d, 0xFF); w8(&d, 0x51); w8(&d, 3); w8(&d, (int)(us >> 16)); w8(&d, (int)(us >> 8 & 255)); w8(&d, (int)(us & 255)); vlq(&d, 0); w8(&d, 0xFF); w8(&d, 0x58); w8(&d, 4); w8(&d, beats); w8(&d, 2); w8(&d, 24); w8(&d, 8); vlq(&d, 0); w8(&d, 0xFF); w8(&d, 0x2F); w8(&d, 0); ws(o, "MTrk", 4); b32(o, (uint32_t)d.n); wa(o, &d); free(d.d);
}
static int midi_synth(int k, const char *path, const char *title) {
    const Tune *s = &T[k]; List l = {0}; score(k, &l); int end = s->bars * s->beats * 480; Msgs m[5] = {{0}};      /* drums, bass, arp, lead, pad */
    static const int dr[NDRUM] = {36, 38, 42, 46, 56}, bp[5] = {38, 36, 38, 39, 39}, ap[5] = {0, 80, 45, 14, 62}, lp[5] = {0, 80, 11, 79, 81};
    float top = 0.01f; for (int d = 0; d < NDRUM; d++) if (s->drum[d]) top = fmaxf(top, s->drumLv[d]);
    for (int i = 0; i < l.n; i++) { Ev e = l.e[i]; int a = e.step * 120, b = a + e.dur * 120; const int *iv = kChord[s->prog[e.chord][1]];
        if (e.part < P_BASS) note(&m[0], 9, a, a + 60, dr[e.part], 0.35f + 0.60f * sqrtf(s->drumLv[e.part] / top) * e.vel); else if (e.part == P_ROLL) note(&m[0], 9, a, a + 60, 38, 0.15f + 0.6f * e.vel); else if (e.part == P_BASS) note(&m[1], 0, a, b - 4, e.midi, 0.78f);
        else if (e.part == P_ARP) { if (s->arp == A_CHIP || s->arp == A_STAB) for (int j = 0; j < 4; j++) note(&m[2], 1, a, a + 200, e.midi + iv[j], 0.55f); else note(&m[2], 1, a, a + 200, e.midi, 0.62f); } else if (e.part == P_LEAD) note(&m[3], 2, a, b - 4, e.midi, 0.80f); else if (e.part == P_PAD) for (int j = 0; j < 4; j++) note(&m[4], 3, a, b - 8, e.midi + iv[j], 0.42f); }
    int n = 0; for (int i = 0; i < 5; i++) n += m[i].n > 0; Out o = {0}; head(&o, n, title, s->bpm, s->beats);
    if (m[0].n) track(&o, "Drums", -1, 9, &m[0], end); if (m[1].n) track(&o, "Bass", bp[s->bass], 0, &m[1], end); if (m[2].n) track(&o, "Arpeggio", ap[s->arp], 1, &m[2], end); if (m[3].n) track(&o, "Lead", lp[s->lead], 2, &m[3], end); if (m[4].n) track(&o, "Pad", 89, 3, &m[4], end);
    free(l.e); return save(path, &o);
}
static int midi_file(const char *mod, int k, const char *path, const char *title) {                       /* from what the voices of a module did */
    Track t; if (!tr_file(mod, 1, &t)) return 0;
    int hively = !strcmp(t.format, "THX") || !strcmp(t.format, "AHX") || !strcmp(t.format, "HivelyTracker"), end = t.rows * 120; Msgs m[TR_VOICES] = {{0}}; Msgs dr = {0}; int prog[TR_VOICES]; for (int i = 0; i < TR_VOICES; i++) prog[i] = -1;
    for (int i = 0; i < t.events; i++) {
        float *e = t.ev + 4 * i; int v = (int)e[1], ins = (int)e[3], role = (int)lrintf((e[3] - ins) * 256), f = (int)(e[0] * TR_FRAMES + 0.5), a = (int)lrint(tr_rows(&t, e[0] + 0.001) ) * 120, g = f + 1; float pk = 0; int stride = 1 + 2 * t.voices;
        #define I(fr) (t.info + 4 * (2 + (size_t)(fr) * stride + 1 + 2 * v))
        int stop = t.frames; for (int j = i + 1; j < t.events; j++) if ((int)t.ev[4 * j + 1] == v) { stop = (int)(t.ev[4 * j] * TR_FRAMES + 0.5); break; }
        for (int q = f; q < f + 4 && q < stop && q < t.frames; q++) pk = fmaxf(pk, I(q)[1]); while (g < stop && g < t.frames && I(g)[1] > 0.04f * fmaxf(pk, 0.05f)) g++; int b = (int)lrint(tr_rows(&t, g / (double)TR_FRAMES) * 120); if (role >= 1 && role <= 4) { static const int d[5] = {0, 36, 38, 42, 46}; note(&dr, 9, a, a + 60, d[role], 0.35f + 0.6f * sqrtf(fminf(pk, 1))); continue; }
        int n; if (hively) { double h = 0; if (role == TR_CHORD) { h = 1e9; for (int q = f + 1; q < f + 8 && q < stop; q++) if (I(q)[0] > 1 && I(q)[0] < h) h = I(q)[0]; } else { int q = f + 3 < stop ? f + 3 : f; h = I(q)[0]; } if (!(h > 8 && h < 2e4)) continue; n = (int)lrint(69 + 12 * log2(h / 440.0)); } else n = (int)e[2] - 1 - (role == TR_BASS ? 12 : 0);
        float vel = 0.35f + 0.55f * sqrtf(fminf(pk, 1)); if (prog[v] < 0) prog[v] = role == TR_BASS ? 38 : role == TR_CHORD ? 81 : 80; int ch = v < 9 ? v : v + 1; if (ch > 15) continue;
        if (role == TR_CHORD && ins <= 8 && !(ins == 8 && !hively)) { int third = ins == 6 ? 3 : ins == 7 ? 4 : 5; note(&m[v], ch, a, b, n, vel); note(&m[v], ch, a, b, n + third, vel); note(&m[v], ch, a, b, n + 7, vel); } else note(&m[v], ch, a, b, n, vel);
    }
    int n = dr.n > 0; for (int v = 0; v < TR_VOICES; v++) n += m[v].n > 0; Out o = {0}; head(&o, n, title, T[k].bpm, T[k].beats); if (dr.n) track(&o, "Drums", -1, 9, &dr, end);
    for (int v = 0; v < TR_VOICES; v++) if (m[v].n) { char nm[24]; snprintf(nm, sizeof nm, "Voice %d", v + 1); track(&o, nm, prog[v], v < 9 ? v : v + 1, &m[v], end); }
    tr_free(&t); return save(path, &o);
}
int main(int argc, char **argv) {
    if (argc < 3) { fprintf(stderr, "usage: export-scores OUTDIR names.txt [first last]\n"); return 2; }
    FILE *f = fopen(argv[2], "r"); char name[HX_SCENES][64], p[1200], src[300], slug[64], title[80]; if (!f) return 1;
    for (int i = 0; i < HX_SCENES; i++) { if (!fgets(name[i], 64, f)) return 1; name[i][strcspn(name[i], "\r\n")] = 0; } fclose(f);
    int a = argc > 4 ? atoi(argv[3]) : 1, b = argc > 4 ? atoi(argv[4]) : HX_SCENES; SR = 48000;
    static const char *const ahx[] = {"72-lathe", "73-glenz", "74-kefrens-silk", "75-snake-charmer", "76-six-planes", "77-minterms", "78-tracker", "79-slow-sound"};
    for (int i = a - 1; i < b; i++) {
        int c = 0; for (const char *s = name[i]; *s; s++) slug[c++] = *s == ' ' ? '-' : (char)tolower((unsigned char)*s); slug[c] = 0; snprintf(title, sizeof title, "%s", name[i]); int own = (i >= HX_CHIP && i < HX_COLOSSAL) || (i >= HX_TRACKS && i < HX_TRACKS + MOD_TRACKS);
        snprintf(p, sizeof p, "%s/MIDI/%02d-%s.mid", argv[1], i + 1, slug);
        if (own) { snprintf(src, sizeof src, i < HX_COLOSSAL ? "Modules/%s.ahx" : "Modules/%s", i < HX_COLOSSAL ? ahx[i - HX_CHIP] : mod_file(i - HX_TRACKS)); if (!midi_file(src, i, p, title)) { fprintf(stderr, "failed: %s\n", p); return 1; } continue; }
        if (!midi_synth(i, p, title)) { fprintf(stderr, "failed: %s\n", p); return 1; }
        snprintf(p, sizeof p, "%s/XM/%02d-%s.xm", argv[1], i + 1, slug); if (!xm(i, p, title)) { fprintf(stderr, "failed: %s\n", p); return 1; }
    }
    return 0;
}
