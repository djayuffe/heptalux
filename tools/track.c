// Offline stereo float stream. Start with clean delay lines and never render the next song.
#include "Synth.h"
#include "Names.h"
#include <string.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char **argv) {
    enum { rate = 48000, block = 2048 };
    char *end;
    if (argc == 2 && !strcmp(argv[1], "list")) {              // number, name
        for (int i = 0; i < HX_SHOW; i++) printf("%d\t%s\n", hx_number(i), kNames[hx_show[i]]);
        return 0;
    }
    long scene = argc == 2 ? strtol(argv[1], &end, 10) : 0;
    int slot = argc == 2 ? hx_find((int)scene) : -1;
    if (slot < 0 || *end) {
        fprintf(stderr, "usage: track NUMBER | list\n");
        return 2;
    }
    hx_start(rate);
    double start = hx_scene_start(slot), stop = hx_scene_start(slot + 1);
    int64_t first = (int64_t)ceil(start * rate);
    int64_t last = slot == HX_SHOW - 1 ? (int64_t)(stop * rate) : (int64_t)ceil(stop * rate);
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
