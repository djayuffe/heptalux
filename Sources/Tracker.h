#ifndef HEPTALUX_TRACKER_H
#define HEPTALUX_TRACKER_H
#include <stddef.h>
#include <stdint.h>
/* Plays the original tracker formats: Soundtracker (15 samples), ProTracker and its multichannel relatives, StarTrekker
   FLT4/FLT8, Scream Tracker 2 STM, Scream Tracker 3 S3M, FastTracker 2 XM, Impulse Tracker IT, and through the
   HivelyTracker replayer THX, AHX and HVL. A file is rendered once; what each voice did is kept for the picture. */
enum { TR_RATE = 48000, TR_WAVE = 64, TR_VOICES = 16, TR_FRAMES = 50, TR_MAXSEC = 420 };
enum { TR_KICK = 1, TR_SNARE, TR_HAT, TR_OPEN, TR_BASS, TR_CHORD, TR_LEAD, TR_ROLES };
typedef struct {
    int16_t *pcm; int64_t len;       /* stereo, TR_RATE */
    double seconds; int frames, voices, rows, events;
    int8_t *wave;                    /* [frame][voice][TR_WAVE]: one period, or the sample as it passes */
    float *info;                     /* 2 x vec4 header, then [frame] x (1 + 2 * voices) x vec4, see Tracker.c */
    float *ev;                       /* [event] x vec4: seconds, voice, note 1..120, instrument + role / 256 */
    float *row;                      /* [frame + 1]: rows played since the start, with fraction */
    char format[24], title[32];
} Track;
int tr_render(const uint8_t *data, size_t size, int roles, Track *out);   /* roles: 1 = instruments are numbered as TR_*, 0 = work it out. 0 on failure */
int tr_file(const char *path, int roles, Track *out);
void tr_free(Track *t);
double tr_rows(const Track *t, double sec);
double tr_since(const Track *t, double sec, int role, int *note);         /* seconds since that role was last struck */
#endif
