/* HEPTALUX synth - three SID-minded voices plus drums, pad and echo.
   Lock-free: the UI thread talks to the audio thread through atomics only. */
#include "Synth.h"
#include <math.h>
#include <stdatomic.h>
#include <string.h>

#define TAU 6.283185307179586
#define ECHO 65536

static double SR = 48000.0;
static _Atomic int64_t g_pos = 0, g_seek = -1;
static _Atomic int g_paused = 0;
static _Atomic float g_gain = 0.85f;

static struct {
    double bass, sub, arp, lead, pad[4];
    float lp, bp, plp[2], hp, leadHz, gain, eL[ECHO], eR[ECHO];
    uint32_t w, rng;
} S;

/* roots per bar (semitones from A1) and chord quality; 8 bars */
static const int kRoot[8]  = {0, 0, -4, -4, 3, 3, -2, -5};
static const int kMinor[8] = {1, 1, 0, 0, 0, 0, 0, 0};
static const int kBass[16] = {0, 0, 12, 0, 0, 12, 0, 10, 0, 0, 12, 0, 7, 12, 0, 12};
/* 8-bar lead, 8ths, semitones above A3, -99 = hold, -98 = rest */
static const int kLead[64] = {
    12,-99,-99,15,-99,14,12,-99,  7,-99,-99,-99,-98,7,10,12,
    15,-99,-99,17,-99,15,12,-99,  8,-99,-99,-99,-98,8,12,15,
    19,-99,-99,17,-99,15,17,-99,  15,-99,10,-99,-98,10,15,17,
    14,-99,-99,17,-99,14,10,-99,  11,-99,14,-99,16,-99,19,-99 };

/* what plays in each scene:      1  2  3  4  5  6  7 */
static const int  kDrum[HX_SCENES] = {1, 2, 0, 2, 1, 2, 2};
static const int  kLd[HX_SCENES]   = {0, 1, 0, 0, 1, 1, 1};
static const int  kAr[HX_SCENES]   = {1, 0, 1, 1, 0, 1, 1};

double hx_length(void) { return HX_SCENES * HX_BEATS_PER_SCENE * 60.0 / HX_BPM; }

static int scene_at(double beat) { int s = (int)(beat / HX_BEATS_PER_SCENE); return s < 0 ? 0 : s % HX_SCENES; }

static int kick_on(int sc, double in) {
    if (in >= 62.0) return 0;                            /* break before each cut */
    return kDrum[sc] ? 1 : in >= 32.0;
}
static int snare_on(int sc, double in) { return (kDrum[sc] == 2 || in >= 32.0) && in < 62.0; }

/* time (beats) since the current lead note began; *note = -98 for a rest */
static double lead_note(double beat, int *note) {
    int i = (int)floor(beat * 2.0), k = i & 63, back = 0;
    while (kLead[(k - back) & 63] == -99) back++;
    *note = kLead[(k - back) & 63];
    return beat - (i - back) * 0.5;
}

void hx_sync(double t, HXSync *o) {
    double L = hx_length();
    t = fmod(t, L); if (t < 0) t += L;
    double spb = 60.0 / HX_BPM, beat = t / spb;
    int sc = scene_at(beat);
    double in = beat - sc * (double)HX_BEATS_PER_SCENE, f = beat - floor(beat);
    o->beat = (float)beat;
    o->kick = kick_on(sc, in) ? (float)exp(-f * 5.0) : 0.0f;
    double s = fmod(beat + 1.0, 2.0);
    o->snare = snare_on(sc, in) && in >= 1.0 ? (float)exp(-s * 6.0) : 0.0f;
    int n; double a = lead_note(beat, &n);
    o->lead = (kLd[sc] && in >= 16.0 && n != -98) ? (float)exp(-a * 1.6) : (float)(0.35 * exp(-fmod(beat, 1.0) * 2.0));
    o->phase = (float)(in / HX_BEATS_PER_SCENE);
    o->scene = (float)sc;
    o->sceneTime = (float)(in * spb);
    double st = in * spb, left = (HX_BEATS_PER_SCENE - in) * spb, k = 0.0;
    if (left < 0.30) k = 1.0 - left / 0.30;
    if (st < 0.30)   k = 1.0 - st / 0.30;
    o->trans = (float)(k * k * (3.0 - 2.0 * k));
}

void hx_start(double sr) { SR = sr; memset(&S, 0, sizeof S); S.rng = 0x1234567u; S.leadHz = 440.0f; }
void hx_seek(double t) { atomic_store(&g_seek, (int64_t)(t * SR)); atomic_store(&g_pos, (int64_t)(t * SR)); }
void hx_set_paused(int p) { atomic_store(&g_paused, p); }
void hx_set_gain(float g) { atomic_store(&g_gain, g); }
double hx_position(void) { return (double)atomic_load(&g_pos) / SR; }

static inline float noise(void) { S.rng ^= S.rng << 13; S.rng ^= S.rng >> 17; S.rng ^= S.rng << 5; return (float)(int32_t)S.rng * 4.6566e-10f; }
static inline double hz(double semi) { return 55.0 * pow(2.0, semi / 12.0); }
static inline double adv(double *p, double f) { *p += f / SR; if (*p >= 1.0) *p -= floor(*p); return *p; }
/* band-limited edges */
static inline double blep(double t, double dt) {
    if (t < dt) { t /= dt; return t + t - t * t - 1.0; }
    if (t > 1.0 - dt) { t = (t - 1.0) / dt; return t * t + t + t + 1.0; }
    return 0.0;
}
static inline double saw(double p, double f) { return 2.0 * p - 1.0 - blep(p, f / SR); }
static inline double pulse(double p, double w, double f) {
    double q = p - w; if (q < 0) q += 1.0;
    return (p < w ? 1.0 : -1.0) + blep(p, f / SR) - blep(q, f / SR);
}

void hx_render(int frames, float *L, float *R) {
    int64_t sk = atomic_exchange(&g_seek, (int64_t)-1), pos = atomic_load(&g_pos);
    if (sk >= 0) { pos = sk; memset(S.eL, 0, sizeof S.eL); memset(S.eR, 0, sizeof S.eR); }
    if (atomic_load(&g_paused)) {
        memset(L, 0, sizeof(float) * (size_t)frames); memset(R, 0, sizeof(float) * (size_t)frames);
        return;
    }
    int64_t total = (int64_t)(hx_length() * SR);
    float target = atomic_load(&g_gain);
    const double spb = 60.0 / HX_BPM;
    uint32_t echo = (uint32_t)(spb * 0.75 * SR); if (echo > ECHO - 1) echo = ECHO - 1;

    for (int n = 0; n < frames; n++) {
        if (pos >= total) pos -= total;
        double t = (double)pos / SR, beat = t / spb;
        int sc = scene_at(beat);
        double in = beat - sc * (double)HX_BEATS_PER_SCENE;
        int bar = (int)(beat / 4.0) & 7;
        double root = kRoot[bar], f1 = beat - floor(beat);
        float drums = 0, music = 0, wet = 0, padL = 0, padR = 0;
        double duck = 1.0;

        if (kick_on(sc, in)) {
            double s = f1 * spb;
            double ph = 46.0 * s + 150.0 * (1.0 - exp(-s * 32.0)) / 32.0;
            drums += (float)(sin(TAU * ph) * exp(-s * 8.5) * 0.95) + noise() * (float)exp(-s * 420.0) * 0.25f;
            duck = 1.0 - 0.62 * exp(-s * 9.0);
        }
        if (snare_on(sc, in)) {
            double s = fmod(beat + 1.0, 2.0) * spb;
            if (in >= 1.0) drums += noise() * (float)exp(-s * 17.0) * 0.36f + (float)(sin(TAU * (185.0 * s + 2.0 * (1.0 - exp(-s * 40.0)))) * exp(-s * 24.0) * 0.34);
        }
        if (in >= 16.0) {
            double q = fmod(beat * 4.0, 1.0) * spb * 0.25;
            int s16 = (int)(beat * 4.0) & 3;
            float nz = noise(), h = nz - S.hp; S.hp = nz;
            drums += h * (float)exp(-q * (s16 == 2 ? 28.0 : 75.0)) * (s16 == 2 ? 0.13f : 0.055f);
        }
        /* bass: pulse+saw through a resonant state-variable filter */
        {
            int s16 = (int)(beat * 4.0) & 15;
            double q = fmod(beat * 4.0, 1.0), f = hz(root + kBass[s16]);
            double v = 0.55 * saw(adv(&S.bass, f), f) + 0.45 * pulse(S.bass, 0.5 + 0.35 * sin(t * 1.3), f);
            double open = 0.5 - 0.5 * cos(TAU * in / HX_BEATS_PER_SCENE);
            double cut = 180.0 + (500.0 + 2600.0 * open) * exp(-q * 3.2);
            float fc = (float)(2.0 * sin(3.14159265 * fmin(cut, SR * 0.15) / SR));
            float amp = (float)(exp(-q * 1.4) * (1.0 - exp(-q * 60.0)) * (in < 62.0 ? 1.0 : 0.0));
            S.lp += fc * S.bp; float hp = (float)v * amp - S.lp - 0.32f * S.bp; S.bp += fc * hp;
            float sub = (float)sin(TAU * adv(&S.sub, hz(root))) * 0.30f;
            music += S.lp * 0.42f + sub * (in < 62.0 ? 1.0f : 0.3f);
        }
        /* arpeggio: one chord note per PAL frame, the way one voice fakes a chord */
        if (kAr[sc] || in >= 48.0) {
            int step = (int)(t * 50.0) % 4, third = kMinor[bar] ? 3 : 4;
            int iv[4] = {0, third, 7, 12};
            double f = hz(root + 24 + iv[step]), q = fmod(beat * 2.0, 1.0);
            double v = pulse(adv(&S.arp, f), 0.5 + 0.42 * sin(t * 0.9), f) * exp(-q * 3.0) * (1.0 - exp(-q * 80.0));
            music += (float)v * 0.085f; wet += (float)v * 0.09f;
        }
        /* lead: pulse with slide and delayed vibrato */
        if (kLd[sc] && in >= 16.0 && in < 63.0) {
            int nt; double a = lead_note(beat, &nt);
            if (nt != -98) {
                double tgt = hz(24.0 + nt) * (1.0 + 0.007 * sin(t * 34.0) * fmin(a * 1.2, 1.0));
                S.leadHz += (float)((tgt - S.leadHz) * 0.0022);
                double v = pulse(adv(&S.lead, S.leadHz), 0.30 + 0.18 * sin(t * 2.1), S.leadHz);
                v *= exp(-a * 0.75) * (1.0 - exp(-a * 90.0));
                music += (float)v * 0.15f; wet += (float)v * 0.13f;
            }
        }
        /* pad */
        {
            int third = kMinor[bar] ? 3 : 4; int iv[4] = {0, third, 7, 14};
            double b4 = fmod(beat, 4.0), env = fmin(b4 * 2.0, 1.0) * fmin((4.0 - b4) * 4.0, 1.0);
            for (int i = 0; i < 4; i++) {
                double f = hz(root + 12 + iv[i]) * (1.0 + 0.0022 * (i - 1.5));
                float v = (float)(saw(adv(&S.pad[i], f), f) * env);
                if (i & 1) padL += v; else padR += v;
            }
            float c = (float)(0.03 + 0.05 * (0.5 + 0.5 * sin(t * 0.37)));
            S.plp[0] += c * (padL - S.plp[0]); S.plp[1] += c * (padR - S.plp[1]);
            float g = kDrum[sc] ? 0.13f : 0.20f;
            padL = S.plp[0] * g; padR = S.plp[1] * g;
        }
        /* ping-pong echo, 3/16 */
        uint32_t w = S.w++ & (ECHO - 1), r = (w - echo) & (ECHO - 1);
        float dl = S.eL[r], dr = S.eR[r];
        S.eL[w] = wet + dr * 0.55f; S.eR[w] = dl * 0.55f;
        float d = (float)duck;
        float l = drums + (music + padL + dl * 0.8f) * d, rr = drums + (music + padR + dr * 0.8f) * d;
        S.gain += (target - S.gain) * 0.0005f;
        L[n] = tanhf(l * 1.15f) * S.gain; R[n] = tanhf(rr * 1.15f) * S.gain;
        pos++;
    }
    /* a seek that landed while we rendered wins */
    if (atomic_load(&g_seek) < 0) atomic_store(&g_pos, pos);
}
