/* An AUHAL unit renders 48 kHz stereo and converts to whatever the device runs at.
   - Multi-Output Device: macOS mirrors our stereo pair to every member.
   - Aggregate device: a channel map repeats the pair over every channel pair, so all members sound.
   The clock comes from the host time stamp of each buffer plus the slowest member's latency. */
#include "AudioOut.h"
#include "Synth.h"
#include <AudioToolbox/AudioToolbox.h>
#include <CoreAudio/CoreAudio.h>
#include <mach/mach_time.h>
#include <math.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>

#define RATE 48000.0
#define MAXDEV 64
#define MAXCH 128

static AudioUnit g_unit;
static AudioDeviceID g_dev;
static char g_want[256], g_line[512] = "no audio";
static double g_latency;
static UInt32 g_sig;
static int g_bad;                     /* polls in a row without progress */

/* published by the audio thread, guarded by a sequence count */
static _Atomic uint32_t s_seq, s_gen = 1, s_calls;
static _Atomic uint32_t p_gen;
static _Atomic double p_pos, p_host;

static double host_seconds(uint64_t h) {
    static mach_timebase_info_data_t tb;
    if (tb.denom == 0) mach_timebase_info(&tb);
    return (double)h * tb.numer / tb.denom * 1e-9;
}

static OSStatus render(void *ref, AudioUnitRenderActionFlags *flags, const AudioTimeStamp *ts, UInt32 bus, UInt32 frames, AudioBufferList *out) {
    (void)ref; (void)flags; (void)bus;
    uint32_t gen = atomic_load(&s_gen);
    double pos = hx_position(), host = host_seconds((ts->mFlags & kAudioTimeStampHostTimeValid) ? ts->mHostTime : mach_absolute_time());
    if (out->mNumberBuffers < 2 || !out->mBuffers[0].mData || !out->mBuffers[1].mData) return noErr;
    hx_render((int)frames, (float *)out->mBuffers[0].mData, (float *)out->mBuffers[1].mData);
    atomic_fetch_add(&s_seq, 1);
    atomic_store(&p_pos, pos); atomic_store(&p_host, host); atomic_store(&p_gen, gen);
    atomic_fetch_add(&s_seq, 1);
    atomic_fetch_add(&s_calls, 1);
    return noErr;
}

/* ---- device queries */

static AudioObjectPropertyAddress addr(AudioObjectPropertySelector s, AudioObjectPropertyScope scope) {
    AudioObjectPropertyAddress a = {s, scope, kAudioObjectPropertyElementMain};
    return a;
}
static UInt32 get(AudioObjectID o, AudioObjectPropertySelector s, AudioObjectPropertyScope scope, void *buf, UInt32 size) {
    AudioObjectPropertyAddress a = addr(s, scope);
    return AudioObjectGetPropertyData(o, &a, 0, NULL, &size, buf) == noErr ? size : 0;
}
static UInt32 get_u32(AudioObjectID o, AudioObjectPropertySelector s, AudioObjectPropertyScope scope) {
    UInt32 v = 0;
    return get(o, s, scope, &v, sizeof v) ? v : 0;
}
static void get_text(AudioObjectID o, AudioObjectPropertySelector s, char *out, size_t n) {
    CFStringRef str = NULL;
    out[0] = 0;
    if (get(o, s, kAudioObjectPropertyScopeGlobal, &str, sizeof str) && str) {
        if (!CFStringGetCString(str, out, (CFIndex)n, kCFStringEncodingUTF8)) out[0] = 0;
        CFRelease(str);
    }
}
static double rate_of(AudioDeviceID d) {
    Float64 r = 0;
    return get(d, kAudioDevicePropertyNominalSampleRate, kAudioObjectPropertyScopeGlobal, &r, sizeof r) && r > 0 ? r : RATE;
}
static int out_channels(AudioDeviceID d) {
    AudioObjectPropertyAddress a = addr(kAudioDevicePropertyStreamConfiguration, kAudioObjectPropertyScopeOutput);
    UInt32 size = 0;
    if (AudioObjectGetPropertyDataSize(d, &a, 0, NULL, &size) != noErr || size < sizeof(AudioBufferList)) return 0;
    AudioBufferList *l = calloc(1, size);
    int n = 0;
    if (l && AudioObjectGetPropertyData(d, &a, 0, NULL, &size, l) == noErr)
        for (UInt32 i = 0; i < l->mNumberBuffers; i++) n += (int)l->mBuffers[i].mNumberChannels;
    free(l);
    return n;
}
static int members(AudioDeviceID d, AudioObjectID *sub) {
    if (get_u32(d, kAudioDevicePropertyTransportType, kAudioObjectPropertyScopeGlobal) != kAudioDeviceTransportTypeAggregate) return 0;
    return (int)(get(d, kAudioAggregateDevicePropertyActiveSubDeviceList, kAudioObjectPropertyScopeGlobal, sub, MAXDEV * sizeof *sub) / sizeof *sub);
}
static double own_latency(AudioDeviceID d) {
    UInt32 fr = get_u32(d, kAudioDevicePropertyLatency, kAudioObjectPropertyScopeOutput);
    AudioStreamID st[MAXDEV];
    if (get(d, kAudioDevicePropertyStreams, kAudioObjectPropertyScopeOutput, st, sizeof st) >= sizeof st[0])
        fr += get_u32(st[0], kAudioStreamPropertyLatency, kAudioObjectPropertyScopeGlobal);
    return fr / rate_of(d);
}
static double latency_of(AudioDeviceID d) {
    double l = own_latency(d);
    AudioObjectID sub[MAXDEV];
    int n = members(d, sub);
    for (int i = 0; i < n; i++) l = fmax(l, own_latency(sub[i]));
    return fmin(l, 1.0);
}
static int list_devices(AudioDeviceID *ids) {
    return (int)(get(kAudioObjectSystemObject, kAudioHardwarePropertyDevices, kAudioObjectPropertyScopeGlobal, ids, MAXDEV * sizeof *ids) / sizeof *ids);
}
static AudioDeviceID find_device(void) {
    if (g_want[0]) {
        AudioDeviceID ids[MAXDEV];
        int n = list_devices(ids);
        for (int i = 0; i < n; i++) {
            char name[256], uid[256];
            get_text(ids[i], kAudioObjectPropertyName, name, sizeof name);
            get_text(ids[i], kAudioDevicePropertyDeviceUID, uid, sizeof uid);
            if (out_channels(ids[i]) > 0 && (strcasestr(name, g_want) || strcasestr(uid, g_want))) return ids[i];
        }
    }
    return get_u32(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal);
}
/* changes whenever a rebuild is due: other device, member, rate or channel count */
static UInt32 signature(AudioDeviceID d) {
    AudioObjectID sub[MAXDEV];
    int n = members(d, sub);
    UInt32 h = 2166136261u;
#define MIX(v) h = (h ^ (UInt32)(v)) * 16777619u
    MIX(d); MIX(rate_of(d)); MIX(out_channels(d)); MIX(n);
    for (int i = 0; i < n; i++) { MIX(sub[i]); MIX(rate_of(sub[i])); }
    return h;
}

/* ---- unit */

static void teardown(void) {
    if (g_unit) {
        AudioOutputUnitStop(g_unit);
        AudioUnitUninitialize(g_unit);
        AudioComponentInstanceDispose(g_unit);
        g_unit = NULL;
    }
    atomic_fetch_add(&s_gen, 1);
}

static int build(void) {
    teardown();
    g_dev = find_device();
    g_sig = signature(g_dev);
    if (g_dev == kAudioObjectUnknown) { snprintf(g_line, sizeof g_line, "no output device"); return -1; }

    AudioComponentDescription cd = {kAudioUnitType_Output, kAudioUnitSubType_HALOutput, kAudioUnitManufacturer_Apple, 0, 0};
    AudioComponent comp = AudioComponentFindNext(NULL, &cd);
    const char *what = "create";
    OSStatus e = comp ? AudioComponentInstanceNew(comp, &g_unit) : -1;
    if (!e) { what = "select device"; e = AudioUnitSetProperty(g_unit, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &g_dev, sizeof g_dev); }
    if (!e) {
        what = "set format";
        AudioStreamBasicDescription f = {0};
        f.mSampleRate = RATE;
        f.mFormatID = kAudioFormatLinearPCM;
        f.mFormatFlags = kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved;
        f.mBytesPerPacket = f.mBytesPerFrame = 4;
        f.mFramesPerPacket = 1;
        f.mChannelsPerFrame = 2;
        f.mBitsPerChannel = 32;
        e = AudioUnitSetProperty(g_unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &f, sizeof f);
    }
    if (!e) {
        what = "set callback";
        AURenderCallbackStruct cb = {render, NULL};
        e = AudioUnitSetProperty(g_unit, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &cb, sizeof cb);
    }
    int ch = 2;
    if (!e) {
        UInt32 most = 8192;          /* members at other rates can ask for big slices */
        AudioUnitSetProperty(g_unit, kAudioUnitProperty_MaximumFramesPerSlice, kAudioUnitScope_Global, 0, &most, sizeof most);
        AudioStreamBasicDescription hw = {0};
        UInt32 size = sizeof hw;
        if (AudioUnitGetProperty(g_unit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 0, &hw, &size) == noErr) ch = (int)hw.mChannelsPerFrame;
        if (ch > 2) {                /* repeat left/right on every pair; an odd last channel gets left */
            SInt32 map[MAXCH];
            if (ch > MAXCH) ch = MAXCH;
            for (int i = 0; i < ch; i++) map[i] = i & 1;
            OSStatus m = AudioUnitSetProperty(g_unit, kAudioOutputUnitProperty_ChannelMap, kAudioUnitScope_Output, 0, map, (UInt32)(ch * (int)sizeof map[0]));
            if (m) fprintf(stderr, "audio: channel map refused (%d), playing on channels 1-2\n", (int)m);
        }
        what = "initialize";
        e = AudioUnitInitialize(g_unit);
    }
    if (!e) { what = "start"; e = AudioOutputUnitStart(g_unit); }

    char name[256];
    get_text(g_dev, kAudioObjectPropertyName, name, sizeof name);
    if (e) {
        snprintf(g_line, sizeof g_line, "%s: cannot %s (error %d)", name, what, (int)e);
        teardown();
        return -1;
    }
    AudioObjectID sub[MAXDEV];
    int n = members(g_dev, sub);
    g_latency = latency_of(g_dev);
    int len = snprintf(g_line, sizeof g_line, "%s, %.0f Hz, %d ch, %.0f ms latency", name, rate_of(g_dev), ch, g_latency * 1000.0);
    for (int i = 0; i < n && len > 0 && len < (int)sizeof g_line; i++) {
        get_text(sub[i], kAudioObjectPropertyName, name, sizeof name);
        len += snprintf(g_line + len, sizeof g_line - (size_t)len, "%s%s %.0f ms", i ? " + " : " = ", name, own_latency(sub[i]) * 1000.0);
    }
    return 0;
}

int ao_start(const char *device) {
    snprintf(g_want, sizeof g_want, "%s", device ? device : "");
    hx_start(RATE);
    int r = build();
    fprintf(stderr, "audio: %s\n", g_line);
    if (g_want[0] && g_dev) {
        char name[256], uid[256];
        get_text(g_dev, kAudioObjectPropertyName, name, sizeof name);
        get_text(g_dev, kAudioDevicePropertyDeviceUID, uid, sizeof uid);
        if (!strcasestr(name, g_want) && !strcasestr(uid, g_want)) fprintf(stderr, "audio: no output device matches \"%s\", using the default\n", g_want);
    }
    return r;
}

void ao_poll(void) {
    static uint32_t seen;
    uint32_t calls = atomic_load(&s_calls);
    g_bad = calls == seen ? g_bad + 1 : 0;
    seen = calls;
    AudioDeviceID d = find_device();
    int changed = d != g_dev || signature(d) != g_sig;
    if (!changed && g_bad < 3) {
        if (g_unit) g_latency = latency_of(g_dev);        /* Bluetooth members revise theirs while playing */
        return;
    }
    g_bad = 0;
    char old[sizeof g_line];
    memcpy(old, g_line, sizeof old);
    build();
    if (changed || strcmp(old, g_line)) fprintf(stderr, "audio: %s\n", g_line);
}

void ao_seek(double t) {
    hx_seek(t);
    atomic_fetch_add(&s_gen, 1);      /* buffers rendered before this no longer drive the clock */
}

double ao_clock(void) {
    double pos, host;
    uint32_t a, b, gen;
    int tries = 0;
    do {
        a = atomic_load(&s_seq);
        pos = atomic_load(&p_pos); host = atomic_load(&p_host); gen = atomic_load(&p_gen);
        b = atomic_load(&s_seq);
        if (++tries > 64) return -1;
    } while (a != b || (a & 1));
    if (!g_unit || gen != atomic_load(&s_gen)) return -1;
    double since = host_seconds(mach_absolute_time()) - host;
    if (since > 0.5 || since < -2.0) return -1;           /* stalled */
    double t = pos + since - g_latency, L = hx_length();
    return t - floor(t / L) * L;
}

const char *ao_info(void) { return g_line; }

void ao_list(void) {
    AudioDeviceID ids[MAXDEV], def = get_u32(kAudioObjectSystemObject, kAudioHardwarePropertyDefaultOutputDevice, kAudioObjectPropertyScopeGlobal);
    int n = list_devices(ids);
    for (int i = 0; i < n; i++) {
        int ch = out_channels(ids[i]);
        if (ch < 1) continue;
        char name[256];
        AudioObjectID sub[MAXDEV];
        get_text(ids[i], kAudioObjectPropertyName, name, sizeof name);
        int m = members(ids[i], sub);
        printf("%c %s  (%d ch, %.0f Hz, %.0f ms)", ids[i] == def ? '*' : ' ', name, ch, rate_of(ids[i]), latency_of(ids[i]) * 1000.0);
        for (int k = 0; k < m; k++) { get_text(sub[k], kAudioObjectPropertyName, name, sizeof name); printf("%s%s", k ? " + " : "  = ", name); }
        printf("\n");
    }
    printf("* = system default\n");
}
