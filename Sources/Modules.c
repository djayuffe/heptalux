#include "Modules.h"
#include "Synth.h"
#include "ModuleData.h"
#include "../third_party/hivelytracker/hvl_replay.h"
#include <math.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void hvl_play_irq(struct hvl_tune *ht);           /* in hvl_replay.c, not in its header */
void hvl_mixchunk(struct hvl_tune *ht, uint32 samples, int8 *buf1, int8 *buf2, int32 bufmod);

static Module M[HX_MODULES];
static int loaded;
static const char *const kFiles[MOD_TRACKS] = {
    [0] = "118-music-box.thx",
    [1] = "119-stone-choir.hvl",
    [2] = "120-ballistics.mod",
    [3] = "121-grand-action.mod",
    [4] = "122-container-port.mod",
    [6] = "124-strip-chart.s3m",
    [7] = "125-lifts.xm",
    [9] = "127-typewriter.stm",
    [10] = "128-long-play.ahx",
    [11] = "129-organ.ahx",
    [12] = "130-signal-flags.ahx",
    [13] = "131-array.ahx",
    [14] = "132-airdrop.ahx",
    [16] = "134-shaft-bloom.xm",           /* 15 is Last Raster, which has no module */
    [17] = "135-paternoster.xm",
    [18] = "136-deep-shaft.xm",
    [19] = "137-counterweight.xm",
    [20] = "138-melt.xm",
    [21] = "139-hammer-shaft.xm",
    [22] = "140-rifled-bore.xm",
    [23] = "141-iris-gate.xm",
    [24] = "142-shrapnel.xm",
    [25] = "143-grinder.xm",
    [26] = "144-turbine-hall.xm",
    [27] = "145-untergrund.xm",
    [28] = "146-plattenbau.xm",
    [29] = "147-menge.xm",
    [30] = "148-subdruck.xm",
    [31] = "149-rille.xm",
    [32] = "150-interferenz.xm",
    [33] = "151-gitter.xm",
    [34] = "152-rohrpost.xm",
    [35] = "153-sechzehn.xm",
    [36] = "154-wellenberg.ahx",
    [37] = "155-wellenrohr.ahx",
    [38] = "156-gitterwerk.ahx",
    [39] = "157-lochstreifen.ahx",
    [40] = "158-segmente.ahx",
    [41] = "159-woelbung.ahx",
    [42] = "160-pendelwerk.ahx",
    [43] = "161-kreisel.ahx",
    [44] = "162-rasterpunkt.ahx",
    [45] = "163-spiegelsaal.ahx",
    [46] = "164-kupferbalken.sid",
    [47] = "165-laufschrift.sid",
    [48] = "166-platine.sid",
    [49] = "167-spielwalze.sid",
    [50] = "168-fallblatt.sid",
    [51] = "169-hoehenzug.sid",
    [52] = "170-fadenspiel.sid",
    [53] = "171-dominotag.sid",
    [54] = "172-tintenfass.sid",
    [55] = "173-drehbild.sid",
    [56] = "174-maximum.sid",
    [57] = "175-kugeltanz.sid",
    [58] = "176-gummiwuerfel.sid",
    [59] = "177-juliamenge.sid",
    [60] = "178-brennglas.sid",
    [61] = "179-glutnest.sid",
    [62] = "180-quecksilber.sid",
    [63] = "181-sternentor.sid",
    [64] = "182-spiegelsee.sid",
    [65] = "183-radkurven.sid",
    [66] = "184-schwamm.sid",
    [67] = "185-hochebene.sid",
    [68] = "186-drehwurm.sid",
    [69] = "187-punktflug.sid",
    [70] = "188-turmstadt.sid",
    [71] = "189-interferenz.sid",
    [72] = "190-grossbuchstabe.sid",
    [73] = "191-spiegelkabinett.sid",
    [74] = "192-bandwerk.sid",
    [75] = "193-ereignishorizont.sid",
    [76] = "194-kreiseltanz.sid",
};
static Track TK[MOD_TRACKS];
static char dir[1024] = "Modules", ext[1024];
static int extSlot = -1;
static atomic_int nextTrack;
void mod_dir(const char *path) { snprintf(dir, sizeof dir, "%s", path); }
void mod_external(const char *path, int slot) { snprintf(ext, sizeof ext, "%s", path); extSlot = slot; }
const char *mod_file(int i) { return kFiles[i]; }
int mod_is_external(int i) { return i == extSlot && i >= 0; }
const Track *mod_track(int i) { return i >= 0 && i < MOD_TRACKS && TK[i].pcm ? &TK[i] : 0; }
static int hively(int i) { return (i < 2 || i > 9 || i == extSlot) && !(kFiles[i] && strstr(kFiles[i], ".sid")); }                    /* that replayer is not made for threads */
static void one(int i) {
    if (hx_slot(HX_TRACKS + i) < 0 || (!kFiles[i] && i != extSlot)) return;
    char p[2100]; snprintf(p, sizeof p, "%s/%s", dir, kFiles[i]);
    if (i == extSlot) tr_file(ext, 0, &TK[i]); else tr_file(p, 1, &TK[i]);
}
static void *worker(void *u) { (void)u; for (int i; (i = atomic_fetch_add(&nextTrack, 1)) < MOD_TRACKS;) if (!hively(i)) one(i); return 0; }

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
    for (int i = 0; i < HX_MODULES; i++) if (hx_slot(HX_CHIP + i) >= 0 && !render(i)) memset(&M[i], 0, sizeof M[i]);
    pthread_t t[4]; int n = 0; while (n < 4 && !pthread_create(&t[n], 0, worker, 0)) n++;
    for (int i = 0; i < MOD_TRACKS; i++) if (hively(i)) one(i);
    worker(0); while (n) pthread_join(t[--n], 0);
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
