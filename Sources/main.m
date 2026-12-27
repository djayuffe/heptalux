// HEPTALUX host: window, Metal frame graph, audio, input. Built with -fobjc-arc.
#import <AppKit/AppKit.h>
#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>
#import <QuartzCore/QuartzCore.h>
#include "AudioOut.h"
#include "Synth.h"
#include "Modules.h"
#include "Names.h"
#include <math.h>

// Mirrors `struct U` in 00_Common.metal: 26 packed floats.
typedef struct {
    float resX, resY, time, sceneTime;
    float beat, kick, snare, hat;
    float bass, arp, lead, note;
    float chord, chordBeats, bar, bpm;
    float phase, scene, frame, trans;
    float mouseX, mouseY, textLen, edr;
    float jitterX, jitterY;
} Uniforms;
_Static_assert(sizeof(Uniforms) == 104, "Uniforms must match the shader");

enum { kAgents = 1 << 20, kTrailW = 1280, kTrailH = 720, kBloom = 6, kSilk = 1 << 20, kSkinW = 1024, kSkinH = 384, kReact = 6, kInkW = 512, kInkH = 288,
       kJacobi = 16, SC_MYCO = 3, SC_INK = 8, SC_STORM = 13, SC_PRISM = 4, SC_SNOW = 10, SC_SKIN = 17, SC_LASER = 18, SC_SOAP = 21, kFlakes = 9000,
       kPhotons = 1 << 20, kPhotonMap = 512, kBeams = 42, kHazeW = 640, kHazeH = 360, SC_LAST = HX_LAST, HX_AIRDROP = 131, SC_REEF = 6, SC_KNOT = 23, SC_QUANTUM = 24,
       kLines = 160, kLineLen = 4096, kQW = 768, kQH = 432, kQSteps = 12, SC_FERRO = 1, SC_TUNNEL = 11, SC_NORD = 10, SC_SOLAR = 14, kOrb = 512,
       kLandW = 1024, kLandH = 768, kLandSteps = 1500, kSmokeW = 96, kSmokeH = 40, kSmokeD = 88, SC_ECHO = 27, SC_TRUTH = 28, SC_CHIMERA = 29,
       SC_MELT = 30, kEchoW = 768, kEchoH = 432, kEchoSteps = 640, kMelt = 96, kDyeW = 1920, kDyeH = 1080, SC_STORM2 = 33, kSun = 96, kSunCells = 1024,
       kSunPlasma = 384 * 1024, kSunLines = 192, SC_CONCRETE = 31, kCityW = 224, kCityH = 40, kCityD = 128, SC_TAILS = 39, SC_WAY = 40, SC_NORTH = 42,
       SC_TYPE = 45, SC_RAIN = 46, SC_HARP = 48, SC_ENDINGS = 50, kComets = 3072, kTail = 128, kWayW = 448, kWayH = 104 };
static const double kMaxPixels = 3840.0 * 2400.0;
// Render quality ladder: first resolution, then samples per pixel. Each sample is a full render at
// its own sub-pixel offset and its own instant inside the shutter: antialiasing and motion blur in one.
typedef struct { double scale; int spp; } Quality;
static const Quality kLadder[] = {{.33, 1}, {.40, 1}, {.47, 1}, {.54, 1}, {.61, 1}, {.68, 1}, {.76, 1}, {.84, 1}, {.92, 1}, {1, 1}, {1, 2}, {1, 3}, {1, 4}, {1, 6}, {1, 8}};
enum { kLevels = sizeof kLadder / sizeof kLadder[0], kStart = 5 };  // scale is relative to the display's own pixels
static double ladderCost(int i) { return kLadder[i].scale * kLadder[i].scale * kLadder[i].spp; }

static int sceneAt(double t) {                               // a slot, not an id
    int i = 0;
    while (i < HX_SHOW - 1 && t >= hx_scene_start(i + 1)) i++;
    return i;
}

static void die(NSString *s) {
    fprintf(stderr, "%s\n", s.UTF8String);
    exit(1);
}

#pragma mark - Renderer

@interface Renderer : NSObject
@property(nonatomic, readonly) id<MTLDevice> device;
@property(nonatomic, copy) NSString *info;                 // shown instead of the title when set
@property(nonatomic) double scale, shutter, headroom, rate;  // shutter in seconds; headroom > 1 = EDR
@property(nonatomic) int samples;
@property(nonatomic) double *laps;  // when set: run compute, scene and post one at a time and store each GPU time
@property(nonatomic, readonly) int width, height;
- (instancetype)initWithDevice:(id<MTLDevice>)device resources:(NSString *)path;
- (NSString *)reload;  // nil on success, otherwise the compiler's message
- (id<MTLCommandBuffer>)commandBuffer;
- (id<MTLCommandBuffer>)encode:(id<MTLCommandBuffer>)cb pass:(MTLRenderPassDescriptor *)pass outW:(int)w outH:(int)h
          time:(double)t mouseX:(float)mx mouseY:(float)my simSteps:(int)steps;
@end

@implementation Renderer {
    id<MTLCommandQueue> _queue;
    NSString *_path;
    id<MTLRenderPipelineState> _scene[HX_SCENES], _storm, _snow, _ribbon, _knot, _loops, _truths, _streak, _field, _post, _postEDR;
    id<MTLComputePipelineState> _agents, _diffuse, _down, _up;
    id<MTLComputePipelineState> _photon, _resolve, _beam, _haze, _react, _cone[4], _meter[2], _echo[4], _cast, _chimera[3], _melt, _trace, _quantum[4], _orbStep[2][2], _orbShow, _sunTrace, _erode, _landShow, _sky[2], _smoke[4], _ink[5];
    id<MTLComputePipelineState> _sun[11], _city[2], _tailK[2], _way;
    id<MTLRenderPipelineState> _tails, _dust;
    id<MTLComputePipelineState> _harpSetup;
    id<MTLBuffer> _harp, _track[MOD_TRACKS][3], _chip[HX_COLOSSAL - HX_CHIP][3];   // the voices of each AHX module: waveforms, state, pattern
    id<MTLBuffer> _cells[2], _cubes;
    id<MTLBuffer> _sunV, _sunW, _sunA[2], _sunB, _sunSet;
    id<MTLTexture> _sunFlow, _sunMag, _sunCells[2];
    int _sunA0, _sunC0;
    id<MTLBuffer> _bins, _meterBuf, _sea[2], _postBuf, _crystal;
    int _echoCycle, _echoStep, _echoDir, _echoNow;
    unsigned _tick;
    id<MTLBuffer> _text[2], _agentBuf, _depositBuf, _photonBuf, _beamBuf, _lineBuf, _psi[3];
    id<MTLRenderPipelineState> _mxBack, _mxDust, _mxFront;
    id<MTLTexture> _hdr, _bd[kBloom], _bu[kBloom - 1], _trail[2];
    // Airdrop is real geometry: its own pass with depth and four samples a pixel
    id<MTLRenderPipelineState> _adSky, _adMesh[6];
    id<MTLDepthStencilState> _adBack, _adZ;
    id<MTLTexture> _adColor, _adDepth;
    id<MTLComputePipelineState> _adPrepare;
    id<MTLBuffer> _adMen, _adCam;
    // the Lifts family, 134-138
    id<MTLRenderPipelineState> _mfSky[5], _mfBlock, _mfSkin;
    id<MTLComputePipelineState> _mfPrepare;
    id<MTLBuffer> _mfFrame;
    id<MTLTexture> _prev;   // the last frame of the scene before: the next one is rolled on over it
    int _prevScene;
    double _lastT;
    id<MTLTexture> _vel[2], _prs[2], _div, _dye[2], _skin[2], _caustic[2], _hazeTex[2], _psiTex, _order[2];
    id<MTLTexture> _mean[2];
    id<MTLTexture> _orb[2], _orbTex, _land, _air[2], _airPrs[2], _airDiv;
    int _trailIndex, _velIndex, _prsIndex, _dyeIndex, _skinIndex, _causticIndex, _orderIndex, _orbIndex, _airIndex, _airPrsIndex, _simFrame, _lastScene;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device resources:(NSString *)path {
    if (!(self = [super init])) return nil;
    _device = device;
    _path = [path copy];
    _scale = 1.0;
    _samples = 1;
    _lastScene = -1;
    _queue = [device newCommandQueue];
    mod_load();
    for (int i = 0; i < HX_COLOSSAL - HX_CHIP; i++) {
        if (hx_slot(HX_CHIP + i) < 0) continue;
        const Module *m = mod_get(i);
        if (!m) die(@"an AHX module could not be loaded");
        _chip[i][0] = [device newBufferWithBytes:m->wave length:(NSUInteger)m->ticks * 4 * MOD_WAVE options:MTLResourceStorageModeShared];
        _chip[i][1] = [device newBufferWithBytes:m->info length:((NSUInteger)m->ticks * 4 + 1) * 16 options:MTLResourceStorageModeShared];
        _chip[i][2] = [device newBufferWithBytes:m->notes length:(NSUInteger)m->rows * 16 options:MTLResourceStorageModeShared];
        if (!_chip[i][0] || !_chip[i][1] || !_chip[i][2]) die(@"cannot allocate module buffers");
    }
    for (int i = 0; i < MOD_TRACKS; i++) {
        if (hx_slot(HX_TRACKS + i) < 0 || HX_TRACKS + i == HX_LAST) continue;
        const Track *t = mod_track(i);
        if (!t) die(mod_is_external(i) ? @"that module could not be played: not a tracker file, or damaged" : @"a tracker module could not be loaded from the Modules folder");
        if (mod_is_external(i)) fprintf(stderr, "%s \"%s\": %d voices, %d notes, %.0f s\n", t->format, t->title, t->voices, t->events, t->seconds);
        _track[i][0] = [device newBufferWithBytes:t->wave length:(NSUInteger)t->frames * (NSUInteger)t->voices * TR_WAVE options:MTLResourceStorageModeShared];
        _track[i][1] = [device newBufferWithBytes:t->info length:((NSUInteger)t->frames * (NSUInteger)(1 + 2 * t->voices) + 2) * 16 options:MTLResourceStorageModeShared];
        _track[i][2] = [device newBufferWithBytes:t->ev length:(NSUInteger)t->events * 16 options:MTLResourceStorageModeShared];
        if (!_track[i][0] || !_track[i][1] || !_track[i][2]) die(@"cannot allocate module buffers");
    }
    if (!_queue) die(@"cannot allocate Metal resources");
    _agentBuf = [self buffer:kAgents * 16];
    _depositBuf = [self buffer:kTrailW * kTrailH * 12];
    _photonBuf = [self buffer:kPhotonMap * kPhotonMap * 12];
    _beamBuf = [self buffer:kBeams * 48];
    _harp = [self buffer:8 * 2048];
    _sea[0] = [self buffer:kEchoW * kEchoH * 8];
    _sea[1] = [self buffer:kEchoW * kEchoH * 8];
    _postBuf = [self buffer:kEchoW * kEchoH * 4];
    _crystal = [self buffer:kMelt * kMelt * 8];
    _cells[0] = [self buffer:kCityW * kCityH * kCityD];
    _cells[1] = [self buffer:kCityW * kCityH * kCityD];
    _cubes = [self buffer:kCityW * kCityH * kCityD * 32];
    _sunV = [self buffer:kSun * kSun * kSun * 16];
    _sunW = [self buffer:kSun * kSun * kSun * 16];
    _sunB = [self buffer:kSun * kSun * kSun * 16];
    _sunA[0] = [self buffer:kSun * kSun * kSun * 16];
    _sunA[1] = [self buffer:kSun * kSun * kSun * 16];
    _sunSet = [self buffer:1536];  // parameters at 0, tubes at 256, view at 1024
    _lineBuf = [self buffer:kLines * kLineLen * 16];
    _psi[0] = [self buffer:kQW * kQH * 4];
    _psi[1] = [self buffer:kQW * kQH * 4];
    _psi[2] = [self buffer:kQW * kQH * 4];
    _bins = [_device newBufferWithLength:64 * 4 options:MTLResourceStorageModeShared];
    _meterBuf = [_device newBufferWithLength:16 options:MTLResourceStorageModeShared];
    if (!_bins || !_meterBuf) die(@"out of GPU memory");
    memset(_bins.contents, 0, 64 * 4);
    memset(_meterBuf.contents, 0, 16);
    MTLTextureUsage rw = MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite;
    for (int i = 0; i < 2; i++) _trail[i] = [self textureW:kTrailW h:kTrailH usage:rw];
    for (int i = 0; i < 2; i++) _vel[i] = [self textureW:kInkW h:kInkH usage:rw];
    for (int i = 0; i < 2; i++) _prs[i] = [self textureW:kInkW h:kInkH usage:rw];
    for (int i = 0; i < 2; i++) _dye[i] = [self textureW:kDyeW h:kDyeH usage:rw];
    for (int i = 0; i < 2; i++) _skin[i] = [self textureW:kSkinW h:kSkinH usage:rw];
    for (int i = 0; i < 2; i++) _order[i] = [self textureW:kInkW h:kInkH usage:rw];
    for (int i = 0; i < 2; i++) _hazeTex[i] = [self textureW:kHazeW h:kHazeH usage:rw];
    for (int i = 0; i < 2; i++) _caustic[i] = [self textureW:kPhotonMap h:kPhotonMap usage:rw];
    for (int i = 0; i < 2; i++) _mean[i] = [self textureW:kInkW h:kInkH usage:rw];
    for (int i = 0; i < 2; i++) _orb[i] = [self textureW:kOrb h:kOrb usage:rw];
    for (int i = 0; i < 2; i++) _sunCells[i] = [self textureW:kSunCells h:kSunCells usage:rw];
    for (int i = 0; i < 2; i++) _air[i] = [self volumeW:kSmokeW h:kSmokeH d:kSmokeD];
    for (int i = 0; i < 2; i++) _airPrs[i] = [self volumeW:kSmokeW h:kSmokeH d:kSmokeD];
    _orbTex = [self textureW:kOrb h:kOrb usage:rw];
    _land = [self textureW:kLandW h:kLandH usage:rw];
    _psiTex = [self textureW:kQW h:kQH usage:rw];
    _div = [self textureW:kInkW h:kInkH usage:rw];
    _sunFlow = [self volumeW:kSun h:kSun d:kSun];
    _sunMag = [self volumeW:kSun h:kSun d:kSun];
    _airDiv = [self volumeW:kSmokeW h:kSmokeH d:kSmokeD];
    id<MTLCommandBuffer> cb = [_queue commandBuffer];
    id<MTLBlitCommandEncoder> b = [cb blitCommandEncoder];
    [b fillBuffer:_depositBuf range:NSMakeRange(0, kTrailW * kTrailH * 12) value:0];
    [b fillBuffer:_photonBuf range:NSMakeRange(0, kPhotonMap * kPhotonMap * 12) value:0];
    [b endEncoding];
    [cb commit];
    NSString *err = [self reload];
    if (err) die([@"startup failed:\n" stringByAppendingString:err]);
    return self;
}

- (id<MTLBuffer>)buffer:(NSUInteger)bytes {
    id<MTLBuffer> b = [_device newBufferWithLength:bytes options:MTLResourceStorageModePrivate];
    if (!b) die(@"out of GPU memory");
    return b;
}

- (id<MTLTexture>)volumeW:(int)w h:(int)h d:(int)depth {
    MTLTextureDescriptor *d = [MTLTextureDescriptor new];
    d.textureType = MTLTextureType3D;
    d.pixelFormat = MTLPixelFormatRGBA16Float;
    d.width = (NSUInteger)w; d.height = (NSUInteger)h; d.depth = (NSUInteger)depth;
    d.usage = MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite;
    d.storageMode = MTLStorageModePrivate;
    id<MTLTexture> t = [_device newTextureWithDescriptor:d];
    if (!t) die(@"out of GPU memory");
    return t;
}

- (id<MTLTexture>)textureW:(int)w h:(int)h usage:(MTLTextureUsage)usage {
    return [self textureW:w h:h usage:usage format:MTLPixelFormatRGBA16Float];
}

- (id<MTLTexture>)textureW:(int)w h:(int)h usage:(MTLTextureUsage)usage format:(MTLPixelFormat)fmt {
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:fmt width:(NSUInteger)w height:(NSUInteger)h mipmapped:NO];
    d.usage = usage;
    d.storageMode = MTLStorageModePrivate;
    id<MTLTexture> t = [_device newTextureWithDescriptor:d];
    if (!t) die(@"out of GPU memory");
    return t;
}

- (id<MTLRenderPipelineState>)pipe:(id<MTLLibrary>)lib vs:(NSString *)v fs:(NSString *)f format:(MTLPixelFormat)fmt add:(BOOL)add error:(NSString **)err {
    if (*err) return nil;
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.label = f;
    d.vertexFunction = [lib newFunctionWithName:v];
    d.fragmentFunction = [lib newFunctionWithName:f];
    if (!d.vertexFunction || !d.fragmentFunction) { *err = [NSString stringWithFormat:@"missing %@ or %@", v, f]; return nil; }
    MTLRenderPipelineColorAttachmentDescriptor *c = d.colorAttachments[0];
    c.pixelFormat = fmt;
    if (add) {
        c.blendingEnabled = YES;
        c.sourceRGBBlendFactor = c.sourceAlphaBlendFactor = MTLBlendFactorBlendAlpha;  // 1 / samples
        c.destinationRGBBlendFactor = c.destinationAlphaBlendFactor = MTLBlendFactorOne;
    }
    NSError *e = nil;
    id<MTLRenderPipelineState> p = [_device newRenderPipelineStateWithDescriptor:d error:&e];
    if (!p) *err = [NSString stringWithFormat:@"%@: %@", f, e.localizedDescription];
    return p;
}

// For the cracktro's layers: opaque (0), added (1) or premultiplied over (2).
- (id<MTLRenderPipelineState>)layer:(id<MTLLibrary>)lib vs:(NSString *)v fs:(NSString *)f blend:(int)blend error:(NSString **)err {
    if (*err) return nil;
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.label = f;
    d.vertexFunction = [lib newFunctionWithName:v];
    d.fragmentFunction = [lib newFunctionWithName:f];
    if (!d.vertexFunction || !d.fragmentFunction) { *err = [NSString stringWithFormat:@"missing %@ or %@", v, f]; return nil; }
    MTLRenderPipelineColorAttachmentDescriptor *c = d.colorAttachments[0];
    c.pixelFormat = MTLPixelFormatRGBA16Float;
    if (blend) {
        c.blendingEnabled = YES;
        c.sourceRGBBlendFactor = c.sourceAlphaBlendFactor = MTLBlendFactorOne;
        c.destinationRGBBlendFactor = c.destinationAlphaBlendFactor = blend == 1 ? MTLBlendFactorOne : MTLBlendFactorOneMinusSourceAlpha;
    }
    NSError *e = nil;
    id<MTLRenderPipelineState> p = [_device newRenderPipelineStateWithDescriptor:d error:&e];
    if (!p) *err = [NSString stringWithFormat:@"%@: %@", f, e.localizedDescription];
    return p;
}

// Opaque, four samples, with depth: for scenes built of meshes.
- (id<MTLRenderPipelineState>)solid:(id<MTLLibrary>)lib vs:(NSString *)v fs:(NSString *)f error:(NSString **)err {
    if (*err) return nil;
    MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
    d.label = v;
    d.vertexFunction = [lib newFunctionWithName:v];
    d.fragmentFunction = [lib newFunctionWithName:f];
    if (!d.vertexFunction || !d.fragmentFunction) { *err = [NSString stringWithFormat:@"missing %@ or %@", v, f]; return nil; }
    d.colorAttachments[0].pixelFormat = MTLPixelFormatRGBA16Float;
    d.depthAttachmentPixelFormat = MTLPixelFormatDepth32Float;
    d.rasterSampleCount = 4;
    NSError *e = nil;
    id<MTLRenderPipelineState> p = [_device newRenderPipelineStateWithDescriptor:d error:&e];
    if (!p) *err = [NSString stringWithFormat:@"%@: %@", v, e.localizedDescription];
    return p;
}

- (id<MTLComputePipelineState>)kernel:(id<MTLLibrary>)lib name:(NSString *)n error:(NSString **)err {
    if (*err) return nil;
    id<MTLFunction> f = [lib newFunctionWithName:n];
    if (!f) { *err = [@"missing " stringByAppendingString:n]; return nil; }
    NSError *e = nil;
    id<MTLComputePipelineState> p = [_device newComputePipelineStateWithFunction:f error:&e];
    if (!p) *err = [NSString stringWithFormat:@"%@: %@", n, e.localizedDescription];
    return p;
}

// Compiles all shaders and re-reads the scroller. Running pipelines survive a failure.
- (NSString *)reload {
    NSError *e = nil;
    NSString *dir = [_path stringByAppendingPathComponent:@"Shaders"];
    NSArray<NSString *> *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:&e];
    if (!files) return e.localizedDescription;
    NSMutableString *src = [NSMutableString string];
    for (NSString *f in [files sortedArrayUsingSelector:@selector(compare:)]) {
        if (![f.pathExtension isEqualToString:@"metal"]) continue;
        NSString *body = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:f] encoding:NSUTF8StringEncoding error:&e];
        if (!body) return e.localizedDescription;
        [src appendFormat:@"\n#line 1 \"%@\"\n", f];
        [src appendString:body];
    }
    if (src.length == 0) return [@"no .metal files in " stringByAppendingString:dir];
    id<MTLLibrary> lib = [_device newLibraryWithSource:src options:nil error:&e];
    if (!lib) return e.localizedDescription;

    NSString *err = nil;
    NSString *const fs[HX_SCENES] = {                                // by effect id; an effect that is not in the show has none
        [1] = @"fs_ferro",
        [3] = @"fs_myco",
        [4] = @"fs_prism",
        [6] = @"fs_reef",
        [8] = @"fs_ink",
        [10] = @"fs_nordlys",
        [11] = @"fs_tunnel",
        [13] = @"fs_loombg",
        [14] = @"fs_solar",
        [17] = @"fs_turing",
        [18] = @"fs_laser",
        [21] = @"fs_soap",
        [23] = @"fs_loombg",
        [24] = @"fs_quantum",
        [27] = @"fs_echo",
        [28] = @"fs_loombg",
        [29] = @"fs_chimera",
        [30] = @"fs_melt",
        [31] = @"fs_concrete",
        [33] = @"fs_storm",
        [39] = @"fs_tails",
        [40] = @"fs_way",
        [42] = @"fs_borrowed_north",
        [44] = @"fs_after_the_undo",
        [45] = @"fs_wild_type",
        [46] = @"fs_second_rain",
        [48] = @"fs_near_miss",
        [50] = @"fs_three_endings",
        [51] = @"fs_type",
        [52] = @"fs_speakers",
        [53] = @"fs_trench",
        [54] = @"fs_gears",
        [55] = @"fs_domino",
        [56] = @"fs_cables",
        [57] = @"fs_robots",
        [61] = @"fs_nave",
        [62] = @"fs_monoliths",
        [63] = @"fs_leviathan",
        [65] = @"fs_ink_mountain",
        [68] = @"fs_astrolabe",
        [69] = @"fs_manifesto",
        [70] = @"fs_lanterns",
        [72] = @"fs_glenz",
        [73] = @"fs_kefrens",
        [75] = @"fs_planes",
        [77] = @"fs_tracker",
        [79] = @"fs_march",
        [80] = @"fs_viaduct",
        [82] = @"fs_jaws",
        [85] = @"fs_blacksun",
        [86] = @"fs_giant",
        [87] = @"fs_archive",
        [89] = @"fs_launch",
        [91] = @"fs_mills",
        [92] = @"fs_press",
        [93] = @"fs_umbrellas",
        [94] = @"fs_cards",
        [95] = @"fs_thunder",
        [96] = @"fs_sentence",
        [100] = @"fs_blind_print",
        [101] = @"fs_undertow",
        [104] = @"fs_night_train",
        [105] = @"fs_suture",
        [106] = @"fs_vanishing_point",
        [107] = @"fs_quarry",
        [108] = @"fs_starlings",
        [109] = @"fs_fingers",
        [111] = @"fs_spillway",
        [112] = @"fs_towers",
        [114] = @"fs_swings",
        [116] = @"fs_hourglass",
        [117] = @"fs_musicbox",
        [118] = @"fs_choir",
        [119] = @"fs_ballistics",
        [120] = @"fs_piano",
        [121] = @"fs_port",
        [123] = @"fs_chart",
        [124] = @"fs_lifts",
        [126] = @"fs_typewriter",
        [127] = @"fs_longplay",
        [128] = @"fs_organ",
        [129] = @"fs_flags",
        [130] = @"fs_array",
        [131] = @"fs_airdrop",
        [132] = @"fs_last",
        [133] = @"fs_mf_bloom",
        [134] = @"fs_mf_pater",
        [135] = @"fs_mf_deep",
        [136] = @"fs_mf_weight",
        [137] = @"fs_mf_melt",
        [138] = @"fs_mf_deep",
        [139] = @"fs_mf_deep",
        [140] = @"fs_mf_deep",
        [141] = @"fs_mf_deep",
        [142] = @"fs_mf_deep",
        [143] = @"fs_bl_halle",
        [144] = @"fs_bl_tunnel",
        [145] = @"fs_bl_block",
        [146] = @"fs_bl_crowd",
        [147] = @"fs_bl_pool",
        [148] = @"fs_bl_record",
        [149] = @"fs_bl_moire",
        [150] = @"fs_bl_fence",
        [151] = @"fs_bl_pipes",
        [152] = @"fs_bl_slabs",
        [153] = @"fs_th_ridges",
        [154] = @"fs_th_tube",
        [155] = @"fs_th_lattice",
        [156] = @"fs_th_tape",
        [157] = @"fs_th_segments",
        [158] = @"fs_th_bulge",
        [159] = @"fs_th_pendulum",
        [160] = @"fs_th_gyro",
        [161] = @"fs_th_halftone",
        [162] = @"fs_th_mirror",
        [163] = @"fs_sf_twist",
        [164] = @"fs_sf_flag",
        [165] = @"fs_sf_board",
        [166] = @"fs_sf_drum",
        [167] = @"fs_sf_flaps",
        [168] = @"fs_sf_ridge",
        [169] = @"fs_sf_string",
        [170] = @"fs_sf_domino",
        [171] = @"fs_sf_ink",
        [172] = @"fs_sf_roto",
        [173] = @"fs_mx_back",
        [174] = @"fs_sg_balls",
        [175] = @"fs_sg_rubber",
        [176] = @"fs_sg_julia",
        [177] = @"fs_sg_lens",
        [178] = @"fs_sg_fire",
        [179] = @"fs_sg_mercury",
        [180] = @"fs_sg_warp",
        [181] = @"fs_sg_lake",
        [182] = @"fs_sg_spiro",
        [183] = @"fs_sg_sponge",
        [184] = @"fs_sh_land",
        [185] = @"fs_sh_roto",
        [186] = @"fs_sh_dots",
        [187] = @"fs_sh_city",
        [188] = @"fs_sh_moire",
        [189] = @"fs_sh_letters",
        [190] = @"fs_sh_kaleido",
        [191] = @"fs_sh_ribbon",
        [192] = @"fs_sh_hole",
        [193] = @"fs_sh_gyro",
    };
    id<MTLRenderPipelineState> sc[HX_SCENES];
    for (int i = 0; i < HX_SCENES; i++) sc[i] = fs[i] ? [self pipe:lib vs:@"vs_full" fs:fs[i] format:MTLPixelFormatRGBA16Float add:YES error:&err] : nil;
    NSMutableDictionary<NSString *, id<MTLComputePipelineState>> *k = [NSMutableDictionary dictionary];
    for (NSString *n in @[
        @"myco_agents",
        @"myco_diffuse",
        @"bloom_down",
        @"bloom_up",
        @"meter_count",
        @"meter_read",
        @"turing_step",
        @"prism_photons",
        @"prism_resolve",
        @"laser_setup",
        @"laser_fog",
        @"reef_cone",
        @"hall_cone",
        @"light_trace",
        @"quantum_wall",
        @"quantum_re",
        @"quantum_im",
        @"quantum_show",
        @"ferro_a",
        @"ferro_b",
        @"sun_a",
        @"sun_b",
        @"ferro_show",
        @"sun_trace",
        @"land_erode",
        @"land_show",
        @"sky_drift",
        @"sky_rain",
        @"smoke_move",
        @"smoke_div",
        @"smoke_press",
        @"smoke_project",
        @"echo_drop",
        @"echo_step",
        @"echo_post",
        @"echo_show",
        @"truth_cast",
        @"chimera_x",
        @"chimera_y",
        @"chimera_step",
        @"melt_sweep",
        @"conc_fill",
        @"conc_near",
        @"storm_setup",
        @"storm_init",
        @"storm_field",
        @"storm_publish",
        @"storm_momentum",
        @"storm_induction",
        @"storm_plasma",
        @"storm_cells_a",
        @"storm_cells_b",
        @"storm_haze",
        @"storm_lines",
        @"harp_setup",
        @"tail_move",
        @"tail_foresee",
        @"way_step",
        @"ink_velocity",
        @"ink_divergence",
        @"ink_jacobi",
        @"ink_project",
        @"ink_dye",
        @"ad_prepare",
        @"mf_prepare",
    ]) { id<MTLComputePipelineState> p = [self kernel:lib name:n error:&err]; if (p) k[n] = p; }
    NSMutableDictionary<NSString *, id<MTLRenderPipelineState>> *d = [NSMutableDictionary dictionary];      // points, lines and ribbons: vertex and fragment function
    for (NSArray<NSString *> *n in @[
        @[@"vs_storm", @"fs_loom"],
        @[@"vs_snow", @"fs_loom"],
        @[@"vs_beam", @"fs_beam"],
        @[@"vs_knot", @"fs_loom"],
        @[@"vs_sun", @"fs_loom"],
        @[@"vs_truth", @"fs_loom"],
        @[@"vs_plasma", @"fs_streak"],
        @[@"vs_field", @"fs_loom"],
        @[@"vs_tails", @"fs_streak"],
        @[@"vs_dust", @"fs_dust"],
    ]) { id<MTLRenderPipelineState> p = [self pipe:lib vs:n[0] fs:n[1] format:MTLPixelFormatRGBA16Float add:YES error:&err]; if (p) d[n[0]] = p; }
    id<MTLRenderPipelineState> mxBack = [self layer:lib vs:@"vs_full" fs:@"fs_mx_back" blend:0 error:&err], mxDust = [self layer:lib vs:@"vs_mx_dust" fs:@"fs_mx_dust" blend:1 error:&err], mxFront = [self layer:lib vs:@"vs_full" fs:@"fs_mx_front" blend:2 error:&err];
    id<MTLRenderPipelineState> po = [self pipe:lib vs:@"vs_full" fs:@"fs_post" format:MTLPixelFormatBGRA8Unorm add:NO error:&err], pe = [self pipe:lib vs:@"vs_full" fs:@"fs_post" format:MTLPixelFormatRGBA16Float add:NO error:&err];
    if (err) return err;

    id<MTLBuffer> tx[2];
    NSString *const tf[2] = {@"scroller.txt", @"greetings.txt"};
    for (int k = 0; k < 2; k++) {
        NSString *raw = [NSString stringWithContentsOfFile:[_path stringByAppendingPathComponent:tf[k]] encoding:NSUTF8StringEncoding error:&e];
        if (!raw) return e.localizedDescription;
        raw = raw.uppercaseString;
        NSMutableData *text = [NSMutableData data];
        for (NSUInteger i = 0; i < raw.length; i++) {
            unichar c = [raw characterAtIndex:i];
            if (c == '\n' || c == '\r') continue;
            uint8_t b = c >= 32 && c <= 90 ? (uint8_t)c : 32;
            [text appendBytes:&b length:1];
        }
        if (text.length == 0) [text appendBytes:" " length:1];
        tx[k] = [_device newBufferWithBytes:text.bytes length:text.length options:MTLResourceStorageModeShared];
    }

    id<MTLRenderPipelineState> adSky = [self solid:lib vs:@"vs_full" fs:@"fs_airdrop" error:&err], adMesh[6];
    NSString *const adv[6] = {@"vs_ad_silk", @"vs_ad_man", @"vs_ad_lines", @"vs_ad_plane", @"vs_ad_tree", @"vs_ad_house"};
    for (int i = 0; i < 6; i++) adMesh[i] = [self solid:lib vs:adv[i] fs:@"fs_ad_mesh" error:&err];
    if (err) return err;
    NSString *const mfs[5] = {@"fs_mf_bloom", @"fs_mf_pater", @"fs_mf_deep", @"fs_mf_weight", @"fs_mf_melt"};
    id<MTLRenderPipelineState> mfSky[5];
    for (int i = 0; i < 5; i++) mfSky[i] = [self solid:lib vs:@"vs_full" fs:mfs[i] error:&err];
    id<MTLRenderPipelineState> mfBlock = [self solid:lib vs:@"vs_mf_block" fs:@"fs_mf_mesh" error:&err], mfSkin = [self solid:lib vs:@"vs_mf_skin" fs:@"fs_mf_mesh" error:&err];
    if (err) return err;
    for (int i = 0; i < 5; i++) _mfSky[i] = mfSky[i];
    _mfBlock = mfBlock; _mfSkin = mfSkin;
    _mfFrame = [_device newBufferWithLength:512 options:MTLResourceStorageModePrivate];
    _adSky = adSky;
    _adMen = [_device newBufferWithLength:(230 + 44) * 128 options:MTLResourceStorageModePrivate];
    _adCam = [_device newBufferWithLength:128 options:MTLResourceStorageModePrivate];
    for (int i = 0; i < 6; i++) _adMesh[i] = adMesh[i];
    MTLDepthStencilDescriptor *ds = [MTLDepthStencilDescriptor new];
    _adBack = [_device newDepthStencilStateWithDescriptor:ds];              // the sky and the ground: always, and leave no depth
    ds.depthCompareFunction = MTLCompareFunctionLessEqual; ds.depthWriteEnabled = YES;
    _adZ = [_device newDepthStencilStateWithDescriptor:ds];
    for (int i = 0; i < HX_SCENES; i++) _scene[i] = sc[i];
    _post = po; _postEDR = pe;
    _mxBack = mxBack; _mxDust = mxDust; _mxFront = mxFront;
    _agents = k[@"myco_agents"];
    _diffuse = k[@"myco_diffuse"];
    _down = k[@"bloom_down"];
    _up = k[@"bloom_up"];
    _meter[0] = k[@"meter_count"];
    _meter[1] = k[@"meter_read"];
    _react = k[@"turing_step"];
    _photon = k[@"prism_photons"];
    _resolve = k[@"prism_resolve"];
    _beam = k[@"laser_setup"];
    _haze = k[@"laser_fog"];
    _cone[0] = k[@"reef_cone"];
    _cone[3] = k[@"hall_cone"];
    _trace = k[@"light_trace"];
    _quantum[0] = k[@"quantum_wall"];
    _quantum[1] = k[@"quantum_re"];
    _quantum[2] = k[@"quantum_im"];
    _quantum[3] = k[@"quantum_show"];
    _orbStep[0][0] = k[@"ferro_a"];
    _orbStep[0][1] = k[@"ferro_b"];
    _orbStep[1][0] = k[@"sun_a"];
    _orbStep[1][1] = k[@"sun_b"];
    _orbShow = k[@"ferro_show"];
    _sunTrace = k[@"sun_trace"];
    _erode = k[@"land_erode"];
    _landShow = k[@"land_show"];
    _sky[0] = k[@"sky_drift"];
    _sky[1] = k[@"sky_rain"];
    _smoke[0] = k[@"smoke_move"];
    _smoke[1] = k[@"smoke_div"];
    _smoke[2] = k[@"smoke_press"];
    _smoke[3] = k[@"smoke_project"];
    _echo[0] = k[@"echo_drop"];
    _echo[1] = k[@"echo_step"];
    _echo[2] = k[@"echo_post"];
    _echo[3] = k[@"echo_show"];
    _cast = k[@"truth_cast"];
    _chimera[0] = k[@"chimera_x"];
    _chimera[1] = k[@"chimera_y"];
    _chimera[2] = k[@"chimera_step"];
    _melt = k[@"melt_sweep"];
    _city[0] = k[@"conc_fill"];
    _city[1] = k[@"conc_near"];
    _sun[0] = k[@"storm_setup"];
    _sun[1] = k[@"storm_init"];
    _sun[2] = k[@"storm_field"];
    _sun[3] = k[@"storm_publish"];
    _sun[4] = k[@"storm_momentum"];
    _sun[5] = k[@"storm_induction"];
    _sun[6] = k[@"storm_plasma"];
    _sun[7] = k[@"storm_cells_a"];
    _sun[8] = k[@"storm_cells_b"];
    _sun[9] = k[@"storm_haze"];
    _sun[10] = k[@"storm_lines"];
    _harpSetup = k[@"harp_setup"];
    _tailK[0] = k[@"tail_move"];
    _tailK[1] = k[@"tail_foresee"];
    _way = k[@"way_step"];
    _ink[0] = k[@"ink_velocity"];
    _ink[1] = k[@"ink_divergence"];
    _ink[2] = k[@"ink_jacobi"];
    _ink[3] = k[@"ink_project"];
    _ink[4] = k[@"ink_dye"];
    _adPrepare = k[@"ad_prepare"];
    _mfPrepare = k[@"mf_prepare"];
    _storm = d[@"vs_storm"];
    _snow = d[@"vs_snow"];
    _ribbon = d[@"vs_beam"];
    _knot = d[@"vs_knot"];
    _loops = d[@"vs_sun"];
    _truths = d[@"vs_truth"];
    _streak = d[@"vs_plasma"];
    _field = d[@"vs_field"];
    _tails = d[@"vs_tails"];
    _dust = d[@"vs_dust"];
    _text[0] = tx[0];
    _text[1] = tx[1];
    [self erode];
    return nil;
}

- (void)resizeW:(int)outW h:(int)outH {
    double s = _scale * fmin(1.0, sqrt(kMaxPixels / ((double)outW * outH)));
    int w = MAX(64, (int)(outW * s)), h = MAX(64, (int)(outH * s));
    if (_hdr && w == _width && h == _height) return;
    _width = w; _height = h;
    _hdr = [self textureW:w h:h usage:MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead];
    for (int i = 0; i < kBloom; i++) {
        w = MAX(1, w / 2); h = MAX(1, h / 2);
        _bd[i] = [self textureW:w h:h usage:MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite];
        if (i < kBloom - 1) _bu[i] = [self textureW:w h:h usage:MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite];
    }
}

- (id<MTLCommandBuffer>)commandBuffer { return [_queue commandBuffer]; }

static void dispatchGrid(id<MTLComputeCommandEncoder> e, id<MTLComputePipelineState> p, NSUInteger w, NSUInteger h) {
    [e setComputePipelineState:p];
    NSUInteger tw = p.threadExecutionWidth, th = h == 1 ? 1 : MIN((NSUInteger)16, MAX((NSUInteger)1, p.maxTotalThreadsPerThreadgroup / tw));
    [e dispatchThreads:MTLSizeMake(w, h, 1) threadsPerThreadgroup:MTLSizeMake(tw, th, 1)];
}

static void dispatchVolume(id<MTLComputeCommandEncoder> e, id<MTLComputePipelineState> p, id<MTLTexture> t) {
    [e setComputePipelineState:p];
    NSUInteger w = MIN(p.threadExecutionWidth, t.width), h = MIN((NSUInteger)8, MAX((NSUInteger)1, p.maxTotalThreadsPerThreadgroup / w));
    [e dispatchThreads:MTLSizeMake(t.width, t.height, t.depth) threadsPerThreadgroup:MTLSizeMake(w, h, 1)];
}

// Nordlys: rivers carve the land once per shader load. 32-bit state, because each step removes very little rock.
- (void)erode {
    id<MTLTexture> rock[2];
    for (int i = 0; i < 2; i++) rock[i] = [self textureW:kLandW h:kLandH usage:MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite format:MTLPixelFormatRGBA32Float];
    Uniforms u = {0};
    int k = 0;
    for (int n = 0; n < kLandSteps;) {
        id<MTLCommandBuffer> cb = [_queue commandBuffer];
        id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
        for (int i = 0; i < 250 && n < kLandSteps; i++, n++) {
            u.frame = (float)n;
            [e setBytes:&u length:sizeof u atIndex:0];
            [e setTexture:rock[k] atIndex:0];
            [e setTexture:rock[1 - k] atIndex:1];
            dispatchGrid(e, _erode, kLandW, kLandH);
            k = 1 - k;
        }
        if (n == kLandSteps) {
            [e setTexture:rock[k] atIndex:0];
            [e setTexture:_land atIndex:1];
            dispatchGrid(e, _landShow, kLandW, kLandH);
        }
        [e endEncoding];
        [cb commit];
    }
}

// Ferro Heart and Solar Forge: a fourth-order equation on the sphere, two passes per step.
- (void)boil:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)now time:(double)t steps:(int)steps star:(BOOL)star {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i < steps; i++) {
        HXSync y;
        Uniforms u = [self uniformsAt:t - (steps - 1 - i) / 120.0 sync:&y];
        for (int k = 0; k < (star ? 1 : 2); k++) {
            u.frame = (float)_simFrame++;
            [e setBytes:&u length:sizeof u atIndex:0];
            for (int j = 0; j < 2; j++) {
                [e setTexture:_orb[_orbIndex] atIndex:0];
                [e setTexture:_orb[1 - _orbIndex] atIndex:1];
                dispatchGrid(e, _orbStep[star][j], kOrb, kOrb);
                _orbIndex = 1 - _orbIndex;
            }
        }
    }
    if (!star) {
        [e setBytes:&now length:sizeof now atIndex:0];
        [e setTexture:_orb[_orbIndex] atIndex:0];
        [e setTexture:_orbTex atIndex:1];
        dispatchGrid(e, _orbShow, kOrb, kOrb);
    }
    [e endEncoding];
}

// Laser Hall: smoke in three dimensions, 60 steps a second (every other 120 Hz tick).
- (void)smoke:(id<MTLCommandBuffer>)cb time:(double)t steps:(int)steps {
    if (steps < 1) return;
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i < steps; i++) {
        if (_simFrame++ & 1) continue;
        HXSync y;
        Uniforms u = [self uniformsAt:t - (steps - 1 - i) / 120.0 sync:&y];
        u.frame = (float)((_simFrame - 1) / 2);
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setTexture:_air[_airIndex] atIndex:0];
        [e setTexture:_air[1 - _airIndex] atIndex:1];
        dispatchVolume(e, _smoke[0], _airDiv);
        _airIndex = 1 - _airIndex;
        [e setTexture:_air[_airIndex] atIndex:0];
        [e setTexture:_airDiv atIndex:1];
        dispatchVolume(e, _smoke[1], _airDiv);
        [e setTexture:_airDiv atIndex:2];
        for (int k = 0; k < 10; k++) {
            [e setTexture:_airPrs[_airPrsIndex] atIndex:0];
            [e setTexture:_airPrs[1 - _airPrsIndex] atIndex:1];
            dispatchVolume(e, _smoke[2], _airDiv);
            _airPrsIndex = 1 - _airPrsIndex;
        }
        [e setTexture:_air[_airIndex] atIndex:0];
        [e setTexture:_air[1 - _airIndex] atIndex:1];
        [e setTexture:_airPrs[_airPrsIndex] atIndex:2];
        dispatchVolume(e, _smoke[3], _airDiv);
        _airIndex = 1 - _airIndex;
    }
    [e endEncoding];
}

- (void)simulate:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u steps:(int)steps {
    if (steps < 1) return;
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBuffer:_agentBuf offset:0 atIndex:1];
    [e setBuffer:_depositBuf offset:0 atIndex:2];
    for (int i = 0; i < steps; i++) {
        u.frame = (float)_simFrame++;
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setTexture:_trail[_trailIndex] atIndex:0];
        dispatchGrid(e, _agents, kAgents, 1);
        [e setTexture:_trail[1 - _trailIndex] atIndex:1];
        dispatchGrid(e, _diffuse, kTrailW, kTrailH);
        _trailIndex = 1 - _trailIndex;
    }
    [e endEncoding];
}

// Profiling only: finish what is encoded so far, note its GPU time, go on in a new command buffer.
- (id<MTLCommandBuffer>)lap:(id<MTLCommandBuffer>)cb slot:(int)i {
    if (!_laps) return cb;
    [cb commit];
    [cb waitUntilCompleted];
    if (cb.error) die([@"GPU error: " stringByAppendingString:cb.error.localizedDescription]);
    _laps[i] = cb.GPUEndTime - cb.GPUStartTime;
    return [_queue commandBuffer];
}

- (Uniforms)uniformsAt:(double)t sync:(HXSync *)y {
    hx_sync(t, y);
    return (Uniforms){.resX = (float)_width, .resY = (float)_height, .time = (float)t, .sceneTime = y->sceneTime,
        .beat = y->beat, .kick = y->kick, .snare = y->snare, .hat = y->hat, .bass = y->bass, .arp = y->arp, .lead = y->lead, .note = y->note,
        .chord = y->chord, .chordBeats = y->chordBeats, .bar = y->bar, .bpm = y->bpm,
        .phase = y->phase, .scene = y->scene, .trans = y->trans, .textLen = (float)_text[(int)y->scene == SC_LAST].length};
}

- (void)photons:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u passes:(int)passes {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBuffer:_photonBuf offset:0 atIndex:2];
    for (int i = 0; i < passes; i++) {
        u.frame = (float)_simFrame++;
        [e setBytes:&u length:sizeof u atIndex:0];
        dispatchGrid(e, _photon, kPhotons, 1);
        [e setTexture:_caustic[_causticIndex] atIndex:0];
        [e setTexture:_caustic[1 - _causticIndex] atIndex:1];
        dispatchGrid(e, _resolve, kPhotonMap, kPhotonMap);
        _causticIndex = 1 - _causticIndex;
    }
    [e endEncoding];
}

- (void)beams:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u history:(const float *)hist {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBytes:&u length:sizeof u atIndex:0];
    [e setBuffer:_beamBuf offset:0 atIndex:1];
    dispatchGrid(e, _beam, kBeams, 1);
    [e setBytes:hist length:HX_HIST * 4 * sizeof(float) atIndex:2];
    [e setTexture:_hazeTex[0] atIndex:0];
    [e setTexture:_hazeTex[1] atIndex:1];
    [e setTexture:_air[_airIndex] atIndex:2];
    dispatchGrid(e, _haze, kHazeW, kHazeH);
    [e endEncoding];
}

// One cone per 3 x 3 block of 1080p pixels: tells the full-resolution pass where to start.
- (void)cones:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u history:(const float *)hist with:(id<MTLComputePipelineState>)cone {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBytes:&u length:sizeof u atIndex:0];
    [e setBytes:hist length:HX_HIST * 4 * sizeof(float) atIndex:2];
    [e setTexture:_hazeTex[0] atIndex:0];
    dispatchGrid(e, cone, kHazeW, kHazeH);
    [e endEncoding];
}

- (void)traceLines:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u with:(id<MTLComputePipelineState>)trace {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBytes:&u length:sizeof u atIndex:0];
    [e setBuffer:_lineBuf offset:0 atIndex:1];
    dispatchGrid(e, trace, kLines, 1);
    [e endEncoding];
}

- (void)quantum:(id<MTLCommandBuffer>)cb time:(double)t steps:(int)steps {
    if (steps < 1) return;
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i < 3; i++) [e setBuffer:_psi[i] offset:0 atIndex:(NSUInteger)i + 1];
    [e setBuffer:_text[0] offset:0 atIndex:4];
    for (int i = 0; i < steps; i++) {
        HXSync y;
        Uniforms u = [self uniformsAt:t - (steps - 1 - i) / 120.0 sync:&y];
        [e setBytes:&u length:sizeof u atIndex:0];
        dispatchGrid(e, _quantum[0], kQW, kQH);
        for (int k = 0; k < kQSteps; k++) {
            u.frame = (float)(_simFrame * kQSteps + k);
            [e setBytes:&u length:sizeof u atIndex:0];
            dispatchGrid(e, _quantum[1], kQW, kQH);
            dispatchGrid(e, _quantum[2], kQW, kQH);
        }
        _simFrame++;
    }
    [e setTexture:_psiTex atIndex:0];
    dispatchGrid(e, _quantum[3], kQW, kQH);
    [e endEncoding];
}

// Time Mirror: the scene clock says how far the waves have run, so stepping is exact in either direction
// and a seek or a pause always lands on the right sea.
- (void)mirror:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u beat:(double)beat {
    double c = beat / 8.0, k = floor(c), q = 1.0 - fabs(2.0 * (c - k) - 1.0);
    int want = (int)(kEchoSteps * pow(q, 1.5));
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBuffer:_postBuf offset:0 atIndex:3];
    if (_simFrame++ == 0 || _echoCycle != (int)k) {
        _echoCycle = (int)k; _echoStep = 0; _echoDir = 1; _echoNow = 0;
        Uniforms d = u;
        d.frame = (float)k;
        [e setBytes:&d length:sizeof d atIndex:0];
        [e setBuffer:_sea[0] offset:0 atIndex:1];
        [e setBuffer:_sea[1] offset:0 atIndex:2];
        dispatchGrid(e, _echo[2], kEchoW, kEchoH);
        dispatchGrid(e, _echo[0], kEchoW, kEchoH);
    }
    while (_echoStep != want) {
        int dir = want > _echoStep ? 1 : -1;
        if (dir == _echoDir) {
            [e setBuffer:_sea[_echoNow] offset:0 atIndex:1];
            [e setBuffer:_sea[1 - _echoNow] offset:0 atIndex:2];
            dispatchGrid(e, _echo[1], kEchoW, kEchoH);
        }  // else: trading the two time levels is all it takes to turn time round
        _echoNow = 1 - _echoNow;
        _echoDir = dir;
        _echoStep += dir;
    }
    [e setBytes:&u length:sizeof u atIndex:0];
    [e setBuffer:_sea[_echoNow] offset:0 atIndex:1];
    [e setTexture:_psiTex atIndex:0];
    dispatchGrid(e, _echo[3], kEchoW, kEchoH);
    [e endEncoding];
}

- (void)chimera:(id<MTLCommandBuffer>)cb time:(double)t steps:(int)steps {
    if (steps < 1) return;
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i < steps; i++) {
        HXSync y;
        Uniforms u = [self uniformsAt:t - (steps - 1 - i) / 120.0 sync:&y];
        u.frame = (float)_simFrame++;
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setTexture:_order[_orderIndex] atIndex:0];
        [e setTexture:_mean[0] atIndex:1];
        dispatchGrid(e, _chimera[0], kInkW, kInkH);
        [e setTexture:_mean[0] atIndex:0];
        [e setTexture:_mean[1] atIndex:1];
        dispatchGrid(e, _chimera[1], kInkW, kInkH);
        [e setTexture:_order[_orderIndex] atIndex:0];
        [e setTexture:_order[1 - _orderIndex] atIndex:1];
        [e setTexture:_mean[1] atIndex:2];
        dispatchGrid(e, _chimera[2], kInkW, kInkH);
        _orderIndex = 1 - _orderIndex;
    }
    [e endEncoding];
}

// Concrete: which cells hold a cube, then how far every cell is from the nearest one, an axis at a time.
- (void)survey:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i < 4; i++) {
        id<MTLComputePipelineState> p = _city[i > 0];
        u.frame = (float)(i - 1);
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setBuffer:_cells[i == 0 ? 0 : (i + 1) & 1] offset:0 atIndex:1];     // 0, then 0 to 1, 1 to 0, 0 to 1
        [e setBuffer:i == 0 ? _cubes : _cells[i & 1] offset:0 atIndex:2];
        [e setComputePipelineState:p];
        NSUInteger w = p.threadExecutionWidth, h = MIN((NSUInteger)8, MAX((NSUInteger)1, p.maxTotalThreadsPerThreadgroup / w));
        [e dispatchThreads:MTLSizeMake(kCityW, kCityH, kCityD) threadsPerThreadgroup:MTLSizeMake(w, h, 1)];
    }
    [e endEncoding];
}

// Three Lamps, Tails of Tomorrow, One Way Light: small worlds stepped 120 times a second, in memory borrowed from Solar Storm and Mycelium.
- (void)small:(id<MTLCommandBuffer>)cb scene:(int)scene time:(double)t mouseX:(float)mx mouseY:(float)my steps:(int)steps {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    if (_simFrame == 0) steps = MAX(steps, 2);
    for (int i = 0; i < steps; i++) {
        HXSync y;
        Uniforms u = [self uniformsAt:t - (steps - 1 - i) / 120.0 sync:&y];
        u.mouseX = mx; u.mouseY = my;
        u.frame = (float)_simFrame;
        [e setBytes:&u length:sizeof u atIndex:0];
        if (scene == SC_TAILS) {
            [e setBuffer:_agentBuf offset:0 atIndex:1];
            dispatchGrid(e, _tailK[0], kComets, 1);
        } else {
            float beat = u.beat;
            for (int k = 0; k < 8; k++) {
                u.beat = MAX(0.0f, beat - (7 - k) * u.bpm / (60 * 960));       // even eight tiny jolts per tick would set the letters ringing
                u.frame = _simFrame < 1 && k < 2 ? 0.0f : _simFrame * 8 + k + 1;
                [e setBytes:&u length:sizeof u atIndex:0];
                [e setBuffer:_sunA[1 - _sunA0] offset:0 atIndex:1];
                [e setBuffer:_sunA[_sunA0] offset:0 atIndex:2];
                dispatchGrid(e, _way, kWayW, kWayH);
                _sunA0 = 1 - _sunA0;
            }
        }
        _simFrame++;
    }
    if (scene == SC_TAILS) {
        HXSync y;
        Uniforms u = [self uniformsAt:t sync:&y];
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setBuffer:_agentBuf offset:0 atIndex:1];
        [e setBuffer:_lineBuf offset:0 atIndex:2];
        dispatchGrid(e, _tailK[1], kComets, 1);
    }
    [e endEncoding];
}

// Solar Storm: the whole Sun lives in GPU memory. One solver step per 1/60 s, wherever the frame rate is.
- (void)convect:(id<MTLComputeCommandEncoder>)e {
    for (int j = 0; j < 2; j++) {
        [e setTexture:_sunCells[_sunC0] atIndex:0];
        [e setTexture:_sunCells[1 - _sunC0] atIndex:1];
        [e setTexture:_sunMag atIndex:2];
        dispatchGrid(e, _sun[7 + j], kSunCells, kSunCells);
        _sunC0 = 1 - _sunC0;
    }
}

- (void)storm:(id<MTLCommandBuffer>)cb time:(double)t mouseX:(float)mx mouseY:(float)my steps:(int)steps {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i <= steps; i++) {
        BOOL last = i == steps, fresh = _simFrame == 0;                      // the last round only aims the camera
        if (!last && (_simFrame++ & 1)) continue;
        HXSync y;
        Uniforms u = [self uniformsAt:last ? t : t - (steps - 1 - i) / 120.0 sync:&y];
        u.mouseX = mx; u.mouseY = my;
        u.frame = (float)(MAX(_simFrame - 1, 0) / 2);
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setBuffer:_sunSet offset:0 atIndex:1];
        [e setBuffer:_sunSet offset:256 atIndex:2];
        [e setBuffer:_sunSet offset:1024 atIndex:3];
        dispatchGrid(e, _sun[0], 1, 1);
        [e setBuffer:_sunSet offset:0 atIndex:0];
        [e setBuffer:_sunSet offset:256 atIndex:6];
        [e setTexture:_sunFlow atIndex:0];
        [e setTexture:_sunMag atIndex:1];
        if (last) break;
        [e setBuffer:_sunV offset:0 atIndex:1];
        [e setBuffer:_sunA[_sunA0] offset:0 atIndex:2];
        [e setBuffer:_sunB offset:0 atIndex:3];
        [e setBuffer:_sunW offset:0 atIndex:4];
        [e setBuffer:_sunA[1 - _sunA0] offset:0 atIndex:5];
        if (fresh) dispatchVolume(e, _sun[1], _sunMag);
        for (int k = 2; k < 6; k++) dispatchVolume(e, _sun[k], _sunMag);
        _sunA0 = 1 - _sunA0;
        [e setBuffer:_agentBuf offset:0 atIndex:1];
        dispatchGrid(e, _sun[6], kSunPlasma, 1);
        if ((_simFrame / 2) % 2 == 0) for (int k = 0; k < (fresh ? 60 : 1); k++) [self convect:e];
    }
    [e setBuffer:_sunSet offset:1024 atIndex:1];
    [e setTexture:_hazeTex[0] atIndex:2];
    dispatchGrid(e, _sun[9], kHazeW, kHazeH);
    [e setBuffer:_lineBuf offset:0 atIndex:1];
    dispatchGrid(e, _sun[10], kSunLines, 1);
    [e endEncoding];
}

- (void)melt:(id<MTLCommandBuffer>)cb time:(double)t steps:(int)steps {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBuffer:_crystal offset:0 atIndex:1];
    HXSync y;
    Uniforms u = [self uniformsAt:t sync:&y];
    if (_simFrame == 0) {
        u.frame = -1;
        [e setBytes:&u length:sizeof u atIndex:0];
        dispatchGrid(e, _melt, kMelt, kMelt);
        _simFrame = 1;
    }
    // even heat until bar 5, then the chill comes and goes: the frozen region breathes
    double bars = y.beat / 4.0;
    u.trans = bars < 4.0 ? 0.0f : (float)(5.0 * sin(2.0 * M_PI * (bars - 4.0) / 6.0));
    for (int i = 0; i < steps * 20; i++) {
        u.frame = (float)_simFrame++;
        [e setBytes:&u length:sizeof u atIndex:0];
        dispatchGrid(e, _melt, kMelt, kMelt);
    }
    [e endEncoding];
}

// Makes _vel divergence-free: divergence, Jacobi pressure solve (warm started), subtract the gradient.
- (void)project:(id<MTLComputeCommandEncoder>)e iterations:(int)n {
    [e setTexture:_vel[_velIndex] atIndex:0];
    [e setTexture:_div atIndex:1];
    dispatchGrid(e, _ink[1], kInkW, kInkH);
    [e setTexture:_div atIndex:2];
    for (int k = 0; k < n; k++) {
        [e setTexture:_prs[_prsIndex] atIndex:0];
        [e setTexture:_prs[1 - _prsIndex] atIndex:1];
        dispatchGrid(e, _ink[2], kInkW, kInkH);
        _prsIndex = 1 - _prsIndex;
    }
    [e setTexture:_vel[_velIndex] atIndex:0];
    [e setTexture:_vel[1 - _velIndex] atIndex:1];
    [e setTexture:_prs[_prsIndex] atIndex:2];
    dispatchGrid(e, _ink[3], kInkW, kInkH);
    _velIndex = 1 - _velIndex;
}

// Reaction-diffusion: kReact iterations per 120 Hz step.
- (void)react:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u steps:(int)steps {
    if (steps < 1) return;
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i < steps; i++) {
        for (int k = 0; k < kReact; k++) {
            u.frame = (float)(_simFrame * kReact + k);
            [e setBytes:&u length:sizeof u atIndex:0];
            [e setTexture:_skin[_skinIndex] atIndex:0];
            [e setTexture:_skin[1 - _skinIndex] atIndex:1];
            dispatchGrid(e, _react, kSkinW, kSkinH);
            _skinIndex = 1 - _skinIndex;
        }
        _simFrame++;
    }
    [e endEncoding];
}

// Fluid steps run at 120 Hz of demo time, each with the drum envelope of its own instant.
- (void)stir:(id<MTLCommandBuffer>)cb time:(double)t mouseX:(float)mx mouseY:(float)my steps:(int)steps
       force:(id<MTLComputePipelineState>)force dye:(id<MTLComputePipelineState>)dye {
    if (steps < 1) return;
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    for (int i = 0; i < steps; i++) {
        HXSync y;
        Uniforms u = [self uniformsAt:t - (steps - 1 - i) / 120.0 sync:&y];
        u.mouseX = mx; u.mouseY = my;
        u.frame = (float)_simFrame++;
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setTexture:_vel[_velIndex] atIndex:0];
        [e setTexture:_vel[1 - _velIndex] atIndex:1];
        dispatchGrid(e, force, kInkW, kInkH);
        _velIndex = 1 - _velIndex;
        [self project:e iterations:kJacobi];
        [e setTexture:_dye[_dyeIndex] atIndex:0];
        [e setTexture:_dye[1 - _dyeIndex] atIndex:1];
        [e setTexture:_vel[_velIndex] atIndex:2];
        dispatchGrid(e, dye, kDyeW, kDyeH);
        _dyeIndex = 1 - _dyeIndex;
    }
    [e endEncoding];
}

// Multisampled colour and depth live only in tile memory: nothing but the resolved picture is written out.
- (MTLRenderPassDescriptor *)meshTargets {
    if (!_adColor || _adColor.width != _hdr.width || _adColor.height != _hdr.height) {
        MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float width:_hdr.width height:_hdr.height mipmapped:NO];
        d.textureType = MTLTextureType2DMultisample; d.sampleCount = 4; d.usage = MTLTextureUsageRenderTarget;
        d.storageMode = [_device supportsFamily:MTLGPUFamilyApple1] ? MTLStorageModeMemoryless : MTLStorageModePrivate;
        _adColor = [_device newTextureWithDescriptor:d];
        d.pixelFormat = MTLPixelFormatDepth32Float;
        _adDepth = [_device newTextureWithDescriptor:d];
    }
    MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = _adColor;
    rp.colorAttachments[0].resolveTexture = _hdr;
    rp.colorAttachments[0].loadAction = MTLLoadActionDontCare;
    rp.colorAttachments[0].storeAction = MTLStoreActionMultisampleResolve;
    rp.depthAttachment.texture = _adDepth;
    rp.depthAttachment.loadAction = MTLLoadActionClear;
    rp.depthAttachment.clearDepth = 1.0;
    rp.depthAttachment.storeAction = MTLStoreActionDontCare;
    return rp;
}

// 134-138: one compute pass for camera and lifts, then four thousand morphing blocks and, for Melt, one great skin.
- (void)lifts:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u scene:(int)scene {
    int var = scene - HX_MORPH;
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBytes:&u length:sizeof u atIndex:0];
    for (int i = 0; i < 3; i++) [e setBuffer:_track[scene - HX_TRACKS][i] offset:0 atIndex:5 + i];
    [e setBuffer:_mfFrame offset:0 atIndex:1];
    dispatchGrid(e, _mfPrepare, 1, 1);
    [e endEncoding];
    id<MTLRenderCommandEncoder> r = [cb renderCommandEncoderWithDescriptor:[self meshTargets]];
    [r setVertexBytes:&u length:sizeof u atIndex:0];
    [r setFragmentBytes:&u length:sizeof u atIndex:0];
    [r setVertexBuffer:_mfFrame offset:0 atIndex:10];
    [r setFragmentBuffer:_mfFrame offset:0 atIndex:10];
    [r setRenderPipelineState:_mfSky[var >= 5 ? 2 : var]];
    [r setDepthStencilState:_adBack];
    [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [r setDepthStencilState:_adZ];
    [r setRenderPipelineState:_mfBlock];
    [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 * 9 * 6 instanceCount:var == 4 ? 1024 : 4096];
    if (var == 4) {
        [r setRenderPipelineState:_mfSkin];
        [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:256 * 192 * 6];
    }
    [r endEncoding];
}

// 174: ground, a quarter of a million particles added on top, then what stands in front of them.
- (void)maximum:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u {
    MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = _hdr;
    rp.colorAttachments[0].loadAction = MTLLoadActionDontCare;
    rp.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> r = [cb renderCommandEncoderWithDescriptor:rp];
    [r setVertexBytes:&u length:sizeof u atIndex:0];
    [r setFragmentBytes:&u length:sizeof u atIndex:0];
    for (int i = 0; i < 3; i++) {
        [r setVertexBuffer:_track[HX_MAXI - HX_TRACKS][i] offset:0 atIndex:5 + i];
        [r setFragmentBuffer:_track[HX_MAXI - HX_TRACKS][i] offset:0 atIndex:5 + i];
    }
    [r setRenderPipelineState:_mxBack];
    [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [r setRenderPipelineState:_mxDust];
    [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:6 instanceCount:262144];
    [r setRenderPipelineState:_mxFront];
    [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [r endEncoding];
}

- (void)airdrop:(id<MTLCommandBuffer>)cb uniforms:(Uniforms)u {
    id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
    [e setBytes:&u length:sizeof u atIndex:0];
    for (int i = 0; i < 3; i++) [e setBuffer:_track[HX_AIRDROP - HX_TRACKS][i] offset:0 atIndex:5 + i];
    [e setBuffer:_adMen offset:0 atIndex:1];
    [e setBuffer:_adCam offset:0 atIndex:2];
    dispatchGrid(e, _adPrepare, 230 + 44 + 1, 1);
    [e endEncoding];
    MTLRenderPassDescriptor *rp = [self meshTargets];
    id<MTLRenderCommandEncoder> r = [cb renderCommandEncoderWithDescriptor:rp];
    [r setVertexBytes:&u length:sizeof u atIndex:0];
    [r setFragmentBytes:&u length:sizeof u atIndex:0];
    [r setVertexBuffer:_adMen offset:0 atIndex:9];
    [r setVertexBuffer:_adCam offset:0 atIndex:10];
    [r setFragmentBuffer:_adCam offset:0 atIndex:10];
    for (int i = 0; i < 3; i++) [r setVertexBuffer:_track[HX_AIRDROP - HX_TRACKS][i] offset:0 atIndex:5 + i];
    [r setRenderPipelineState:_adSky];
    [r setDepthStencilState:_adBack];
    [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [r setDepthStencilState:_adZ];
    // silk, men, lines, aeroplanes, trees, farms: vertices each, instances, instances that throw a shadow
    const int notes = 230 + 44;                          // AD_BACK + AD_AHEAD
    const struct { int verts, inst, shade, sverts; } m[6] = {
        {48 * 7 * 6, notes, notes, 24 * 3 * 6}, {6 * 5 * 6, notes * 15, notes * 15, 5 * 3 * 6}, {18 * 6, notes, 0, 0},
        {24 * 24 * 6, 5 * 22, 5 * 6, 24 * 24 * 6}, {8 * 6 * 6, 81 * 12 * 3, 81 * 12 * 3, 6 * 4 * 6}, {48, 13 * 4, 13 * 4, 48}};
    for (int pass = 1; pass >= 0; pass--) {              // shadows first, then the things themselves
        float shadow = (float)pass;
        [r setVertexBytes:&shadow length:sizeof shadow atIndex:8];
        for (int i = 0; i < 6; i++) {
            int inst = pass ? m[i].shade : m[i].inst;
            if (!inst) continue;
            [r setRenderPipelineState:_adMesh[i]];
            // planes: only hull, wings, tail planes and fin cast, and each plane keeps its own 22 instance numbers
            if (i == 3 && pass) for (int p = 0; p < 5; p++) [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:m[i].sverts instanceCount:6 baseInstance:p * 22];
            else [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:pass ? m[i].sverts : m[i].verts instanceCount:inst];
        }
    }
    [r endEncoding];
}

- (id<MTLCommandBuffer>)encode:(id<MTLCommandBuffer>)cb pass:(MTLRenderPassDescriptor *)pass outW:(int)outW outH:(int)outH
          time:(double)t mouseX:(float)mx mouseY:(float)my simSteps:(int)steps {
    // A cut in the running show keeps the outgoing frame; a seek or a test shot has none to keep.
    HXSync next;
    hx_sync(t, &next);
    if ((int)next.scene != _lastScene) {
        BOOL running = _hdr && _lastScene >= 0 && fabs(t - _lastT) < 0.25;
        _prev = running ? _hdr : nil;
        _prevScene = running ? _lastScene : 0;
        if (running) _hdr = nil;
    }
    _lastT = t;
    [self resizeW:outW h:outH];
    HXSync y;
    Uniforms u = [self uniformsAt:t sync:&y];
    u.mouseX = mx; u.mouseY = my;
    float hist[HX_HIST * 4];
    hx_history(t, hist);
    int scene = (int)y.scene;
    BOOL sceneChanged = scene != _lastScene;
    if (sceneChanged) _simFrame = 0;
    // simulations grow fast at first, then settle to real time
    int n = _simFrame == 0 ? MAX(steps, 40) : _simFrame < 400 ? steps * 2 : steps;
    if (scene == SC_MYCO) [self simulate:cb uniforms:u steps:n];
    if (scene == SC_SKIN) [self react:cb uniforms:u steps:n];
    if (scene == SC_PRISM && (steps > 0 || _simFrame == 0)) [self photons:cb uniforms:u passes:_simFrame == 0 ? 12 : 1];
    if (scene == SC_REEF || scene == SC_TUNNEL) {
        double mid = _samples > 1 ? fmax(t - y.sceneTime, t - _shutter * 0.5) : t;  // middle of the open shutter
        HXSync ym;
        Uniforms m = [self uniformsAt:mid sync:&ym];
        m.mouseX = mx; m.mouseY = my;
        id<MTLComputePipelineState> cone = nil;
        if (scene == SC_REEF) cone = _cone[0];
        if (scene == SC_TUNNEL) cone = _cone[3];
        [self cones:cb uniforms:m history:hist with:cone];
    }
    if (scene == SC_KNOT) [self traceLines:cb uniforms:u with:_trace];
    if (scene == SC_FERRO || scene == SC_SOLAR) [self boil:cb uniforms:u time:t steps:n star:scene == SC_SOLAR];
    if (scene == SC_SOLAR) [self traceLines:cb uniforms:u with:_sunTrace];
    if (scene == SC_LASER) [self smoke:cb time:t steps:_simFrame == 0 ? 120 : steps];
    if (scene == SC_NORD) [self stir:cb time:t mouseX:mx mouseY:my steps:n force:_sky[0] dye:_sky[1]];
    if (scene == SC_QUANTUM) [self quantum:cb time:t steps:_simFrame == 0 ? n : steps];
    if (scene == SC_ECHO) [self mirror:cb uniforms:u beat:y.beat];
    if (scene == SC_TRUTH) {
        id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
        [e setBytes:&u length:sizeof u atIndex:0];
        [e setBuffer:_lineBuf offset:0 atIndex:1];
        dispatchGrid(e, _cast, kLineLen, kLines);
        [e endEncoding];
    }
    if (scene == SC_CHIMERA) [self chimera:cb time:t steps:n];
    if (scene == SC_CONCRETE) [self survey:cb uniforms:u];
    if (scene == SC_TAILS || scene == SC_WAY) [self small:cb scene:scene time:t mouseX:mx mouseY:my steps:steps];
    if (scene == SC_STORM2) [self storm:cb time:t mouseX:mx mouseY:my steps:_simFrame == 0 ? MAX(steps, 2) : steps];
    if (scene == SC_MELT) [self melt:cb time:t steps:steps];
    if (scene == SC_LASER) [self beams:cb uniforms:u history:hist];
    if (scene == SC_INK || scene == SC_SOAP) [self stir:cb time:t mouseX:mx mouseY:my steps:_simFrame == 0 ? n : steps force:_ink[0] dye:_ink[4]];
    Uniforms shutter[8];
    double began = t - y.sceneTime;
    for (int i = 0; i < _samples; ++i) {
        HXSync ys;
        shutter[i] = _samples == 1 ? u : [self uniformsAt:fmax(began, t - _shutter * (i + 0.5) / _samples) sync:&ys];
        if ((int)shutter[i].scene != scene) shutter[i] = u;
        shutter[i].mouseX = mx; shutter[i].mouseY = my;
    }
    if (scene == SC_HARP) {
        id<MTLComputeCommandEncoder> e = [cb computeCommandEncoder];
        [e setBytes:shutter length:_samples * sizeof(Uniforms) atIndex:0];
        [e setBuffer:_harp offset:0 atIndex:1];
        dispatchGrid(e, _harpSetup, 36, _samples);
        [e endEncoding];
    }
    _lastScene = scene;
    cb = [self lap:cb slot:0];

    if (scene == HX_AIRDROP) {
        [self airdrop:cb uniforms:u];
    } else if (scene == HX_MAXI) {
        [self maximum:cb uniforms:u];
    } else if (scene >= HX_MORPH && scene < HX_BERLIN) {
        [self lifts:cb uniforms:u scene:scene];
    } else {
    MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = _hdr;
    rp.colorAttachments[0].loadAction = MTLLoadActionClear;
    rp.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> r = [cb renderCommandEncoderWithDescriptor:rp];
    [r setBlendColorRed:0 green:0 blue:0 alpha:1.0f / (float)_samples];
    [r setFragmentBuffer:_text[scene == SC_LAST] offset:0 atIndex:1];
    [r setFragmentBytes:hist length:sizeof hist atIndex:2];
    if (scene == SC_LASER) { [r setFragmentBuffer:_beamBuf offset:0 atIndex:3]; [r setVertexBuffer:_beamBuf offset:0 atIndex:2]; }
    if (scene == SC_MELT) [r setFragmentBuffer:_crystal offset:0 atIndex:4];
    if (scene == SC_KNOT || scene == SC_TRUTH || scene == SC_SOLAR || scene == SC_STORM2 || scene == SC_TAILS) [r setVertexBuffer:_lineBuf offset:0 atIndex:3];
    id<MTLTexture> tex = nil, more = nil;
    if (scene == SC_MYCO) tex = _trail[_trailIndex];
    if (scene == SC_INK || scene == SC_SOAP || scene == SC_NORD) tex = _dye[_dyeIndex];
    if (scene == SC_SKIN) tex = _skin[_skinIndex];
    if (scene == SC_PRISM) tex = _caustic[_causticIndex];
    if (scene == SC_LASER || scene == SC_REEF || scene == SC_TUNNEL) tex = _hazeTex[0];
    if (scene == SC_FERRO) tex = _orbTex;
    if (scene == SC_SOLAR) tex = _orb[_orbIndex];
    if (scene == SC_QUANTUM) tex = _psiTex;
    if (scene == SC_ECHO) tex = _psiTex;
    if (scene == SC_CHIMERA) tex = _order[_orderIndex];
    if (scene == SC_LASER) more = _hazeTex[1];
    if (scene == SC_NORD) more = _land;
    if (scene == SC_INK || scene == SC_SOAP) more = _vel[_velIndex];
    [r setFragmentTexture:tex atIndex:0];
    [r setFragmentTexture:more atIndex:1];
    if (scene >= HX_CHIP && scene < HX_COLOSSAL) for (int i = 0; i < 3; i++) [r setFragmentBuffer:_chip[scene - HX_CHIP][i] offset:0 atIndex:5 + i];
    if (HX_IS_TRACK(scene)) for (int i = 0; i < 3; i++) [r setFragmentBuffer:_track[scene - HX_TRACKS][i] offset:0 atIndex:5 + i];
    if (scene == SC_WAY) [r setFragmentBuffer:_sunA[_sunA0] offset:0 atIndex:5];
    if (scene == SC_TAILS) [r setVertexBuffer:_agentBuf offset:0 atIndex:6];
    if (scene == SC_CONCRETE) {
        [r setFragmentBuffer:_cells[1] offset:0 atIndex:5];
        [r setFragmentBuffer:_cubes offset:0 atIndex:6];
    }
    if (scene == SC_STORM2) {
        [r setFragmentBuffer:_sunSet offset:0 atIndex:5];
        [r setFragmentBuffer:_sunSet offset:1024 atIndex:6];
        [r setFragmentTexture:_hazeTex[0] atIndex:0];
        [r setFragmentTexture:_sunCells[_sunC0] atIndex:1];
        [r setFragmentTexture:_sunMag atIndex:2];
        [r setVertexBuffer:_sunSet offset:0 atIndex:4];
        [r setVertexBuffer:_sunSet offset:1024 atIndex:5];
        [r setVertexBuffer:_agentBuf offset:0 atIndex:6];
        [r setVertexTexture:_sunMag atIndex:1];
    }
    id<MTLRenderPipelineState> pts = nil;
    NSUInteger count = 0;
    switch (scene) {
        case SC_STORM: pts = _storm; count = kSilk; break;
        case SC_KNOT: pts = _knot; count = kLines * kLineLen; break;
        case SC_TRUTH: pts = _truths; count = kLines * kLineLen; break;
        case SC_SOLAR: pts = _loops; count = kLines * kLineLen; break;
        case SC_STORM2: pts = _field; count = kSunLines * 1024; break;
        case SC_NORTH: case SC_RAIN: pts = _dust; count = 16 * 32768; break;
        case SC_ENDINGS: pts = _dust; count = 15 * 32768; break;
        case SC_SNOW: pts = _snow; count = kFlakes; break;
        default: break;
    }
    if (pts == _dust) [r setVertexBytes:hist length:sizeof hist atIndex:2];
    // at 100 Hz and up neighbouring frames sample different points of each pixel: the eye averages the pair
    BOOL pair = _rate >= 100;
    int skip = pair && (_tick++ & 1) ? _samples : 0;
    for (int i = 0; i < _samples; i++) {
        // R2 sequence: well spread in the pixel and, stratified, across the open shutter
        double a = fmod(0.5 + (i + skip + 1) * 0.7548776662, 1.0), b = fmod(0.5 + (i + skip + 1) * 0.5698402910, 1.0);
        Uniforms v = shutter[i];
        if (scene == SC_HARP) [r setFragmentBuffer:_harp offset:i * 2048 atIndex:5];
        if (_samples > 1 || pair) { v.jitterX = (float)((a - 0.5) / _width); v.jitterY = (float)((b - 0.5) / _height); }
        [r setVertexBytes:&v length:sizeof v atIndex:0];
        [r setFragmentBytes:&v length:sizeof v atIndex:0];
        [r setRenderPipelineState:_scene[scene]];
        [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
        if (pts) {
            [r setRenderPipelineState:pts];
            [r drawPrimitives:MTLPrimitiveTypePoint vertexStart:0 vertexCount:count];
        }
        if (scene == SC_STORM2) {
            [r setRenderPipelineState:_streak];
            [r drawPrimitives:MTLPrimitiveTypeLine vertexStart:0 vertexCount:kSunPlasma * 2];
        }
        if (scene == SC_TAILS) {
            [r setRenderPipelineState:_tails];
            [r drawPrimitives:MTLPrimitiveTypeLine vertexStart:0 vertexCount:kComets * (kTail - 1) * 2];
        }
        if (scene == SC_LASER) {
            [r setRenderPipelineState:_ribbon];
            [r drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4 instanceCount:kBeams];
        }
    }
    [r endEncoding];
    }
    cb = [self lap:cb slot:1];

    id<MTLComputeCommandEncoder> c = [cb computeCommandEncoder];
    [c setBytes:&u length:sizeof u atIndex:0];
    for (int i = 0; i < kBloom; i++) {
        [c setTexture:i ? _bd[i - 1] : _hdr atIndex:0];
        [c setTexture:_bd[i] atIndex:1];
        dispatchGrid(c, _down, _bd[i].width, _bd[i].height);
    }
    for (int i = kBloom - 2; i >= 0; i--) {
        [c setTexture:i == kBloom - 2 ? _bd[i + 1] : _bu[i + 1] atIndex:0];
        [c setTexture:_bu[i] atIndex:1];
        [c setTexture:_bd[i] atIndex:2];
        dispatchGrid(c, _up, _bu[i].width, _bu[i].height);
    }
    BOOL edr = pass.colorAttachments[0].texture.pixelFormat == MTLPixelFormatRGBA16Float;
    if (edr && _headroom > 1.0) {
        Uniforms m = u;
        m.frame = !sceneChanged && _rate > 0 ? (float)(1.0 - exp(-2.5 / _rate)) : 1.0f;  // settles in under a second, so beats still flash
        [c setBytes:&m length:sizeof m atIndex:0];
        [c setBuffer:_bins offset:0 atIndex:1];
        [c setBuffer:_meterBuf offset:0 atIndex:2];
        [c setTexture:_bd[1] atIndex:0];
        dispatchGrid(c, _meter[0], _bd[1].width, _bd[1].height);
        dispatchGrid(c, _meter[1], 1, 1);
    }
    [c endEncoding];

    u.resX = (float)outW; u.resY = (float)outH;  // post runs at output resolution
    char title[32] = {0};
    const Track *own = mod_is_external(scene - HX_TRACKS) ? mod_track(scene - HX_TRACKS) : 0;
    snprintf(title, sizeof title, "%d %s", hx_number(hx_slot(scene)), own && own->title[0] ? @(own->title).uppercaseString.UTF8String : kNames[scene]);
    if (_info) { snprintf(title, sizeof title, "%s", _info.UTF8String); u.sceneTime = 3; }  // the card stands still between typing and wiping
    id<MTLRenderCommandEncoder> p = [cb renderCommandEncoderWithDescriptor:pass];
    u.edr = edr ? (float)fmax(1.0, _headroom) : 0.0f;
    [p setRenderPipelineState:edr ? _postEDR : _post];
    [p setVertexBytes:&u length:sizeof u atIndex:0];
    [p setFragmentBytes:&u length:sizeof u atIndex:0];
    [p setFragmentBytes:title length:sizeof title atIndex:1];
    [p setFragmentBuffer:_meterBuf offset:0 atIndex:2];
    [p setFragmentTexture:_hdr atIndex:0];
    [p setFragmentTexture:_bu[0] atIndex:1];
    float cut[2] = {_prev ? (float)_prevScene : -1.0f, (float)(hx_slot(scene) & 1)};
    [p setFragmentBytes:cut length:sizeof cut atIndex:3];
    [p setFragmentTexture:_prev ? _prev : _hdr atIndex:2];
    [p drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [p endEncoding];
    return cb;
}
@end

#pragma mark - Self test

static double renderShot(Renderer *r, double t, int w, int h, int steps, NSString *file, double *lit) {
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm width:(NSUInteger)w height:(NSUInteger)h mipmapped:NO];
    d.usage = MTLTextureUsageRenderTarget;
    d.storageMode = MTLStorageModePrivate;
    id<MTLTexture> tex = [r.device newTextureWithDescriptor:d];
    NSUInteger row = ((NSUInteger)w * 4 + 255) & ~(NSUInteger)255;
    id<MTLBuffer> buf = [r.device newBufferWithLength:row * (NSUInteger)h options:MTLResourceStorageModeShared];
    MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = tex;
    rp.colorAttachments[0].loadAction = MTLLoadActionDontCare;
    rp.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLCommandBuffer> cb = [r commandBuffer];
    cb = [r encode:cb pass:rp outW:w outH:h time:t mouseX:0 mouseY:0 simSteps:steps];
    id<MTLBlitCommandEncoder> b = [cb blitCommandEncoder];
    [b copyFromTexture:tex sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0) sourceSize:MTLSizeMake((NSUInteger)w, (NSUInteger)h, 1)
              toBuffer:buf destinationOffset:0 destinationBytesPerRow:row destinationBytesPerImage:row * (NSUInteger)h];
    [b endEncoding];
    [cb commit];
    [cb waitUntilCompleted];
    if (cb.error) die([@"GPU error: " stringByAppendingString:cb.error.localizedDescription]);
    if (file) {
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:w pixelsHigh:h bitsPerSample:8 samplesPerPixel:4
            hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:w * 4 bitsPerPixel:32];
        unsigned char *dst = rep.bitmapData;
        const unsigned char *src = buf.contents;
        long on = 0;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            const unsigned char *s = src + (NSUInteger)y * row + x * 4;
            unsigned char *o = dst + ((long)y * w + x) * 4;
            o[0] = s[2]; o[1] = s[1]; o[2] = s[0]; o[3] = 255;
            on += s[0] + s[1] + s[2] > 60;
        }
        *lit = 100.0 * on / ((double)w * h);
        NSData *png = [rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        if (![png writeToFile:file atomically:YES]) die([@"cannot write " stringByAppendingString:file]);
    }
    return cb.GPUEndTime - cb.GPUStartTime;
}

// Read linear half-float output, converting extended sRGB back to P3 for
// peak checks. The stored RGB components may legitimately be negative.
static double previewOffset(int i) {
    // Thunder only illuminates the landscape during a lightning strike.
    return i == SC_TYPE ? 60.0*32/136 :
           i == 95 ? 14.0*60/76 + .02 : 12.3;
}

static void checkHDR(Renderer *r, double t, double peak) {
    const int w = 960, h = 540;
    MTLTextureDescriptor *desc = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float
                                        width:w height:h mipmapped:NO];
    desc.usage = MTLTextureUsageRenderTarget;
    desc.storageMode = MTLStorageModePrivate;
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    id<MTLTexture> tex = [r.device newTextureWithDescriptor:desc];
    pass.colorAttachments[0].texture = tex;
    pass.colorAttachments[0].loadAction = MTLLoadActionDontCare;
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLBuffer> out = [r.device newBufferWithLength:w*h*8 options:MTLResourceStorageModeShared];
    if (!out || !tex) die(@"HDR test allocation failed");
    r.headroom = peak;
    id<MTLCommandBuffer> cb = [r encode:[r commandBuffer] pass:pass outW:w outH:h time:t mouseX:0 mouseY:0 simSteps:0];
    id<MTLBlitCommandEncoder> b = [cb blitCommandEncoder];
    [b copyFromTexture:tex sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(0,0,0) sourceSize:MTLSizeMake(w,h,1)
               toBuffer:out destinationOffset:0 destinationBytesPerRow:w*8 destinationBytesPerImage:w*h*8];
    [b endEncoding];
    [cb commit]; [cb waitUntilCompleted];
    if (cb.error) die(cb.error.localizedDescription);
    const _Float16 *pixels = out.contents;
    float high = 0;
    int over = 0;
    for (int i = 0; i < w*h; ++i) {
        float x = pixels[4*i], y = pixels[4*i+1], z = pixels[4*i+2];
        if (!isfinite(x) || !isfinite(y) || !isfinite(z)) die(@"non-finite HDR output");
        float p = peak == 1 ? fmaxf(x,fmaxf(y,z)) :
            fmaxf(.82259f*x+.17753f*y, fmaxf(.03320f*x+.96680f*y,.01709f*x+.07240f*y+.91030f*z));
        high = fmaxf(high, p);
        over += p > 1.001f;
    }
    printf("scene %2d  %.0fx headroom  peak %.3f  %.3f%% above SDR white\n", hx_number(sceneAt(t)), peak, high, 100.*over/(w*h));
    if (high > peak * 1.002 || high < .01 || (peak > 1 && !over)) die(@"HDR range check failed");
}

static void selftest(Renderer *r, NSString *dir, int only) {
    NSError *e = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:&e]) die(e.localizedDescription);
    printf("shaders OK on %s\n", r.device.name.UTF8String);
    int fast = 0;
    for (int s0 = 0; s0 < HX_SHOW; s0++) @autoreleasepool {
        if (only >= 0 && s0 != only) continue;
        int i = hx_show[s0], number = hx_number(s0);
        double t = hx_scene_start(s0) + previewOffset(i), lit = 0;
        BOOL sim = NO
            || i == SC_MYCO
            || i == SC_INK
            || i == SC_SKIN
            || i == SC_PRISM
            || i == SC_SOAP
            || i == SC_QUANTUM
            || i == SC_FERRO
            || i == SC_SOLAR
            || i == SC_NORD
            || i == SC_LASER
            || i == SC_CHIMERA
            || i == SC_MELT
            || i == SC_STORM2
            || i == SC_TAILS
            || i == SC_WAY;
        for (int k = 0; k < (sim ? 24 : 1); k++) renderShot(r, sim ? t - (24 - k) * 0.25 : t, 1920, 1080, sim ? (i == SC_STORM2 ? 61 : 30) : 0, nil, &lit);  // warm up / grow
        double s = 1e9, lap[2] = {0, 0}, best[3] = {0, 0, 0};               // timing: one sample, best of five
        r.laps = lap;
        for (int k = 0; k < 5; k++) {
            double post = renderShot(r, t, 1920, 1080, sim ? 2 : 0, nil, &lit), all = lap[0] + lap[1] + post;
            if (all < s) { s = all; best[0] = lap[0]; best[1] = lap[1]; best[2] = post; }
        }
        r.laps = NULL;
        r.samples = 8; r.shutter = 0.5 / 60.0;                              // picture: eight
        renderShot(r, t, 1920, 1080, 0, [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"scene%02d.png", number]], &lit);
        r.samples = 1;
        printf("scene %2d  %6.2f ms GPU at 1080p  (compute %5.2f  scene %5.2f  post %4.2f)  %3.0f%% lit  %s%s%s\n", number, s * 1000.0, best[0] * 1000.0,
               best[1] * 1000.0, best[2] * 1000.0, lit, kNames[i], lit < 2 ? "  <-- SUSPICIOUSLY DARK" : "", s > 0.0167 ? "  <-- OVER 60 FPS BUDGET" : "");
        fast += s < 0.0083;
    }
    printf("%d of %d scenes fit 120 fps at 1080p\n", fast, only >= 0 ? 1 : HX_SHOW);
}

#pragma mark - View

@interface DemoView : MTKView <MTKViewDelegate>
@end

@implementation DemoView {
    Renderer *_r;
    dispatch_semaphore_t _inFlight;
    double _clock, _last, _simDebt, _gpu, _scaleTime, _statTime, _pollTime, _fps, _floor, _offset;
    double _late, _room, _cpu;  // seconds from here to the glass, measured; eased display headroom
    int _fixedFps;        // from --fps; 0 = whatever the display can do, up to 120
    int _level[HX_SHOW], _cap, _showing;
    id _link;             // CADisplayLink on macOS 14 and later
    double _beat;         // when the display will take the next frame; 0 = no link
    BOOL _hdr, _stats;
    float _mx, _my, _gx, _gy;
    int _frames;
    BOOL _halt, _muted, _loop;
}

- (instancetype)initWithFrame:(NSRect)f renderer:(Renderer *)r scene:(int)scene fps:(int)fps mute:(BOOL)mute loop:(BOOL)loop {
    if (!(self = [super initWithFrame:f device:r.device])) return nil;
    _r = r; _fps = fps > 0 ? fps : 60; _fixedFps = fps; _cap = kLevels - 1; _showing = -1; _late = 0.025; _room = 1; _muted = mute; _loop = loop;
    _inFlight = dispatch_semaphore_create(3);
    _last = _statTime = CACurrentMediaTime();
    self.colorPixelFormat = MTLPixelFormatRGBA16Float;
    CGColorSpaceRef cs = CGColorSpaceCreateWithName(kCGColorSpaceExtendedLinearSRGB);
    self.colorspace = cs;
    CGColorSpaceRelease(cs);
    ((CAMetalLayer *)self.layer).wantsExtendedDynamicRangeContent = YES;
    _hdr = YES;
    for (int i = 0; i < HX_SHOW; i++) _level[i] = kStart;
    self.framebufferOnly = YES;
    self.preferredFramesPerSecond = (NSInteger)_fps;
    _offset = [[NSUserDefaults standardUserDefaults] doubleForKey:@"avOffset"];
    hx_set_gain(mute ? 0.0f : 0.85f);
    [self seek:hx_scene_start(scene)];
    self.delegate = self;
    return self;
}

- (BOOL)acceptsFirstResponder { return YES; }

// Frames are paced by the display itself. MTKView's own timer (macOS 12 and 13) only approximates that.
- (void)viewDidMoveToWindow {
    [super viewDidMoveToWindow];
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000
    if (@available(macOS 14.0, *)) {
        if (!self.window || _link) return;
        CADisplayLink *l = [self displayLinkWithTarget:self selector:@selector(onRefresh:)];
        if (!l) return;
        self.enableSetNeedsDisplay = NO;
        self.paused = YES;
        _link = l;
        [self paceAt:_fps];
        [l addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    }
#endif
}

#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000
- (void)onRefresh:(CADisplayLink *)l API_AVAILABLE(macos(14.0)) {
    _beat = l.targetTimestamp;
    [self draw];
}
#endif

- (void)paceAt:(double)fps {
    _fps = fps;
    self.preferredFramesPerSecond = (NSInteger)fps;
#if __MAC_OS_X_VERSION_MAX_ALLOWED >= 140000
    if (@available(macOS 14.0, *)) {
        // min = max: a ProMotion panel must not drift to a lower rate
        if (_link) ((CADisplayLink *)_link).preferredFrameRateRange = CAFrameRateRangeMake((float)fps, (float)fps, (float)fps);
    }
#endif
}

- (void)seek:(double)t {
    double L = hx_length();
    _clock = t - floor(t / L) * L + 1e-6;
    _floor = _clock;  // never show the previous scene while the output latency drains
    ao_seek(_clock);
}

- (void)advance {
    double real = CACurrentMediaTime(), now = _beat > 0 ? _beat : real, dt = fmax(0, fmin(now - _last, 0.1));  // refresh times are even, timers are not
    _last = now;
    float k = (float)fmin(dt * 5.0, 1.0);
    _mx += (_gx - _mx) * k;
    _my += (_gy - _my) * k;
    if (_halt) return;
    int before = sceneAt(_clock);
    _clock += dt;
    if (now - _pollTime > 1.0) { _pollTime = now; ao_poll(); }
    double heard = ao_clock(), L = hx_length();
    if (heard >= 0) {  // follow what the speakers play: slide when close, jump when far off
        double err = heard + (now - real) + _offset - _clock;
        err -= L * round(err / L);
        _clock += fabs(err) < 0.25 ? err * fmin(dt * 3.0, 0.2) : err;
    }
    if (_loop && _clock >= hx_scene_start(before + 1)) [self seek:hx_scene_start(before)];
    else if (_clock >= L) { _clock -= L; _floor = 0; }
    if (_clock < _floor) _clock = _floor;
    else if (_clock > _floor + 3.0) _floor = 0;
    _simDebt = fmin(_simDebt + dt * 120.0, 6.0);
}

// The instant the frame being drawn will be on the glass.
- (double)shownTime {
    double t = _clock + _late, end = hx_length();
    if (_loop) end = hx_scene_start(sceneAt(_clock) + 1);
    return _loop ? fmin(t, end - 1e-3) : t < end ? t : t - end;
}

- (void)adaptQuality {
    int sc = sceneAt([self shownTime]), *lv = &_level[sc];
    if (sc != _showing) { _showing = sc; _gpu = 0; _scaleTime = _last; _cap = kLevels - 1; }
    // the refresh rate is never traded away: resolution and samples follow the budget
    double want = _fixedFps;
    if (!want) want = NSProcessInfo.processInfo.lowPowerModeEnabled ? 60 : fmin(120, fmax(60, (double)self.window.screen.maximumFramesPerSecond));
    if (want != _fps) { [self paceAt:want]; _gpu = 0; _scaleTime = _last; _cap = kLevels - 1; }
    double budget = 1.0 / _fps;
    if (_gpu > 0 && _last - _scaleTime > 0.4) {
        int was = *lv;
        double per = _gpu / ladderCost(was);
        if (_gpu > budget * 0.86) {
            while (*lv > 0 && per * ladderCost(*lv) > budget * 0.78) (*lv)--;
            _cap = *lv;  // that was too much for this scene: no second try, so the picture does not pump
        } else if (*lv < _cap && per * ladderCost(*lv + 1) < budget * 0.76) (*lv)++;
        if (*lv != was) { _scaleTime = _last; _gpu = 0; }
    }
    CAMetalLayer *layer = (CAMetalLayer *)self.layer;
    if (!layer.wantsExtendedDynamicRangeContent) layer.wantsExtendedDynamicRangeContent = YES;
    _r.scale = kLadder[*lv].scale;
    _r.samples = kLadder[*lv].spp;
    _r.rate = _fps;
    _r.shutter = 0.5 / _fps;  // 180 degrees
    double room = self.window.screen.maximumExtendedDynamicRangeColorComponentValue;
    if (room < 1) room = 1;
    // Follow reductions immediately. Ease into extra headroom without a fixed display cap.
    _room = fmin(room, _room + (room - _room) * (1.0 - exp(-5.0 / _fps)));
    _r.headroom = _hdr ? _room : 1.0;
}

- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size { (void)view; (void)size; }

- (void)drawInMTKView:(MTKView *)view {
    (void)view;
    int w = (int)self.drawableSize.width, h = (int)self.drawableSize.height;
    if (w < 1 || h < 1) { [self advance]; return; }
    dispatch_semaphore_wait(_inFlight, DISPATCH_TIME_FOREVER);  // all waiting comes first, so the clock is read as late as possible
    double cpu0;
    MTLRenderPassDescriptor *pass = self.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable = self.currentDrawable;
    if (!pass || !drawable) { dispatch_semaphore_signal(_inFlight); return; }
    cpu0 = CACurrentMediaTime();  // CPU cost of a frame, without the wait for the display
    [self advance];
    [self adaptQuality];
    id<MTLCommandBuffer> cb = [_r commandBuffer];
    int steps = (int)_simDebt;
    _simDebt -= steps;
    [_r encode:cb pass:pass outW:w outH:h time:[self shownTime] mouseX:_mx mouseY:_my simSteps:steps];
    dispatch_semaphore_t sem = _inFlight;
    int shown = _showing, level = _level[_showing];
    __weak DemoView *weak = self;
    [cb addCompletedHandler:^(id<MTLCommandBuffer> b) {
        dispatch_semaphore_signal(sem);
        double g = b.GPUEndTime - b.GPUStartTime;
        dispatch_async(dispatch_get_main_queue(), ^{
            DemoView *s = weak;
            // the first frames of a scene also warm up its simulation, and three may still be in flight
            if (s && s->_showing == shown && s->_level[shown] == level && s->_last - s->_scaleTime > 0.15) s->_gpu = s->_gpu == 0 ? g : s->_gpu * 0.9 + g * 0.1;
        });
    }];
    double drawn = _last;
    [drawable addPresentedHandler:^(id<MTLDrawable> d) {
        double late = d.presentedTime - drawn;
        if (d.presentedTime <= 0 || late < 0 || late > 0.15) return;  // dropped frame, or the app was not visible
        dispatch_async(dispatch_get_main_queue(), ^{
            DemoView *s = weak;
            if (s && !s->_halt) s->_late += (late - s->_late) * 0.03;
        });
    }];
    [cb presentDrawable:drawable];
    [cb commit];
    _cpu += (CACurrentMediaTime() - cpu0 - _cpu) * 0.05;

    _frames++;
    if (_last - _statTime > 0.5) {
        int i = _showing;
        self.window.title = [NSString stringWithFormat:@"HEPTALUX  %d %@  %.0f fps  %.1f ms GPU  %dx%d  %d spp%@%@", hx_number(i), @(kNames[hx_show[i]]),
                             _frames / (_last - _statTime), _gpu * 1000.0, _r.width, _r.height, _r.samples, _r.headroom > 1.01 ? [NSString stringWithFormat:@"  HDR %.1fx", _r.headroom] : @"", _loop ? @"  LOOP" : @""];
        _r.info = _stats ? [NSString stringWithFormat:@"%.0fFPS %dP %dX G%.1f C%.1f H%.1f", _frames / (_last - _statTime), _r.height, _r.samples, _gpu * 1000.0, _cpu * 1000.0, _r.headroom] : nil;
        _frames = 0;
        _statTime = _last;
    }
}

- (void)mouseDragged:(NSEvent *)e {
    NSPoint p = [self convertPoint:e.locationInWindow fromView:nil];
    _gx = (float)(p.x / fmax(self.bounds.size.width, 1) * 2 - 1);
    _gy = (float)(p.y / fmax(self.bounds.size.height, 1) * 2 - 1);
}
- (void)mouseDown:(NSEvent *)e { if (e.clickCount == 2) _gx = _gy = 0; }

- (BOOL)performKeyEquivalent:(NSEvent *)e {
    NSString *c = e.charactersIgnoringModifiers;
    if ((e.modifierFlags & NSEventModifierFlagCommand) && ([c isEqualToString:@"q"] || [c isEqualToString:@"w"])) {
        [NSApp terminate:nil];
        return YES;
    }
    return [super performKeyEquivalent:e];
}

- (void)keyDown:(NSEvent *)e {
    int cur = sceneAt(_clock);
    if (e.keyCode == 53) { [NSApp terminate:nil]; return; }
    if (e.keyCode == 124) { [self seek:hx_scene_start((cur + 1) % HX_SHOW)]; return; }
    if (e.keyCode == 123) { [self seek:hx_scene_start((cur + HX_SHOW - 1) % HX_SHOW)]; return; }
    NSString *s = e.charactersIgnoringModifiers.lowercaseString;
    if (s.length == 0) return;
    unichar c = [s characterAtIndex:0];
    int go = c >= '1' && c <= '9' ? c - '1' : c == '0' ? 9 : c == '-' || c == '+' ? 10 : c == '=' || c == '\\' ? 11 : -1;  // the number row, US or Norwegian
    if (c == 'z') go = 12;
    if (c == 'x') go = 13;
    if (c == 'c') go = 14;
    static const unsigned short row[9] = {18, 19, 20, 21, 23, 22, 26, 28, 25};  // key codes of 1-9
    if (c == 'a') go = 24;
    if (c == 's') go = 25;
    if (c == 'd') go = 26;
    if (c == 'g') go = 27;
    if (c == 'v') go = 28;
    if (c == 'b') go = 29;
    if (c == 'n') go = 30;
    if (c == 'j') go = 31;
    if (c == 'k') go = 32;
    if (c == 't') go = 33;
    if (c == 'y') go = 34;
    if (c == 'u') go = 35;
    if (c == 'o') go = 36;
    if (c == 'p') go = 37;
    if (c == 'q') go = 38;
    if (c == 'w') go = 39;
    if (c == 'e') go = 40;
    if (c == '[') go = SC_LAST;
    static const unsigned short fkeys[10] = {122,120,99,118,96,97,98,100,101,109};  // F1-F10
    for (int i = 0; i < 10; i++) if (e.keyCode == fkeys[i]) go = e.modifierFlags & NSEventModifierFlagOption ? (e.modifierFlags & NSEventModifierFlagControl ? (e.modifierFlags & NSEventModifierFlagShift && i < 5 ? HX_TRACKS + 10 : HX_TRACKS) : e.modifierFlags & NSEventModifierFlagShift ? HX_FORCES : HX_PRINTS) + i : e.modifierFlags & NSEventModifierFlagShift ? HX_WORKS + i : i < 8 ? HX_COLOSSAL + i : go;
    if (e.modifierFlags & NSEventModifierFlagOption) {
        static const unsigned short studies[10] = {18,19,20,21,23,22,26,28,25,29};
        NSEventModifierFlags both = NSEventModifierFlagControl | NSEventModifierFlagShift;
        for (int i = 0; i < 10; i++) if (e.keyCode == studies[i]) go = (e.modifierFlags & both) == both ? (i < HX_COLOSSAL - HX_CHIP ? HX_CHIP + i : go) : (e.modifierFlags & NSEventModifierFlagControl ? HX_EPIC : e.modifierFlags & NSEventModifierFlagShift ? HX_HOUSE : HX_STUDIES) + i;
    } else if (e.modifierFlags & NSEventModifierFlagShift)
        for (int i = 0; i < 9; i++) if (e.keyCode == row[i]) go = 15 + i;
    const NSEventModifierFlags all3 = NSEventModifierFlagOption | NSEventModifierFlagControl | NSEventModifierFlagShift;
    for (int i = 5; i < 10; i++) if (e.keyCode == fkeys[i] && (e.modifierFlags & all3) == all3) go = HX_MORPH + i - 5;
    static const unsigned short zxcvb[5] = {6, 7, 8, 9, 11};
    for (int i = 0; i < 5; i++) if (e.keyCode == zxcvb[i] && (e.modifierFlags & all3) == all3) go = HX_MORPH + 5 + i;
    static const unsigned short home[10] = {0,1,2,3,5,4,38,40,37,41};        // A S D F G H J K L ;
    for (int i = 0; i < 10; i++) if (e.keyCode == home[i] && (e.modifierFlags & all3) == all3) go = HX_THX + i;
    static const unsigned short low[10] = {6,7,8,9,11,45,46,43,47,44};      // Z X C V B N M , . /
    for (int i = 0; i < 10; i++) if (e.keyCode == low[i] && (e.modifierFlags & all3) == all3) go = HX_SID + i;
    for (int i = 0; i < 10; i++) if (e.keyCode == low[i] && (e.modifierFlags & all3) == (NSEventModifierFlagControl | NSEventModifierFlagShift)) go = HX_SID2 + i;
    for (int i = 0; i < 10; i++) if (e.keyCode == home[i] && (e.modifierFlags & all3) == (NSEventModifierFlagControl | NSEventModifierFlagShift)) go = HX_SID3 + i;
    static const unsigned short top[10] = {12,13,14,15,17,16,32,34,31,35};     // Q W E R T Y U I O P
    for (int i = 0; i < 10; i++) if (e.keyCode == top[i] && (e.modifierFlags & all3) == all3) go = HX_BERLIN + i;
    if (go >= 0) { if (hx_slot(go) >= 0) [self seek:hx_scene_start(hx_slot(go))]; }
    else if (c == ' ') { _halt = !_halt; hx_set_paused(_halt); }
    else if (c == 'f') [self.window toggleFullScreen:nil];
    else if (c == 'h') _hdr = !_hdr;
    else if (c == 'i') { _stats = !_stats; if (!_stats) _r.info = nil; }
    else if (c == 'l') _loop = !_loop;
    else if (c == 'm') { _muted = !_muted; hx_set_gain(_muted ? 0.0f : 0.85f); }
    else if (c == ',' || c == '.') {  // picture earlier / later against the sound, 10 ms a press
        _offset = fmin(0.5, fmax(-0.5, _offset + (c == ',' ? 0.01 : -0.01)));
        [[NSUserDefaults standardUserDefaults] setDouble:_offset forKey:@"avOffset"];
        fprintf(stderr, "picture %+.0f ms against the sound\n", -_offset * 1000.0);
    }
    else if (c == 'r') {
        NSString *err = [_r reload];
        fprintf(stderr, "%s\n", err ? [@"reload failed, keeping the old shaders:\n" stringByAppendingString:err].UTF8String : "shaders reloaded");
    }
}
@end

#pragma mark - App

@interface AppDelegate : NSObject <NSApplicationDelegate>
@end
@implementation AppDelegate
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)app { (void)app; return YES; }
@end

static void displays(void) {
    [NSApplication sharedApplication];
    for (NSScreen *s in NSScreen.screens) {
        double hdr = s.maximumPotentialExtendedDynamicRangeColorComponentValue;
        printf("%s: %ld Hz, HDR up to %.1f x SDR white, P3 %s%s\n", s.localizedName.UTF8String, (long)s.maximumFramesPerSecond, hdr,
               [s canRepresentDisplayGamut:NSDisplayGamutP3] ? "yes" : "no", hdr < 1.05 ? "  <-- no HDR on this display (or it is switched off)" : "");
    }
    if (NSProcessInfo.processInfo.lowPowerModeEnabled) printf("Low Power Mode is on: macOS limits the display to 60 Hz\n");
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        int scene = 0, fps = 0;  // 0 = the refresh rate of the display, up to 120
        BOOL windowed = NO, mute = NO, loop = NO, hdrTest = NO, selected = NO;
        NSString *res = [NSBundle mainBundle].resourcePath, *module = nil, *test = nil, *device = nil;
        for (int i = 1; i < argc; i++) {
            NSString *a = @(argv[i]), *v = i + 1 < argc ? @(argv[i + 1]) : nil;
            if ([a isEqualToString:@"--test-hdr"]) hdrTest = YES;
            else if ([a isEqualToString:@"--loop"]) loop = YES;
            else if ([a isEqualToString:@"--cracktro"]) { scene = hx_find(HX_MAXI + 1); selected = loop = YES; }
            else if ([a isEqualToString:@"--window"]) windowed = YES;
            else if ([a isEqualToString:@"--mute"]) mute = YES;
            else if ([a isEqualToString:@"--scene"] && hx_find(v.intValue) >= 0) { scene = hx_find(v.intValue); selected = YES; i++; }
            else if ([a isEqualToString:@"--fps"] && v.intValue >= 24 && v.intValue <= 240) { fps = v.intValue; i++; }
            else if ([a isEqualToString:@"--resources"] && v) { res = v; i++; }
            else if ([a isEqualToString:@"--module"] && v) { module = v; loop = YES; i++; }
            else if ([a isEqualToString:@"--device"] && v) { device = v; i++; }
            else if ([a isEqualToString:@"--list-devices"]) { ao_list(); return 0; }
            else if ([a isEqualToString:@"--display"]) { displays(); return 0; }
            else if ([a isEqualToString:@"--selftest"] && v) { test = v; i++; }
            else {
                printf("heptalux [--cracktro] [--scene 1-194] [--loop] [--window] [--mute] [--fps 24-240]\n"
                       "         [--resources DIR]    use DIR/Shaders and DIR/scroller.txt\n"
                       "         [--module FILE]      play THX, AHX, HVL, MOD, STM, S3M, XM or IT; --scene 118-132 or 134-194 picks the picture\n"
                       "         [--device NAME]      play on this output instead of the system default\n"
                       "         [--list-devices]     print output devices, then exit\n"
                       "         [--display]          print refresh rate and HDR headroom of each display, then exit\n"
                       "         [--test-hdr]  check scenes 42-132 at 1x, 2x, 4x and 8x headroom\n"
                       "         [--selftest OUTDIR]  render scenes to PNG with GPU timings, then exit\n");
                return [a isEqualToString:@"--help"] ? 0 : 1;
            }
        }
        mod_dir([res stringByAppendingPathComponent:@"Modules"].UTF8String);
        if (module) {
            int id = hx_show[scene];
            if (id < HX_TRACKS || id >= HX_TRACKS + MOD_TRACKS) scene = hx_slot(id = HX_TRACKS + 10);     // the record: a picture that takes any number of voices
            mod_external(module.UTF8String, id - HX_TRACKS); selected = YES;
        }
        id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
        if (!gpu) die(@"no Metal device");
        Renderer *r = [[Renderer alloc] initWithDevice:gpu resources:res];
        if (hdrTest) {
            if (selected && (hx_show[scene] < HX_STUDIES || hx_show[scene] == SC_LAST))
                die(@"--test-hdr accepts study scenes 42 through 132");
            for (int i = 0; i < HX_SHOW; ++i) {
                int id = hx_show[i];
                if (selected ? i != scene : id < HX_STUDIES || id == SC_LAST) continue;
                for (int peak = 1; peak <= 8; peak *= 2) @autoreleasepool {
                    checkHDR(r, hx_scene_start(i) + previewOffset(id), peak);
                }
            }
            return 0;
        }
        if (test) { selftest(r, test, selected ? scene : -1); return 0; }

        NSApplication *app = [NSApplication sharedApplication];
        app.activationPolicy = NSApplicationActivationPolicyRegular;
        AppDelegate *del = [AppDelegate new];
        app.delegate = del;
        NSRect f = NSMakeRect(0, 0, 1280, 720);
        NSWindow *w = [[NSWindow alloc] initWithContentRect:f
            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable | NSWindowStyleMaskResizable
            backing:NSBackingStoreBuffered defer:NO];
        w.releasedWhenClosed = NO;
        w.collectionBehavior = NSWindowCollectionBehaviorFullScreenPrimary;
        w.title = @"HEPTALUX";
        ao_start(device.UTF8String);
        DemoView *v = [[DemoView alloc] initWithFrame:f renderer:r scene:scene fps:fps mute:mute loop:loop];
        w.contentView = v;
        [w center];
        [w makeKeyAndOrderFront:nil];
        [w makeFirstResponder:v];
        [app activateIgnoringOtherApps:YES];
        if (!windowed) dispatch_async(dispatch_get_main_queue(), ^{ [w toggleFullScreen:nil]; });
        [app run];
    }
    return 0;
}
