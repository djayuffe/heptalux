#ifndef HEPTALUX_AUDIOOUT_H
#define HEPTALUX_AUDIOOUT_H
/* CoreAudio output for the synth. Works with plain, Multi-Output and aggregate devices.
   All calls belong on the main thread. */
int         ao_start(const char *device);   /* NULL = follow the system default; else part of a name or UID. 0 = ok */
void        ao_poll(void);                  /* call about once a second: follows device changes, restarts a stalled unit */
void        ao_seek(double t);
double      ao_clock(void);                 /* demo time being heard right now, or -1 while unknown */
const char *ao_info(void);                  /* one line about the current device */
void        ao_list(void);                  /* print output devices */
#endif
