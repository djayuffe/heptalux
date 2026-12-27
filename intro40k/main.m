// HEPTALUX 40K. A cracktro in twelve parts: the lift and shaft scenes cut from the show's shaders, two massive ones of its
// own, and a psytrance synth:
// no files, no samples. Esc quits. --window for a window, --mute for silence.
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <AudioToolbox/AudioToolbox.h>
#include <math.h>
#include "shader.h"

enum { RATE = 48000, FPS = 60, VOICES = 6, PARTS = 12, BEATS = 48, BPM = 145 };
typedef struct { float res[2], time, st, beat, kick, snare, hat, bass, arp, lead, note, chord, chordBeats, bar, bpm, phase, scene, frame, trans, mouse[2], textLen, edr, jitter[2]; } U;

// id - 133 picks the picture. what: which players are in (bits below).
enum { KICK = 1, BASS = 2, CLAP = 4, HATS = 8, ACID = 16, ARP = 32, PAD = 64, LEAD = 128, RISE = 256 };
typedef struct { const char *name; int id, what; } Scene;
static const Scene SC[PARTS] = {
 {"HEPTALUX 40K  SHAFT BLOOM", 133, ARP|PAD|HATS|RISE},
 {"PATERNOSTER",   134, KICK|BASS|HATS|ARP},
 {"COLOSSUS",      144, KICK|BASS|CLAP|HATS|ACID|PAD|RISE},
 {"COUNTERWEIGHT", 136, KICK|BASS|CLAP|HATS|ACID|ARP},
 {"MELT",          137, PAD|ARP|LEAD|RISE},
 {"DEEP SHAFT",    135, KICK|BASS|CLAP|HATS|LEAD|ARP},
 {"MEGALOPOLIS",   143, KICK|BASS|CLAP|HATS|ACID|LEAD|PAD},
 {"HAMMER SHAFT",  138, KICK|BASS|CLAP|HATS|ACID},
 {"IRIS GATE",     140, KICK|BASS|HATS|ACID|ARP|RISE},
 {"SHRAPNEL",      141, PAD|LEAD|ARP|RISE},
 {"RIFLED BORE",   139, KICK|BASS|CLAP|HATS|ACID|LEAD|ARP|PAD},
 {"GRINDER",       142, KICK|BASS|CLAP|HATS|ACID|LEAD|ARP|PAD},
};
static const int ROLE[VOICES] = {1, 2, 3, 5, 6, 7};

typedef struct { float t; int v, note; } Ev;
typedef struct { id<MTLBuffer> info, ev; double start, dur; } Part;
static int16_t *pcm; static long frames;
static Part D[PARTS];
static double total;
static float *bus, *send;

static float hz(float n) { return 440.f * powf(2.f, (n - 69) / 12.f); }
static float saw(float x) { return 2 * (x - floorf(x)) - 1; }

enum { K, B, CL, HH, OH, AC, AR, PD, LD, ROLL, RISER, CRASH };
// One note into the mix. duck: the kick pushes everything else down at the start of every beat.
static void play(int kind, double at, float len, float note, float amp, float pan, float cut, int duck) {
    long s0 = (long)(at * RATE), n = (long)(len * RATE); if (s0 + n > frames) n = frames - s0;
    if (!(SC[(int)((at + .001) / (BEATS * 60.0 / BPM))].what & KICK) && kind != CRASH) amp *= 2.6f;     // breakdowns: no kick to carry them
    float f = hz(note), ph[7] = {0}, low = 0, band = 0, last = 0, beat = RATE * 60.f / BPM; unsigned r = 22222u + (unsigned)s0;
    for (long i = 0; i < n; i++) {
        float t = (float)i / RATE, u = (float)i / n, x = 0, fc = 0, q = 0; r = r * 196314165u + 907633515u; float noise = (int)r * (1.f / 2147483648.f);
        float hp = noise - last; last = noise;
        if (kind == K) { ph[0] += (47 + 190 * expf(-t * 60) + 900 * expf(-t * 600)) / RATE; x = tanhf(2.6f * sinf(6.2831853f * ph[0]) * expf(-t * 6.5f)) + noise * .35f * expf(-t * 500); }
        else if (kind == CL) { float e = expf(-t * 14) * (t < .03f ? .4f + .6f * (fmodf(t, .01f) < .004f) : 1); ph[0] += 190.f / RATE; x = hp * e * .8f + sinf(6.2831853f * ph[0]) * expf(-t * 30) * .5f; }
        else if (kind == HH) x = hp * expf(-t * 120) * .7f;
        else if (kind == OH) x = hp * expf(-t * 16) * .55f;
        else if (kind == B) { ph[0] += f / RATE; x = saw(ph[0]); fc = 90 + 2400 * expf(-t * 38); q = .55f; }
        else if (kind == AC) { ph[0] += f / RATE; x = saw(ph[0]) * .7f + (ph[0] - floorf(ph[0]) < .5f ? .4f : -.4f); fc = 180 + cut * expf(-t * 11); q = .12f; }
        else if (kind == AR) { ph[0] += f / RATE; x = ph[0] - floorf(ph[0]) < .25f + .2f * sinf((float)at * 2) ? .7f : -.3f; x *= expf(-t * 14); }
        else if (kind == PD || kind == LD) { for (int k = 0; k < 7; k++) { ph[k] += f * (1 + (k - 3) * (kind == PD ? .0052f : .0037f)) / RATE; x += saw(ph[k] + k * .37f); } x *= .22f; fc = kind == PD ? 500 + cut * u : 1200 + 5000 * expf(-t * 4); q = .7f; x *= fminf(1.f, t * (kind == PD ? 4 : 200)) * fminf(1.f, (1 - u) * (kind == PD ? 4 : 12)); }
        else if (kind == ROLL) x = hp * expf(-t * 30) * .7f;
        else if (kind == RISER) { ph[0] += (200 + 2600 * u * u) / RATE; x = hp * u * u * .7f + saw(ph[0]) * u * .2f; }
        else x = hp * expf(-t * 2.2f) * .6f;
        if (fc > 0) { float g = 2 * sinf(3.14159265f * fminf(fc, 7600.f) / RATE); low += g * band; band += g * (x - low - q * band); x = kind == AC ? tanhf((low + band * .6f) * 2.5f) * .7f : low; if (kind == B) x = tanhf(x * 2.4f) * fminf(1.f, t * 900) * fminf(1.f, (1 - u) * 14); }
        if (duck) { float b = fmodf((float)(s0 + i), beat) / beat; x *= b < .5f ? .12f + .88f * b * 2 : 1; }
        x *= amp * fminf(1.f, (n - i) / 100.f);
        bus[2 * (s0 + i)] += x * (1 - pan); bus[2 * (s0 + i) + 1] += x * (1 + pan);
        if (kind == AC || kind == AR || kind == LD || kind == CL) { send[2 * (s0 + i)] += x * (1 - pan); send[2 * (s0 + i) + 1] += x * (1 + pan); }
    }
}

// Writes the whole track, and for every part the tables the shader reads: what each voice plays now and next.
static void compose(id<MTLDevice> dev) {
    const double beat = 60.0 / BPM, step = beat / 4; total = PARTS * BEATS * beat;
    frames = (long)(total * RATE) + RATE; bus = calloc((size_t)frames * 2, sizeof(float)); send = calloc((size_t)frames * 2, sizeof(float));
    static const int ROOT[4] = {0, 0, 1, -2}, PHR[8] = {0, 1, 4, 5, 7, 8, 12, 13}, HOOK[16] = {12, 19, 13, 19, 12, 20, 19, 16, 12, 24, 13, 19, 20, 19, 16, 13};
    for (int s = 0; s < PARTS; s++) {
        int what = SC[s].what; static Ev ev[2048]; int n = 0; D[s].start = s * BEATS * beat; D[s].dur = BEATS * beat;
        #define EV(voice, nt) ev[n++] = (Ev){(float)(r * step), voice, nt}
        for (int r = 0; r < BEATS * 4; r++) {
            double at = D[s].start + r * step; int bar = r / 16, st = r % 16, root = 40 + ROOT[bar / 2 % 4], last = bar >= 10;
            int kick = (what & KICK) && !(last && (what & RISE) && st >= 8 && bar == 11), in = bar >= 2;
            if (kick && st % 4 == 0) { play(K, at, .36f, 36, .95f, 0, 0, 0); EV(0, 36); }
            if ((what & BASS) && st % 4) { int nt = root - 12 + (st == 15 && bar % 2 ? 12 : st == 7 && bar % 4 == 3 ? 1 : 0); play(B, at, (float)step * .92f, nt, .50f, 0, 0, 0); EV(3, nt); }
            if ((what & CLAP) && st % 8 == 4) { play(CL, at, .25f, 60, .42f, 0, 0, 0); EV(1, 60); }
            if (what & HATS) { if (st % 4 == 2) { play(OH, at, .2f, 60, .22f, .2f, 0, 0); EV(2, 61); } else if (in) { play(HH, at, .04f, 60, st % 2 ? .16f : .08f, -.3f, 0, 0); if (st % 2) EV(2, 60); } }
            if ((what & ACID) && in && ((0xB6DD >> (st + bar % 2)) & 1)) { int nt = root + PHR[(st * 5 + bar % 4 * 3) % 8] + (st % 7 == 3 ? 12 : 0); play(AC, at, (float)step * (st % 3 ? .9f : 1.8f), nt, .20f, st % 2 ? .35f : -.35f, 500 + 5200 * (.5f - .5f * cosf((r % 128) * 6.2831853f / 128)), kick); EV(4, nt); }
            if (what & ARP) { static const int ch[4] = {0, 7, 12, 15}; int nt = root + 24 + ch[r % 4] + (r % 32 >= 24 ? 12 : 0); play(AR, at, .12f, nt, .105f, r % 8 < 4 ? .7f : -.7f, 0, kick); if (!(what & ACID) && r % 2 == 0) EV(4, nt); }
            if ((what & PAD) && st == 0 && bar % 2 == 0) for (int k = 0; k < 3; k++) play(PD, at, (float)beat * 8, root + 12 + (k == 0 ? 0 : k == 1 ? 7 : 15), .13f, (k - 1) * .6f, 2600, kick);
            if ((what & LEAD) && in && st % 2 == 0 && (st != 6 || bar % 2)) { int nt = root + 12 + HOOK[(r / 2 + (bar >= 8 ? 8 : 0)) % 16]; play(LD, at, (float)step * 1.7f, nt, .24f, 0, 0, kick); EV(5, nt); }
            if ((what & RISE) && bar >= 10) { int div = bar == 10 ? 4 : st < 8 ? 2 : 1; if (r % div == 0) { play(ROLL, at, .09f, 60, .14f + .2f * (r - 160) / 32.f, 0, 0, 0); if (!(what & CLAP)) EV(1, 60); } if (bar == 10 && st == 0) play(RISER, at, (float)beat * 8, 60, .3f, 0, 0, 0); }
            if (r == 0 && s) play(CRASH, at, 1.6f, 60, .4f, 0, 0, 0);
        }
        int rows = (int)(D[s].dur * FPS) + 1, stride = 1 + 2 * VOICES;
        D[s].info = [dev newBufferWithLength:(size_t)(2 + rows * stride) * 16 options:MTLResourceStorageModeShared];
        D[s].ev = [dev newBufferWithLength:(size_t)(n + 1) * 16 options:MTLResourceStorageModeShared];
        float *in = D[s].info.contents, *e = D[s].ev.contents;
        in[0] = FPS; in[1] = (float)rows; in[2] = VOICES; in[3] = (float)n; in[4] = (float)rows; in[5] = (float)D[s].dur;
        for (int i = 0; i < n; i++) { e[4 * i] = ev[i].t; e[4 * i + 1] = (float)ev[i].v; e[4 * i + 2] = (float)ev[i].note; e[4 * i + 3] = (float)(ev[i].v + 1) + ROLE[ev[i].v] / 256.f; }
        for (int row = 0; row < rows; row++) {
            float t = (float)row / FPS, *h = in + 4 * (2 + row * stride); int head = 0; while (head < n && ev[head].t <= t) head++;
            h[0] = (float)(t / step); h[1] = (float)head; h[2] = 1; h[3] = BPM;
            for (int v = 0; v < VOICES; v++) {
                int lastI = -1, nextI = -1, count = 0;
                for (int i = 0; i < head; i++) if (ev[i].v == v) { lastI = i; count++; }
                for (int i = head; i < n; i++) if (ev[i].v == v) { nextI = i; break; }
                float *now = h + 4 + 8 * v, *nx = now + 4, since = lastI < 0 ? 99.f : t - ev[lastI].t; int cur = lastI < 0 ? 0 : ev[lastI].note;
                now[0] = lastI < 0 ? 0 : hz(cur); now[1] = since < .3f ? 1 : 0; now[2] = (float)(v + 1); now[3] = since;
                nx[0] = nextI < 0 ? 99.f : ev[nextI].t - t; nx[1] = nextI < 0 ? 0 : (float)ev[nextI].note; nx[2] = (float)cur; nx[3] = (float)count;
            }
        }
    }
    // ping-pong echo three sixteenths long, then a soft ceiling
    long d = (long)(step * 3 * RATE);
    for (long i = d; i < frames; i++) { send[2 * i] += .46f * send[2 * (i - d) + 1]; send[2 * i + 1] += .46f * send[2 * (i - d)]; }
    pcm = malloc((size_t)frames * 4);
    for (long i = 0; i < frames * 2; i++) pcm[i] = (int16_t)(32000.f * tanhf((bus[i] + (i >= d * 2 ? .30f * send[i - d * 2] : 0)) * .80f));
    free(bus); free(send);
}

static const char *SCROLL = "          HEPTALUX 40K ... CRACKED, TRAINED AND PACKED FOR APPLE SILICON ... FORTY KILOBYTES, NO SAMPLES, NO FILES, "
    "EVERY NOTE AND EVERY BLOCK IS CALCULATED WHILE YOU WATCH ... PSYTRANCE AT 145 BPM ... GREETINGS TO FARBRAUSCH, FAIRLIGHT, FUTURE CREW, "
    "THE BLACK LOTUS, CENSOR, BOOZE DESIGN AND EVERYONE WHO STILL MAKES DEMOS ... PRESS ESC TO QUIT ... WRAP ...          ";
static long played;
static void fill(void *u, AudioQueueRef q, AudioQueueBufferRef b) {
    (void)u; int16_t *o = b->mAudioData; long n = b->mAudioDataBytesCapacity / 4;
    for (long i = 0; i < n; i++, played++) { long p = played % (long)(total * RATE); o[2 * i] = pcm[2 * p]; o[2 * i + 1] = pcm[2 * p + 1]; }
    b->mAudioDataByteSize = (UInt32)n * 4; AudioQueueEnqueueBuffer(q, b, 0, NULL);
}

@interface Window : NSWindow
@end
@implementation Window
- (BOOL)canBecomeKeyWindow { return YES; }
- (void)keyDown:(NSEvent *)e { if (e.keyCode == 53) [NSApp terminate:nil]; }
@end

@interface Intro : NSObject <NSApplicationDelegate> {
@public BOOL windowed, muted; int only;
    id<MTLDevice> dev; id<MTLCommandQueue> queue; CAMetalLayer *layer; Window *win;
    id<MTLComputePipelineState> prepare; id<MTLRenderPipelineState> sky, block, skin, text, mass;
    id<MTLDepthStencilState> back, z; id<MTLBuffer> frame, dummy; id<MTLTexture> color, depth;
    AudioQueueRef aq; CFTimeInterval t0;
}
@end
@implementation Intro
- (id<MTLRenderPipelineState>)pipe:(id<MTLLibrary>)lib v:(NSString *)v f:(NSString *)f blend:(BOOL)blend {
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.vertexFunction = [lib newFunctionWithName:v]; d.fragmentFunction = [lib newFunctionWithName:f];
    d.colorAttachments[0].pixelFormat = MTLPixelFormatRGBA16Float; d.depthAttachmentPixelFormat = MTLPixelFormatDepth32Float; d.rasterSampleCount = 4;
    if (blend) { d.colorAttachments[0].blendingEnabled = YES; d.colorAttachments[0].sourceRGBBlendFactor = MTLBlendFactorSourceAlpha; d.colorAttachments[0].destinationRGBBlendFactor = MTLBlendFactorOneMinusSourceAlpha; }
    NSError *err = nil; id<MTLRenderPipelineState> p = [dev newRenderPipelineStateWithDescriptor:d error:&err];
    if (!p) { fprintf(stderr, "%s\n", err.localizedDescription.UTF8String); exit(1); }
    return p;
}
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    dev = MTLCreateSystemDefaultDevice(); queue = [dev newCommandQueue];
    NSError *err = nil;
    NSString *source = [[NSString alloc] initWithBytes:shader_metal length:shader_metal_len encoding:NSUTF8StringEncoding];
    id<MTLLibrary> lib = [dev newLibraryWithSource:source options:nil error:&err];
    if (!lib) { fprintf(stderr, "%s\n", err.localizedDescription.UTF8String); exit(1); }
    sky = [self pipe:lib v:@"vs_full" f:@"fs_skyx" blend:NO]; mass = [self pipe:lib v:@"vs_mass" f:@"fs_mass" blend:NO]; block = [self pipe:lib v:@"vs_mf_block" f:@"fs_mf_mesh" blend:NO];
    skin = [self pipe:lib v:@"vs_mf_skin" f:@"fs_mf_mesh" blend:NO]; text = [self pipe:lib v:@"vs_full" f:@"fs_fx" blend:YES];
    prepare = [dev newComputePipelineStateWithFunction:[lib newFunctionWithName:@"mf_prepare"] error:&err];
    MTLDepthStencilDescriptor *ds = [MTLDepthStencilDescriptor new];
    back = [dev newDepthStencilStateWithDescriptor:ds]; ds.depthCompareFunction = MTLCompareFunctionLess; ds.depthWriteEnabled = YES; z = [dev newDepthStencilStateWithDescriptor:ds];
    frame = [dev newBufferWithLength:512 options:MTLResourceStorageModePrivate]; dummy = [dev newBufferWithLength:1024 options:MTLResourceStorageModeShared];
    compose(dev);

    NSScreen *screen = NSScreen.mainScreen;
    NSRect r = windowed ? NSMakeRect(100, 100, 1280, 720) : screen.frame;
    win = [[Window alloc] initWithContentRect:r styleMask:windowed ? NSWindowStyleMaskTitled : NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:NO];
    layer = [CAMetalLayer layer]; layer.device = dev; layer.pixelFormat = MTLPixelFormatRGBA16Float; layer.contentsScale = screen.backingScaleFactor;
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceExtendedLinearSRGB); layer.colorspace = cs; CGColorSpaceRelease(cs);
    layer.wantsExtendedDynamicRangeContent = YES;
    NSView *view = [[NSView alloc] initWithFrame:NSMakeRect(0, 0, r.size.width, r.size.height)]; view.layer = layer; view.wantsLayer = YES; win.contentView = view;
    CGFloat k = screen.backingScaleFactor; layer.drawableSize = CGSizeMake(r.size.width * k, r.size.height * k);
    if (!windowed) { win.level = NSMainMenuWindowLevel + 1; [NSCursor hide]; }
    [win makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];

    if (only >= 0) t0 = D[only].start;
    played = (long)((only >= 0 ? D[only].start : 0) * RATE);
    AudioStreamBasicDescription f = {RATE, kAudioFormatLinearPCM, kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked, 4, 1, 4, 2, 16, 0};
    if (!muted && AudioQueueNewOutput(&f, fill, NULL, NULL, NULL, 0, &aq) == noErr) {
        for (int i = 0; i < 3; i++) { AudioQueueBufferRef b; AudioQueueAllocateBuffer(aq, 4096, &b); fill(NULL, aq, b); }
        AudioQueueStart(aq, NULL);
    }
    t0 = CACurrentMediaTime() - (only >= 0 ? D[only].start : 0);
    NSTimer *timer = [NSTimer timerWithTimeInterval:1.0 / 240 target:self selector:@selector(draw) userInfo:nil repeats:YES];
    [NSRunLoop.mainRunLoop addTimer:timer forMode:NSRunLoopCommonModes];
}
// nextDrawable waits for the display, so the picture runs at its refresh rate.
- (void)draw {
    @autoreleasepool {
        id<CAMetalDrawable> drawable = [layer nextDrawable]; if (!drawable) return;
        double now = CACurrentMediaTime() - t0;
        AudioTimeStamp ts; if (aq && AudioQueueGetCurrentTime(aq, NULL, &ts, NULL) == noErr && ts.mSampleTime >= 0) now = ts.mSampleTime / RATE + (only >= 0 ? D[only].start : 0);
        now = fmod(now, total);
        int s = 0; while (s < PARTS - 1 && now >= D[s + 1].start) s++;
        NSUInteger w = drawable.texture.width, h = drawable.texture.height;
        if (!color || color.width != w || color.height != h) {
            MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float width:w height:h mipmapped:NO];
            d.textureType = MTLTextureType2DMultisample; d.sampleCount = 4; d.usage = MTLTextureUsageRenderTarget; d.storageMode = MTLStorageModeMemoryless; color = [dev newTextureWithDescriptor:d];
            d.pixelFormat = MTLPixelFormatDepth32Float; depth = [dev newTextureWithDescriptor:d];
        }
        U u = {0}; u.res[0] = (float)w; u.res[1] = (float)h; u.st = (float)(now - D[s].start); u.time = (float)D[s].dur; u.beat = u.st * BPM / 60.f; u.bpm = BPM; u.frame = (float)now; u.chord = (float)strlen(SCROLL); u.scene = (float)SC[s].id; u.textLen = (float)strlen(SC[s].name);
        int var = SC[s].id - 133;
        id<MTLCommandBuffer> cb = [queue commandBuffer];
        id<MTLComputeCommandEncoder> c = [cb computeCommandEncoder];
        [c setComputePipelineState:prepare]; [c setBytes:&u length:sizeof u atIndex:0]; [c setBuffer:frame offset:0 atIndex:1];
        [c setBuffer:dummy offset:0 atIndex:5]; [c setBuffer:D[s].info offset:0 atIndex:6]; [c setBuffer:D[s].ev offset:0 atIndex:7];
        [c dispatchThreads:MTLSizeMake(1, 1, 1) threadsPerThreadgroup:MTLSizeMake(1, 1, 1)]; [c endEncoding];
        MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
        rp.colorAttachments[0].texture = color; rp.colorAttachments[0].resolveTexture = drawable.texture; rp.colorAttachments[0].loadAction = MTLLoadActionClear; rp.colorAttachments[0].storeAction = MTLStoreActionMultisampleResolve;
        rp.depthAttachment.texture = depth; rp.depthAttachment.loadAction = MTLLoadActionClear; rp.depthAttachment.clearDepth = 1.0; rp.depthAttachment.storeAction = MTLStoreActionDontCare;
        id<MTLRenderCommandEncoder> e = [cb renderCommandEncoderWithDescriptor:rp];
        [e setVertexBytes:&u length:sizeof u atIndex:0]; [e setFragmentBytes:&u length:sizeof u atIndex:0];
        [e setVertexBuffer:frame offset:0 atIndex:10]; [e setFragmentBuffer:frame offset:0 atIndex:10];
        [e setRenderPipelineState:sky]; [e setDepthStencilState:back]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [e setDepthStencilState:z];
        if (var >= 10) { [e setRenderPipelineState:mass]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:36 instanceCount:16384]; }
        else { [e setRenderPipelineState:block]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 * 9 * 6 instanceCount:var == 4 ? 1024 : 4096]; }
        if (var == 4) { [e setRenderPipelineState:skin]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:256 * 192 * 6]; }
        [e setRenderPipelineState:text]; [e setDepthStencilState:back]; [e setFragmentBytes:SC[s].name length:strlen(SC[s].name) atIndex:1]; [e setFragmentBytes:SCROLL length:strlen(SCROLL) atIndex:2]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        [e endEncoding];
        [cb presentDrawable:drawable]; [cb commit];
    }
}
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        [NSApplication sharedApplication]; [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        Intro *intro = [Intro new]; intro->only = -1;
        for (int i = 1; i < argc; i++) {
            if (!strcmp(argv[i], "--window")) intro->windowed = YES;
            else if (!strcmp(argv[i], "--mute")) intro->muted = YES;
            else if (!strcmp(argv[i], "--part") && i + 1 < argc) { int p = atoi(argv[++i]) - 1; if (p >= 0 && p < PARTS) intro->only = p; }
        }
        NSApp.delegate = intro; [NSApp run];
    }
}
