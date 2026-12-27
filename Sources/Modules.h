#ifndef HEPTALUX_MODULES_H
#define HEPTALUX_MODULES_H
#include <stdint.h>
/* AHX (THX) modules, played by the HivelyTracker replayer and rendered once at start. For every replay tick the four
   voices are also kept for the picture: what the chip was playing, exactly, at any time. */
enum { MOD_RATE = 48000, MOD_WAVE = 64 };
typedef struct {
    int16_t *pcm; int64_t frames;                 /* stereo, MOD_RATE */
    int ticks, rows; double tickRate, rowRate;    /* per second */
    int8_t *wave;                                 /* [tick][voice][MOD_WAVE]: one period, gently smoothed */
    float *info;                                  /* header (tickRate, ticks, rows, rowRate), then [tick][voice] x (Hz, volume 0..1, instrument, seconds since its note) */
    uint8_t *notes;                               /* [row][voice] x (note 1..60 or 0, instrument, effect, parameter) */
} Module;
enum { MI_KICK = 1, MI_SNARE, MI_HAT, MI_OPEN, MI_BASS, MI_ARP, MI_ARP2, MI_ARP3, MI_LEAD, MI_LEAD2 };
const Module *mod_get(int i);                     /* 0 if it could not be loaded */
void mod_load(void);                              /* once, before audio starts */
double mod_since(const Module *m, double t, int from, int to, int *note);   /* seconds since an instrument in from..to was struck */
/* Scenes 118-132: one file each from the Modules folder, read when the show starts. */
#include "Tracker.h"
enum { MOD_TRACKS = 26 };
void mod_dir(const char *path);                   /* where those files are; before mod_load */
void mod_external(const char *path, int slot);    /* play this file in that slot instead */
const Track *mod_track(int i);
int mod_is_external(int i);
const char *mod_file(int i);                      /* its file name in that folder */
#endif
