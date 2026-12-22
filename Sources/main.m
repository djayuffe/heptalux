// HEPTALUX host: window, Metal frame graph, audio, input. Built with -fobjc-arc.
#import <AppKit/AppKit.h>
#import <Metal/Metal.h>
#import <MetalKit/MetalKit.h>
#import <QuartzCore/QuartzCore.h>
#include "AudioOut.h"
#include "Synth.h"

// Mirrors `struct U` in 00_Common.metal: 24 packed floats.
typedef struct {
    float resX, resY, time, sceneTime;
    float beat, kick, snare, hat;
    float bass, arp, lead, note;
    float chord, chordBeats, bar, bpm;
    float phase, scene, frame, trans;
    float mouseX, mouseY, textLen, pad;
} Uniforms;
_Static_assert(sizeof(Uniforms) == 96, "Uniforms must match the shader");

enum { kSparks = 1464 * 1024, kAgents = 1 << 20, kTrailW = 1280, kTrailH = 720, kBloom = 6,
       kGrains = 600000, kSilk = 1 << 20, kFire = 480000, kSkinW = 1024, kSkinH = 384, kReact = 6, kInkW = 512, kInkH = 288, kJacobi = 16,
       SC_LOOM = 2, SC_MYCO = 3, SC_SAND = 7, SC_INK = 8, SC_STORM = 13, SC_SKIN = 17, SC_FIRE = 22, SC_LAST = 23 };
static const double kMaxPixels = 2560.0 * 1440.0;
static NSString *const kNames[HX_SCENES] = {@"RASTER HORIZON", @"FERRO HEART", @"HOPF LOOM", @"MYCELIUM",
                                            @"PRISM ENGINE", @"CURVED CITY", @"GLASS REEF", @"SINGING SAND",
                                            @"INK STORM", @"120-CELL", @"NORDLYS", @"BEAT TUNNEL",
                                            @"BIOLUME", @"STRANGE WEATHER", @"SOLAR FORGE", @"FIVEFOLD SEA",
                                            @"POLES AND ZEROS", @"TURING SKIN", @"LASER HALL", @"INFINITE CLOCK",
                                            @"OTHER SIDE", @"SOAP OPERA", @"MIDNIGHT", @"LAST RASTER"};

static int sceneAt(double t) {
    int i = 0;
    while (i < HX_SCENES - 1 && t >= hx_scene_start(i + 1)) i++;
    return i;
}

static void die(NSString *s) {
    fprintf(stderr, "%s\n", s.UTF8String);
    exit(1);
}

#pragma mark - Renderer

@interface Renderer : NSObject
@property(nonatomic, readonly) id<MTLDevice> device;
@property(nonatomic) double scale;
@property(nonatomic, readonly) int width, height;
- (instancetype)initWithDevice:(id<MTLDevice>)device resources:(NSString *)path;
- (NSString *)reload;  // nil on success, otherwise the compiler's message
- (id<MTLCommandBuffer>)commandBuffer;
- (void)encode:(id<MTLCommandBuffer>)cb pass:(MTLRenderPassDescriptor *)pass outW:(int)w outH:(int)h
          time:(double)t mouseX:(float)mx mouseY:(float)my simSteps:(int)steps;
@end

@implementation Renderer {
    id<MTLCommandQueue> _queue;
    NSString *_path;
    id<MTLRenderPipelineState> _scene[HX_SCENES], _points, _sand, _storm, _fire, _post;
    id<MTLComputePipelineState> _agents, _diffuse, _down, _up;
    id<MTLComputePipelineState> _react, _ink[5];  // velocity, divergence, jacobi, project, dye
    id<MTLBuffer> _text[2], _agentBuf, _depositBuf;
    id<MTLTexture> _hdr, _bd[kBloom], _bu[kBloom], _trail[2];
    id<MTLTexture> _vel[2], _prs[2], _div, _dye[2], _skin[2];
    int _trailIndex, _velIndex, _prsIndex, _dyeIndex, _skinIndex, _simFrame, _lastScene;
}

- (instancetype)initWithDevice:(id<MTLDevice>)device resources:(NSString *)path {
    if (!(self = [super init])) return nil;
    _device = device;
    _path = [path copy];
    _scale = 1.0;
    _lastScene = -1;
    _queue = [device newCommandQueue];
    _agentBuf = [device newBufferWithLength:kAgents * 16 options:MTLResourceStorageModePrivate];
    _depositBuf = [device newBufferWithLength:kTrailW * kTrailH * 12 options:MTLResourceStorageModePrivate];
    if (!_queue || !_agentBuf || !_depositBuf) die(@"cannot allocate Metal resources");
    for (int i = 0; i < 2; i++) _trail[i] = [self textureW:kTrailW h:kTrailH usage:MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite];
    MTLTextureUsage rw = MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite;
    for (int i = 0; i < 2; i++) {
        _vel[i] = [self textureW:kInkW h:kInkH usage:rw];
        _prs[i] = [self textureW:kInkW h:kInkH usage:rw];
        _dye[i] = [self textureW:kTrailW h:kTrailH usage:rw];
        _skin[i] = [self textureW:kSkinW h:kSkinH usage:rw];
    }
    _div = [self textureW:kInkW h:kInkH usage:rw];
    id<MTLCommandBuffer> cb = [_queue commandBuffer];
    id<MTLBlitCommandEncoder> b = [cb blitCommandEncoder];
    [b fillBuffer:_depositBuf range:NSMakeRange(0, kTrailW * kTrailH * 12) value:0];
    [b endEncoding];
    [cb commit];
    NSString *err = [self reload];
    if (err) die([@"startup failed:\n" stringByAppendingString:err]);
    return self;
}

- (id<MTLTexture>)textureW:(int)w h:(int)h usage:(MTLTextureUsage)usage {
    MTLTextureDescriptor *d = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float width:(NSUInteger)w height:(NSUInteger)h mipmapped:NO];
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
        c.sourceRGBBlendFactor = c.destinationRGBBlendFactor = MTLBlendFactorOne;
        c.sourceAlphaBlendFactor = c.destinationAlphaBlendFactor = MTLBlendFactorOne;
    }
    NSError *e = nil;
    id<MTLRenderPipelineState> p = [_device newRenderPipelineStateWithDescriptor:d error:&e];
    if (!p) *err = [NSString stringWithFormat:@"%@: %@", f, e.localizedDescription];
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
    NSString *const fs[HX_SCENES] = {@"fs_horizon", @"fs_ferro", @"fs_loombg", @"fs_myco", @"fs_prism", @"fs_city", @"fs_reef",
                                      @"fs_sandbg", @"fs_ink", @"fs_cell", @"fs_nordlys", @"fs_tunnel",
                                      @"fs_biolume", @"fs_loombg", @"fs_solar", @"fs_sea",
                                      @"fs_poles", @"fs_turing", @"fs_laser", @"fs_clock", @"fs_wormhole", @"fs_soap", @"fs_night", @"fs_last"};
    id<MTLRenderPipelineState> sc[HX_SCENES];
    for (int i = 0; i < HX_SCENES; i++) sc[i] = [self pipe:lib vs:@"vs_full" fs:fs[i] format:MTLPixelFormatRGBA16Float add:NO error:&err];
    id<MTLRenderPipelineState> pt = [self pipe:lib vs:@"vs_loom" fs:@"fs_loom" format:MTLPixelFormatRGBA16Float add:YES error:&err];
    id<MTLRenderPipelineState> sa = [self pipe:lib vs:@"vs_sand" fs:@"fs_loom" format:MTLPixelFormatRGBA16Float add:YES error:&err];
    id<MTLRenderPipelineState> st = [self pipe:lib vs:@"vs_storm" fs:@"fs_loom" format:MTLPixelFormatRGBA16Float add:YES error:&err];
    id<MTLRenderPipelineState> fw = [self pipe:lib vs:@"vs_midnight" fs:@"fs_loom" format:MTLPixelFormatRGBA16Float add:YES error:&err];
    id<MTLComputePipelineState> re = [self kernel:lib name:@"turing_step" error:&err];
    NSString *const ks[5] = {@"ink_velocity", @"ink_divergence", @"ink_jacobi", @"ink_project", @"ink_dye"};
    id<MTLComputePipelineState> ik[5];
    for (int i = 0; i < 5; i++) ik[i] = [self kernel:lib name:ks[i] error:&err];
    id<MTLRenderPipelineState> po = [self pipe:lib vs:@"vs_full" fs:@"fs_post" format:MTLPixelFormatBGRA8Unorm add:NO error:&err];
    id<MTLComputePipelineState> ag = [self kernel:lib name:@"myco_agents" error:&err], df = [self kernel:lib name:@"myco_diffuse" error:&err];
    id<MTLComputePipelineState> dn = [self kernel:lib name:@"bloom_down" error:&err], up = [self kernel:lib name:@"bloom_up" error:&err];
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

    for (int i = 0; i < HX_SCENES; i++) _scene[i] = sc[i];
    for (int i = 0; i < 5; i++) _ink[i] = ik[i];
    _points = pt; _sand = sa; _storm = st; _fire = fw; _react = re; _post = po; _agents = ag; _diffuse = df; _down = dn; _up = up;
    _text[0] = tx[0]; _text[1] = tx[1];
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
        _bu[i] = [self textureW:w h:h usage:MTLTextureUsageShaderRead | MTLTextureUsageShaderWrite];
    }
}

- (id<MTLCommandBuffer>)commandBuffer { return [_queue commandBuffer]; }

static void dispatchGrid(id<MTLComputeCommandEncoder> e, id<MTLComputePipelineState> p, NSUInteger w, NSUInteger h) {
    [e setComputePipelineState:p];
    NSUInteger tw = p.threadExecutionWidth, th = h == 1 ? 1 : MIN((NSUInteger)16, MAX((NSUInteger)1, p.maxTotalThreadsPerThreadgroup / tw));
    [e dispatchThreads:MTLSizeMake(w, h, 1) threadsPerThreadgroup:MTLSizeMake(tw, th, 1)];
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

- (Uniforms)uniformsAt:(double)t sync:(HXSync *)y {
    hx_sync(t, y);
    return (Uniforms){.resX = (float)_width, .resY = (float)_height, .time = (float)t, .sceneTime = y->sceneTime,
        .beat = y->beat, .kick = y->kick, .snare = y->snare, .hat = y->hat, .bass = y->bass, .arp = y->arp, .lead = y->lead, .note = y->note,
        .chord = y->chord, .chordBeats = y->chordBeats, .bar = y->bar, .bpm = y->bpm,
        .phase = y->phase, .scene = y->scene, .trans = y->trans, .textLen = (float)_text[(int)y->scene == SC_LAST].length};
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
- (void)stir:(id<MTLCommandBuffer>)cb time:(double)t mouseX:(float)mx mouseY:(float)my steps:(int)steps {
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
        dispatchGrid(e, _ink[0], kInkW, kInkH);
        _velIndex = 1 - _velIndex;
        [e setTexture:_vel[_velIndex] atIndex:0];
        [e setTexture:_div atIndex:1];
        dispatchGrid(e, _ink[1], kInkW, kInkH);
        [e setTexture:_div atIndex:2];
        for (int k = 0; k < kJacobi; k++) {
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
        [e setTexture:_dye[_dyeIndex] atIndex:0];
        [e setTexture:_dye[1 - _dyeIndex] atIndex:1];
        [e setTexture:_vel[_velIndex] atIndex:2];
        dispatchGrid(e, _ink[4], kTrailW, kTrailH);
        _dyeIndex = 1 - _dyeIndex;
    }
    [e endEncoding];
}

- (void)encode:(id<MTLCommandBuffer>)cb pass:(MTLRenderPassDescriptor *)pass outW:(int)outW outH:(int)outH
          time:(double)t mouseX:(float)mx mouseY:(float)my simSteps:(int)steps {
    [self resizeW:outW h:outH];
    HXSync y;
    Uniforms u = [self uniformsAt:t sync:&y];
    u.mouseX = mx; u.mouseY = my;
    float hist[HX_HIST * 4];
    hx_history(t, hist);
    int scene = (int)y.scene;
    if (scene != _lastScene) _simFrame = 0;
    // simulations grow fast at first, then settle to real time
    int n = _simFrame == 0 ? MAX(steps, 40) : _simFrame < 400 ? steps * 2 : steps;
    if (scene == SC_MYCO) [self simulate:cb uniforms:u steps:n];
    if (scene == SC_SKIN) [self react:cb uniforms:u steps:n];
    if (scene == SC_INK) [self stir:cb time:t mouseX:mx mouseY:my steps:_simFrame == 0 ? n : steps];
    _lastScene = scene;

    MTLRenderPassDescriptor *rp = [MTLRenderPassDescriptor renderPassDescriptor];
    rp.colorAttachments[0].texture = _hdr;
    rp.colorAttachments[0].loadAction = MTLLoadActionDontCare;
    rp.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> r = [cb renderCommandEncoderWithDescriptor:rp];
    [r setRenderPipelineState:_scene[scene]];
    [r setFragmentBytes:&u length:sizeof u atIndex:0];
    [r setFragmentBuffer:_text[scene == SC_LAST] offset:0 atIndex:1];
    [r setFragmentBytes:hist length:sizeof hist atIndex:2];
    [r setFragmentTexture:scene == SC_INK ? _dye[_dyeIndex] : scene == SC_SKIN ? _skin[_skinIndex] : _trail[_trailIndex] atIndex:0];
    [r setFragmentTexture:_vel[_velIndex] atIndex:1];
    [r drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    id<MTLRenderPipelineState> pts = scene == SC_LOOM ? _points : scene == SC_SAND ? _sand : scene == SC_STORM ? _storm : scene == SC_FIRE ? _fire : nil;
    if (pts) {
        [r setRenderPipelineState:pts];
        [r setVertexBytes:&u length:sizeof u atIndex:0];
        [r drawPrimitives:MTLPrimitiveTypePoint vertexStart:0
              vertexCount:scene == SC_LOOM ? kSparks : scene == SC_SAND ? kGrains : scene == SC_STORM ? kSilk : kFire];
    }
    [r endEncoding];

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
    [c endEncoding];

    u.resX = (float)outW; u.resY = (float)outH;  // post runs at output resolution
    char title[32] = {0};
    snprintf(title, sizeof title, "%d %s", scene + 1, kNames[scene].UTF8String);
    id<MTLRenderCommandEncoder> p = [cb renderCommandEncoderWithDescriptor:pass];
    [p setRenderPipelineState:_post];
    [p setFragmentBytes:&u length:sizeof u atIndex:0];
    [p setFragmentBytes:title length:sizeof title atIndex:1];
    [p setFragmentTexture:_hdr atIndex:0];
    [p setFragmentTexture:_bu[0] atIndex:1];
    [p drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [p endEncoding];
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
    [r encode:cb pass:rp outW:w outH:h time:t mouseX:0 mouseY:0 simSteps:steps];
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

static void selftest(Renderer *r, NSString *dir) {
    NSError *e = nil;
    if (![[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:&e]) die(e.localizedDescription);
    printf("shaders OK on %s\n", r.device.name.UTF8String);
    for (int i = 0; i < HX_SCENES; i++) @autoreleasepool {
        double t = hx_scene_start(i) + 12.3, lit = 0;
        BOOL sim = i == SC_MYCO || i == SC_INK || i == SC_SKIN;
        for (int k = 0; k < (sim ? 24 : 1); k++) renderShot(r, sim ? t - (24 - k) * 0.25 : t, 1920, 1080, sim ? 30 : 0, nil, &lit);  // warm up / grow
        double s = renderShot(r, t, 1920, 1080, sim ? 2 : 0, [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"scene%02d.png", i + 1]], &lit);
        printf("scene %2d  %6.2f ms GPU at 1080p  %3.0f%% lit  %s%s\n", i + 1, s * 1000.0, lit, kNames[i].UTF8String, lit < 2 ? "  <-- SUSPICIOUSLY DARK" : "");
    }
}

#pragma mark - View

@interface DemoView : MTKView <MTKViewDelegate>
@end

@implementation DemoView {
    Renderer *_r;
    dispatch_semaphore_t _inFlight;
    double _clock, _last, _simDebt, _gpu, _scaleTime, _statTime, _pollTime, _fps, _floor, _offset;
    float _mx, _my, _gx, _gy;
    int _frames;
    BOOL _halt, _muted, _loop;
}

- (instancetype)initWithFrame:(NSRect)f renderer:(Renderer *)r scene:(int)scene fps:(int)fps mute:(BOOL)mute loop:(BOOL)loop {
    if (!(self = [super initWithFrame:f device:r.device])) return nil;
    _r = r; _fps = fps; _muted = mute; _loop = loop;
    _inFlight = dispatch_semaphore_create(3);
    _last = _statTime = CACurrentMediaTime();
    self.colorPixelFormat = MTLPixelFormatBGRA8Unorm;
    self.framebufferOnly = YES;
    self.preferredFramesPerSecond = fps;
    _offset = [[NSUserDefaults standardUserDefaults] doubleForKey:@"avOffset"];
    hx_set_gain(mute ? 0.0f : 0.85f);
    [self seek:hx_scene_start(scene)];
    self.delegate = self;
    return self;
}

- (BOOL)acceptsFirstResponder { return YES; }

- (void)seek:(double)t {
    double L = hx_length();
    _clock = t - floor(t / L) * L + 1e-6;
    _floor = _clock;  // never show the previous scene while the output latency drains
    ao_seek(_clock);
}

- (void)advance {
    double now = CACurrentMediaTime(), dt = fmin(now - _last, 0.1);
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
        double err = heard + _offset - _clock;
        err -= L * round(err / L);
        _clock += fabs(err) < 0.25 ? err * 0.06 : err;
    }
    if (_loop && _clock >= hx_scene_start(before + 1)) [self seek:hx_scene_start(before)];
    else if (_clock >= L) { _clock -= L; _floor = 0; }
    if (_clock < _floor) _clock = _floor;
    else if (_clock > _floor + 3.0) _floor = 0;
    _simDebt = fmin(_simDebt + dt * 120.0, 6.0);
}

- (void)adaptResolution {
    if (_gpu <= 0 || _last - _scaleTime < 0.8) return;
    double budget = 1.0 / _fps;
    if (_gpu > budget * 0.85 && _r.scale > 0.4) _r.scale = fmax(0.4, _r.scale - 0.1);
    else if (_gpu < budget * 0.45 && _r.scale < 1.0) _r.scale = fmin(1.0, _r.scale + 0.1);
    else return;
    _scaleTime = _last;
    _gpu = 0;
}

- (void)mtkView:(MTKView *)view drawableSizeWillChange:(CGSize)size { (void)view; (void)size; }

- (void)drawInMTKView:(MTKView *)view {
    (void)view;
    [self advance];
    [self adaptResolution];
    int w = (int)self.drawableSize.width, h = (int)self.drawableSize.height;
    if (w < 1 || h < 1) return;
    dispatch_semaphore_wait(_inFlight, DISPATCH_TIME_FOREVER);
    MTLRenderPassDescriptor *pass = self.currentRenderPassDescriptor;
    id<CAMetalDrawable> drawable = self.currentDrawable;
    if (!pass || !drawable) { dispatch_semaphore_signal(_inFlight); return; }
    id<MTLCommandBuffer> cb = [_r commandBuffer];
    int steps = (int)_simDebt;
    _simDebt -= steps;
    [_r encode:cb pass:pass outW:w outH:h time:_clock mouseX:_mx mouseY:_my simSteps:steps];
    dispatch_semaphore_t sem = _inFlight;
    __weak DemoView *weak = self;
    [cb addCompletedHandler:^(id<MTLCommandBuffer> b) {
        dispatch_semaphore_signal(sem);
        double g = b.GPUEndTime - b.GPUStartTime;
        dispatch_async(dispatch_get_main_queue(), ^{
            DemoView *s = weak;
            if (s) s->_gpu = s->_gpu == 0 ? g : s->_gpu * 0.9 + g * 0.1;
        });
    }];
    [cb presentDrawable:drawable];
    [cb commit];

    _frames++;
    if (_last - _statTime > 0.5) {
        int i = sceneAt(_clock);
        self.window.title = [NSString stringWithFormat:@"HEPTALUX  %d %@  %.0f fps  %.1f ms GPU  %dx%d%@", i + 1, kNames[i],
                             _frames / (_last - _statTime), _gpu * 1000.0, _r.width, _r.height, _loop ? @"  LOOP" : @""];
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
    if (e.keyCode == 124) { [self seek:hx_scene_start((cur + 1) % HX_SCENES)]; return; }
    if (e.keyCode == 123) { [self seek:hx_scene_start((cur + HX_SCENES - 1) % HX_SCENES)]; return; }
    NSString *s = e.charactersIgnoringModifiers.lowercaseString;
    if (s.length == 0) return;
    unichar c = [s characterAtIndex:0];
    int go = c >= '1' && c <= '9' ? c - '1' : c == '0' ? 9 : c == '-' || c == '+' ? 10 : c == '=' || c == '\\' ? 11 : -1;  // the number row, US or Norwegian
    if (c == 'z') go = 12;
    if (c == 'x') go = 13;
    if (c == 'c') go = 14;
    static const unsigned short row[9] = {18, 19, 20, 21, 23, 22, 26, 28, 25};  // key codes of 1-9
    if (e.modifierFlags & NSEventModifierFlagShift)
        for (int i = 0; i < 9; i++) if (e.keyCode == row[i]) go = 15 + i;
    if (go >= 0) [self seek:hx_scene_start(go)];
    else if (c == ' ') { _halt = !_halt; hx_set_paused(_halt); }
    else if (c == 'f') [self.window toggleFullScreen:nil];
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

int main(int argc, const char **argv) {
    @autoreleasepool {
        int scene = 0, fps = 60;
        BOOL windowed = NO, mute = NO, loop = NO;
        NSString *res = [NSBundle mainBundle].resourcePath, *test = nil, *device = nil;
        for (int i = 1; i < argc; i++) {
            NSString *a = @(argv[i]), *v = i + 1 < argc ? @(argv[i + 1]) : nil;
            if ([a isEqualToString:@"--loop"]) loop = YES;
            else if ([a isEqualToString:@"--window"]) windowed = YES;
            else if ([a isEqualToString:@"--mute"]) mute = YES;
            else if ([a isEqualToString:@"--scene"] && v.intValue >= 1 && v.intValue <= HX_SCENES) { scene = v.intValue - 1; i++; }
            else if ([a isEqualToString:@"--fps"] && v.intValue >= 24 && v.intValue <= 240) { fps = v.intValue; i++; }
            else if ([a isEqualToString:@"--resources"] && v) { res = v; i++; }
            else if ([a isEqualToString:@"--device"] && v) { device = v; i++; }
            else if ([a isEqualToString:@"--list-devices"]) { ao_list(); return 0; }
            else if ([a isEqualToString:@"--selftest"] && v) { test = v; i++; }
            else {
                printf("heptalux [--scene 1-24] [--loop] [--window] [--mute] [--fps 24-240]\n"
                       "         [--resources DIR]    use DIR/Shaders and DIR/scroller.txt\n"
                       "         [--device NAME]      play on this output instead of the system default\n"
                       "         [--list-devices]     print output devices, then exit\n"
                       "         [--selftest OUTDIR]  render each scene to PNG with GPU timings, then exit\n");
                return [a isEqualToString:@"--help"] ? 0 : 1;
            }
        }
        id<MTLDevice> gpu = MTLCreateSystemDefaultDevice();
        if (!gpu) die(@"no Metal device");
        Renderer *r = [[Renderer alloc] initWithDevice:gpu resources:res];
        if (test) { selftest(r, test); return 0; }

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
