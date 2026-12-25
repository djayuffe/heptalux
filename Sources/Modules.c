#include "Modules.h"
#include "ModuleData.h"
#include "../third_party/hivelytracker/hvl_replay.h"
#include <math.h>
#include <stdlib.h>
#include <string.h>

void hvl_play_irq(struct hvl_tune *ht);           /* in hvl_replay.c, not in its header */
void hvl_mixchunk(struct hvl_tune *ht, uint32 samples, int8 *buf1, int8 *buf2, int32 bufmod);

static Module M[HX_MODULES];
static int loaded;

static int render(int i) {
    Module *m = &M[i];
    struct hvl_tune *t = hvl_ParseTune(kModules[i].d, (uint32)kModules[i].n, MOD_RATE, 2);
    if (!t) return 0;
    if (!hvl_InitSubsong(t, 0)) { hvl_FreeTune(t); return 0; }
    int per = MOD_RATE / 50 / kModules[i].mult;
    m->rows = kModules[i].rows; m->tickRate = 50.0 * kModules[i].mult; m->rowRate = m->tickRate / kModules[i].speed;
    m->ticks = m->rows * kModules[i].speed; m->frames = (int64_t)m->ticks * per;
    m->pcm = calloc((size_t)m->frames * 2, sizeof(int16_t));
    m->wave = calloc((size_t)m->ticks * 4, MOD_WAVE);
    m->info = calloc((size_t)m->ticks * 4 + 1, 4 * sizeof(float));
    m->notes = calloc((size_t)m->rows * 4, 4);
    if (!m->pcm || !m->wave || !m->info || !m->notes) { hvl_FreeTune(t); return 0; }
    float *h = m->info; h[0] = (float)m->tickRate; h[1] = (float)m->ticks; h[2] = (float)m->rows; h[3] = (float)m->rowRate;
    for (int r = 0; r < m->rows; r++) for (int v = 0; v < 4; v++) {
        const struct hvl_position *p = &t->ht_Positions[r / t->ht_TrackLength];
        const struct hvl_step *s = &t->ht_Tracks[p->pos_Track[v]][r % t->ht_TrackLength];
        uint8_t *n = m->notes + (r * 4 + v) * 4;
        n[0] = s->stp_Note; n[1] = s->stp_Instrument; n[2] = s->stp_FX; n[3] = s->stp_FXParam;
    }
    for (int k = 0; k < m->ticks; k++) {
        hvl_play_irq(t);
        for (int v = 0; v < 4; v++) {
            const struct hvl_voice *c = &t->ht_Voices[v];
            const int8 *s = c->vc_MixSource ? c->vc_MixSource : c->vc_VoiceBuffer;
            int len = 4 << (c->vc_WaveLength > 5 ? 5 : c->vc_WaveLength), noise = c->vc_Waveform == 3, raw[MOD_WAVE];
            for (int j = 0; j < MOD_WAVE; j++) raw[j] = s[noise ? j * 2 : j * len / MOD_WAVE];
            for (int j = 0; j < MOD_WAVE; j++) {
                int a = 0;
                for (int d = -3; d <= 3; d++) a += raw[(j + d + MOD_WAVE) % MOD_WAVE] * (4 - abs(d));
                m->wave[(k * 4 + v) * MOD_WAVE + j] = (int8_t)(a / 16);
            }
            float *f = m->info + (1 + k * 4 + v) * 4;
            f[0] = c->vc_VoicePeriod > 0 ? (float)(AMIGA_PAULA_PAL_CLK / (double)c->vc_VoicePeriod / len) : 0;
            f[1] = c->vc_VoiceVolume / 64.0f;
            int row = k / kModules[i].speed, r = row;
            while (r > 0 && !m->notes[(r * 4 + v) * 4 + 1]) r--;
            f[2] = m->notes[(r * 4 + v) * 4 + 1];
            f[3] = (float)((k - r * kModules[i].speed) / m->tickRate);
        }
        hvl_mixchunk(t, (uint32)per, (int8 *)(m->pcm + (size_t)k * per * 2), (int8 *)(m->pcm + (size_t)k * per * 2 + 1), 4);
    }
    hvl_FreeTune(t);
    return 1;
}
void mod_load(void) {
    if (loaded) return;
    loaded = 1;
    hvl_InitReplayer();
    for (int i = 0; i < HX_MODULES; i++) if (!render(i)) memset(&M[i], 0, sizeof M[i]);
}
const Module *mod_get(int i) { return i >= 0 && i < HX_MODULES && M[i].pcm ? &M[i] : 0; }
double mod_since(const Module *m, double t, int from, int to, int *note) {
    int last = (int)floor(t * m->rowRate + 1e-6);
    if (last >= m->rows) last = m->rows - 1;
    for (int r = last; r >= 0 && r > last - 64; r--) for (int v = 0; v < 4; v++) {
        const uint8_t *n = m->notes + (r * 4 + v) * 4;
        if (n[0] && n[1] >= from && n[1] <= to) { if (note) *note = n[0]; return fmax(t - r / m->rowRate, 0.0); }
    }
    return 1e9;
}
