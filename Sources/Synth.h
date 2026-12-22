#ifndef HEPTALUX_SYNTH_H
#define HEPTALUX_SYNTH_H
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
#define HX_SCENES 7
#define HX_BPM 125.0
#define HX_BEATS_PER_SCENE 64

typedef struct {
    float beat, kick, snare, lead;   /* envelopes, 0..1 */
    float phase, scene, sceneTime, trans;
} HXSync;

double hx_length(void);                                  /* seconds */
void   hx_sync(double t, HXSync *out);                   /* visual sync at time t */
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
