// Offline stereo float stream. Start with clean delay lines and never render the next song.
#include "Synth.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char **argv) {
    enum { rate = 48000, block = 2048 };
    char *end;
    long scene = argc == 2 ? strtol(argv[1], &end, 10) : 0;
    if (scene < 1 || scene > HX_SCENES || *end) {
        fprintf(stderr, "usage: track 1..%d\n", HX_SCENES);
        return 2;
    }
    hx_start(rate);
    double start = hx_scene_start((int)scene-1), stop = hx_scene_start((int)scene);
    int64_t first = (int64_t)ceil(start * rate);
    int64_t last = scene == HX_SCENES ? (int64_t)(stop * rate) : (int64_t)ceil(stop * rate);
    hx_seek((first + .25) / rate);
    for (int64_t pos = first; pos < last; pos += block) {
        int count = last - pos > block ? block : (int)(last-pos);
        float left[block], right[block], stereo[block*2];
        hx_render(count, left, right);
        for (int i = 0; i < count; i++) {
            // A short release prevents clicks at the hard cut to the next scene.
            double fade = fmin(1, (last-1-pos-i) / (0.16 * rate));
            float gain = (float)(fade * fade * (3 - 2 * fade));
            if (!isfinite(left[i]) || !isfinite(right[i])) return 1;
            stereo[2*i] = left[i]*gain;
            stereo[2*i+1] = right[i]*gain;
        }
        if (fwrite(stereo, sizeof(float)*2, count, stdout) != (size_t)count) return 1;
    }
    return fflush(stdout) != 0;
}
