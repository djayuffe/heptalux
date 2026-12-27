// HEPTALUX 40K. The ten lift and shaft scenes, their picture cut from the show's shaders, with a synth of their own:
// no files, no samples. Esc quits. --window for a window, --mute for silence.
#import <Cocoa/Cocoa.h>
#import <Metal/Metal.h>
#import <QuartzCore/QuartzCore.h>
#import <AudioToolbox/AudioToolbox.h>
#include <math.h>
#include "shader.h"

enum { RATE = 48000, FPS = 60, VOICES = 6, SCENES = 10, BEATS = 64 };
typedef struct { float res[2], time, st, beat, kick, snare, hat, bass, arp, lead, note, chord, chordBeats, bar, bpm, phase, scene, frame, trans, mouse[2], textLen, edr, jitter[2]; } U;

// id is the show's scene number less one: the shader reads it. Patterns are sixteenths: kick, snare, hat, bass, stab, lead.
typedef struct { const char *name; int id, bpm, key; signed char prog[4]; const char *p[6]; signed char tune[16]; } Scene;
#define X -99
static const Scene S[SCENES] = {
 {"HEPTALUX 40K  SHAFT BLOOM", 133, 160, 45, {0,-4,3,-2}, {"x...x...x...x...","....x.......x...","..x...x...x...xx","..0..0o...0..07o","x.....x.....x...","x..x..x..x..x.x."}, {24,X,26,27,X,24,19,X,15,19,22,X,17,22,26,X}},
 {"PATERNOSTER",   134, 164, 38, {0,5,0,-2},  {"x.......x.x.....","....x.......x...","x.xxx.xox.xxx.xo","0...3...5...7...","..x.....x.....x.","x.x...x.x...x..."}, {12,14,15,19,17,21,17,14,12,15,19,24,22,17,14,10}},
 {"COUNTERWEIGHT", 136, 156, 40, {0,-5,-4,-2},{"x.....x...x.....","........x.......","x.x.x.x.x.x.x.xo","0..0..0..o..0.7.","x.......x.......","x...x...x...x..."}, {12,X,15,7,X,10,8,15,14,X,10,X,19,22,26,X}},
 {"MELT",          137, 166, 42, {0,3,-2,5},  {"x..x..x.x..x..x.","....x.......x...","x.oxx.oxx.oxx.ox","0..0..o.0..0..7.","x..x..x.........","xx.x.x.xx.x.x.x."}, {24,19,22,27,22,19,22,17,26,29,24,20,17,24,19,12}},
 {"DEEP SHAFT",    135, 170, 40, {0,1,0,-2},  {"x...x...x...x...","....x.......x..x","xxxxoxxxxxxxoxxx","00.0.00.0o.0.01.","x.....x.....x...","..x...x...x...xx"}, {24,25,X,29,25,24,27,31,29,27,25,22,36,37,36,31}},
 {"HAMMER SHAFT",  138, 172, 40, {0,0,1,-2},  {"x...x...x...x...","....x.......x...","..o...o...o...o.",".00..00..00..01.","x.....x.....x...","x.xx.x.xx.x.x.x."}, {12,12,13,12,15,13,12,8,7,12,13,12,15,18,13,12}},
 {"RIFLED BORE",   139, 166, 38, {0,-4,0,6},  {"x.....x.x.x.....","....x.......x...","xxoxxxoxxxoxxxox","0.00.0o0.00.1.6.","x..x..x.....x.x.","x...x.x.x...x.x."}, {24,12,25,30,31,24,12,27,25,18,12,18,13,19,18,13}},
 {"IRIS GATE",     140, 178, 42, {0,3,1,-1},  {"x..x..x...x.x...","....x.......x..x","x.oxx.oxx.oxx.ox","000.000.000.0o01","x.......x.....x.","xxx.xx..xx.x.x.."}, {31,31,32,31,27,31,31,34,32,31,26,19,20,19,15,22}},
 {"SHRAPNEL",      141, 174, 37, {0,1,0,-5},  {"x.x...x.x.x...xx","....x.......x...","oxxxoxxxoxxxoxxx","0..0..0.00.0..11","x.x...x.........","xx.xx.xx.xx.x.x."}, {24,25,24,30,25,24,36,31,30,25,24,13,12,13,18,13}},
 {"GRINDER",       142, 160, 39, {0,0,-2,1},  {"x..xx...x..xx...","....x.......x...","x.x.o.x.x.x.o.xx","0000.0000.0000.6","x...x...x.x.....","x.x.x.x...x.x.x."}, {24,30,31,25,24,19,18,13,12,13,18,19,12,13,24,25}},
};
static const float TOP[VOICES] = {.95f, .62f, .20f, .42f, .20f, .17f};
static const int ROLE[VOICES] = {1, 2, 3, 5, 6, 7};

typedef struct { float t; int v, note; } Ev;
typedef struct { id<MTLBuffer> info, ev; double start, dur; } Part;
static int16_t *pcm; static long frames;
static Part D[SCENES];
static double total;

static double secs(int s) { return BEATS * 60.0 / S[s].bpm; }
static float hz(int n) { return 440.f * powf(2.f, (n - 69) / 12.f); }

// One hit added into the mix: driven, short, nothing kept.
static void hit(float *mix, long at, int v, int note, float len) {
    long n = (long)((v == 0 ? .34f : v == 1 ? .22f : v == 2 ? .06f : len) * RATE); if (at + n > frames) n = frames - at;
    float f = hz(note), a = 0, b = 0, c = 0, lp = 0, last = 0; unsigned r = 22222u + (unsigned)at;
    for (long i = 0; i < n; i++) {
        float t = (float)i / RATE, end = fminf(1.f, (float)(n - i) / 200.f), x; r = r * 196314165u + 907633515u; float noise = (int)r * (1.f / 2147483648.f);
        if (v == 0) { a += (46 + 260 * expf(-t * 45)) / RATE; x = tanhf(4.f * (sinf(6.2831853f * a) * expf(-t * 7) + noise * expf(-t * 300) * .6f)); }
        else if (v == 1) { a += (185 + 90 * expf(-t * 50)) / RATE; float h = noise - last; last = noise; x = tanhf(3.f * (sinf(6.2831853f * a) * expf(-t * 24) * .7f + h * expf(-t * 17) * .8f)); }
        else if (v == 2) { float h = noise - last; last = noise; x = h * .6f * expf(-t * 90); }
        else {
            a += f / RATE; b += f * (v == 4 ? 1.498f : 1.007f) / RATE; c += f * (v == 4 ? 2.003f : .5f) / RATE;
            x = 2 * (a - floorf(a)) - 1 + 2 * (b - floorf(b)) - 1 + (v == 4 ? 2 * (c - floorf(c)) - 1 : (c - floorf(c) < .5f ? .8f : -.8f));
            x = tanhf(x * (v == 3 ? 3.5f : 2.2f)); float cut = v == 3 ? .04f + .3f * expf(-t * 14) : v == 4 ? .25f : .5f; lp += cut * (x - lp); x = lp * fminf(1.f, t * 300) * (v == 4 ? expf(-t * 8) : 1.f);
        }
        float g = x * TOP[v] * end, pan = v == 2 ? .35f : v == 4 ? -.3f : v == 5 ? .25f : 0.f;
        mix[2 * (at + i)] += g * (1 - pan); mix[2 * (at + i) + 1] += g * (1 + pan);
        if (v == 5 && at + i + RATE / 5 < frames) mix[2 * (at + i + RATE / 5) + 1] += g * .35f;            // one echo
    }
}

// Writes the whole soundtrack, and for every scene the tables the shader reads: what each voice plays now and next.
static void compose(id<MTLDevice> dev) {
    total = 0; for (int s = 0; s < SCENES; s++) { D[s].start = total; D[s].dur = secs(s); total += D[s].dur; }
    frames = (long)(total * RATE) + RATE; float *mix = calloc((size_t)frames * 2, sizeof(float));
    for (int s = 0; s < SCENES; s++) {
        const Scene *sc = &S[s]; double step = 15.0 / sc->bpm; static Ev ev[2048]; int n = 0;
        for (int r = 0; r < BEATS * 4; r++) {
            int bar = r / 16, st = r % 16, root = sc->key + sc->prog[bar % 4]; float t = (float)(r * step);
            for (int v = 0; v < VOICES; v++) {
                char ch = sc->p[v][st]; int note = 0;
                if (bar < 2 && v > 3) continue;                                                          // two bars to come in
                if (bar == 11 && v < 1) continue;                                                        // and one without the kick
                if (v == 1 && bar % 8 == 7 && st >= 12) ch = 'x';                                        // fill
                if (ch == '.') continue;
                if (v == 3) note = root + (ch == 'o' ? 12 : ch - '0') - 12;
                else if (v == 4) note = root + 12;
                else if (v == 5) { int q = sc->tune[(r / 2) % 16]; if (q == X) continue; note = sc->key + q + (bar >= 12 ? 24 : 12); if (note > 88) note -= 12; }
                else note = 60;
                ev[n++] = (Ev){t, v, note};
                hit(mix, (long)((D[s].start + t) * RATE), v, v == 2 && ch == 'o' ? 61 : note, (float)(step * (v == 4 ? 3 : v == 5 ? 1.8 : 1.3)));
            }
        }
        int rows = (int)(D[s].dur * FPS) + 1, stride = 1 + 2 * VOICES;
        D[s].info = [dev newBufferWithLength:(size_t)(2 + rows * stride) * 16 options:MTLResourceStorageModeShared];
        D[s].ev = [dev newBufferWithLength:(size_t)n * 16 options:MTLResourceStorageModeShared];
        float *in = D[s].info.contents, *e = D[s].ev.contents;
        in[0] = FPS; in[1] = (float)rows; in[2] = VOICES; in[3] = (float)n; in[4] = (float)rows; in[5] = (float)D[s].dur;
        for (int i = 0; i < n; i++) { e[4 * i] = ev[i].t; e[4 * i + 1] = (float)ev[i].v; e[4 * i + 2] = (float)ev[i].note; e[4 * i + 3] = (float)(ev[i].v + 1) + ROLE[ev[i].v] / 256.f; }
        for (int row = 0; row < rows; row++) {
            float t = (float)row / FPS, *h = in + 4 * (2 + row * stride); int head = 0; while (head < n && ev[head].t <= t) head++;
            h[0] = (float)(t / step); h[1] = (float)head; h[2] = 1; h[3] = (float)sc->bpm;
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
    pcm = malloc((size_t)frames * 4);
    for (long i = 0; i < frames * 2; i++) pcm[i] = (int16_t)(32000.f * tanhf(mix[i] * .42f));
    free(mix);
}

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
    id<MTLComputePipelineState> prepare; id<MTLRenderPipelineState> sky, block, skin, text;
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
    sky = [self pipe:lib v:@"vs_full" f:@"fs_sky" blend:NO]; block = [self pipe:lib v:@"vs_mf_block" f:@"fs_mf_mesh" blend:NO];
    skin = [self pipe:lib v:@"vs_mf_skin" f:@"fs_mf_mesh" blend:NO]; text = [self pipe:lib v:@"vs_full" f:@"fs_text" blend:YES];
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
        int s = 0; while (s < SCENES - 1 && now >= D[s + 1].start) s++;
        NSUInteger w = drawable.texture.width, h = drawable.texture.height;
        if (!color || color.width != w || color.height != h) {
            MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float width:w height:h mipmapped:NO];
            d.textureType = MTLTextureType2DMultisample; d.sampleCount = 4; d.usage = MTLTextureUsageRenderTarget; d.storageMode = MTLStorageModeMemoryless; color = [dev newTextureWithDescriptor:d];
            d.pixelFormat = MTLPixelFormatDepth32Float; depth = [dev newTextureWithDescriptor:d];
        }
        U u = {0}; u.res[0] = (float)w; u.res[1] = (float)h; u.st = (float)(now - D[s].start); u.time = (float)D[s].dur; u.beat = u.st * S[s].bpm / 60.f; u.bpm = (float)S[s].bpm; u.scene = (float)S[s].id; u.textLen = (float)strlen(S[s].name);
        int var = S[s].id - 133;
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
        [e setDepthStencilState:z]; [e setRenderPipelineState:block]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 * 9 * 6 instanceCount:var == 4 ? 1024 : 4096];
        if (var == 4) { [e setRenderPipelineState:skin]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:256 * 192 * 6]; }
        [e setRenderPipelineState:text]; [e setDepthStencilState:back]; [e setFragmentBytes:S[s].name length:strlen(S[s].name) atIndex:1]; [e drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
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
            else if (!strcmp(argv[i], "--part") && i + 1 < argc) { int p = atoi(argv[++i]) - 1; if (p >= 0 && p < SCENES) intro->only = p; }
        }
        NSApp.delegate = intro; [NSApp run];
    }
}
