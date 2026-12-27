#ifndef HEPTALUX_SYNTH_H
#define HEPTALUX_SYNTH_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
#define HX_STUDIES 41  /* zero-based first study */
#define HX_HOUSE 51    /* zero-based first house scene */
#define HX_EPIC 61     /* zero-based first monumental scene */
#define HX_CHIP 71     /* zero-based first scene that plays an AHX module */
#define HX_COLOSSAL 79  /* zero-based first colossal scene; the AHX scenes end here */
#define HX_WORKS 87     /* zero-based first of the ten great works */
#define HX_PRINTS 97    /* the ten kinetic prints */
#define HX_FORCES 107   /* the ten forces */
#define HX_TRACKS 117   /* ten modules in ten original tracker formats */
#define HX_SCENES 194     /* room for this many effect ids; the show has HX_SHOW */
#define HX_HIST 128          /* sync history length */
#define HX_HIST_RATE 40.0    /* entries per second  */

/* Everything the picture needs to know about the music at one instant.
   Computed from the score, not from the audio, so it is exact and seekable. */
typedef struct {
    float beat, kick, snare, hat;        /* beat counts from the scene start; envelopes 0..1 */
    float bass, arp, lead, note;         /* note: lead pitch, 0..1 over two octaves */
    float chord, chordBeats, bar, bpm;   /* chord index in the progression, beats since it changed */
    float phase, scene, sceneTime, trans;
} HXSync;

double hx_length(void);                                  /* seconds */
#define HX_LAST 132       /* Last Raster; the Lifts family follows it in id, not in the show */
#define HX_MORPH 133      /* five scenes after Lifts, 133-137 */
#define HX_BERLIN 143     /* ten rooms with Berlin techno, 143-152 */
#define HX_THX 153        /* ten pictures of ten native AHX modules, 153-162 */
#define HX_SID 163        /* ten pictures of ten three-voice SID tunes, 163-172 */
#define HX_MAXI 173       /* the cracktro */
#define HX_SID3 184       /* ten with written melodies, 184-193 */
#define HX_SID2 174       /* ten more three-voice SID pictures, 174-183 */
#define HX_IS_TRACK(k) ((k) >= HX_TRACKS && (k) < HX_TRACKS + MOD_TRACKS && (k) != HX_LAST)
#define HX_SHOW 146     /* how many effects are in the show */
extern const unsigned char hx_show[HX_SHOW];             /* their ids, in order */
int hx_slot(int id);                                     /* place of an effect in the show, -1 if it is not there */
int hx_number(int slot);                                 /* the number people see */
int hx_find(int number);                                 /* slot of that number, or -1 */
double hx_scene_start(int slot);                         /* slot HX_SHOW gives the total length */
void   hx_sync(double t, HXSync *out);
void   hx_history(double t, float *out);                 /* HX_HIST x (kick, snare, lead, hat), newest first */
void   hx_start(double sampleRate);
void   hx_seek(double t);                                /* any thread */
void   hx_set_paused(int paused);
void   hx_set_gain(float g);
double hx_position(void);                                /* seconds rendered */
void   hx_render(int frames, float *left, float *right); /* audio thread */
#ifdef __cplusplus
}
#endif
#endif
