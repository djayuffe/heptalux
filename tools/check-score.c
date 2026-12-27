// Score and transport contract, independent of AppKit, Metal and audio hardware.
#include "Synth.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <string.h>

static HXSync at(int scene, double beat) {
    HXSync y;
    double start = hx_scene_start(hx_slot(scene-1));
    hx_sync(start, &y);
    assert(y.scene == scene-1 && y.sceneTime == 0 && y.bpm > 0);
    hx_sync(start + (beat + 1e-6)*60/y.bpm, &y);
    return y;
}

int main(void) {
    float history[HX_HIST * 4], l[512], r[512];
    hx_start(48000);
    for (int i = 0; i < HX_SHOW; i++) {
        HXSync y;
        double start = hx_scene_start(i), end = hx_scene_start(i+1);
        assert(end > start);
        hx_sync(start, &y);
        assert(y.scene == hx_show[i] && y.beat == 0 && y.bpm > 0);
        hx_history(start, history);
        for (int j=4; j<HX_HIST*4; ++j) assert(history[j]==0);
        for (double t = start; t < end; t += .317) {
            hx_sync(t, &y);
            hx_history(t, history);
            assert(y.scene == hx_show[i] && y.phase >= 0 && y.phase <= 1);
            assert(y.kick == history[0] && y.snare == history[1]);
            assert(y.lead == history[2] && y.hat == history[3]);
            for (int j=0; j<HX_HIST*4; ++j) assert(isfinite(history[j]) && history[j]>=0 && history[j]<=1);
        }
        hx_seek(end - .004);
        hx_render(512, l, r);
        for (int j=0; j<512; ++j) assert(isfinite(l[j]) && isfinite(r[j]));
        hx_sync(hx_position(), &y);
        assert(y.scene == hx_show[(i+1)%HX_SHOW]);
    }
    if (hx_slot(41) >= 0) {
    assert(at(42,0).kick > .99 && at(42,1).kick < .01 && at(42,3).kick > .99);
    assert(at(42,20).kick < .01 && at(42,21).kick > .99);
    assert(at(42,5.25).bass == 0);
    }
    if (hx_slot(43) >= 0) assert(at(44,0).lead == 0 && at(44,1).lead > .99);
    hx_set_paused(1);
    double pos = hx_position();
    hx_render(512,l,r);
    assert(hx_position()==pos);
    for (int j=0; j<512; ++j) assert(l[j]==0 && r[j]==0);
    printf("%d scenes, %.3f seconds, all transitions and sync checks passed\n",HX_SHOW,hx_length());
}
