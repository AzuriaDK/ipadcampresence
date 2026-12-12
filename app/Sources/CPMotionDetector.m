#import "CPMotionDetector.h"
#import <UIKit/UIKit.h>

#define GRID_W 40
#define GRID_H 30
#define GRID_N (GRID_W * GRID_H)

@interface CPMotionDetector () <AVCaptureVideoDataOutputSampleBufferDelegate>
@end

@implementation CPMotionDetector {
    AVCaptureSession *_session;
    dispatch_queue_t _sessionQueue;
    dispatch_queue_t _videoQueue;
    BOOL _configured;
    BOOL _wantRunning;

    // accessed only on _videoQueue
    float _background[GRID_N];
    BOOL _hasBackground;
    int _consecutiveHits;
    CFAbsoluteTime _suppressUntil;
    CFAbsoluteTime _lastLevelReport;
    CFAbsoluteTime _lastAmbientReport;
    float _ambientLight;
    BOOL _hasAmbient;
    CFAbsoluteTime _lastTrigger;
    volatile NSInteger _sensitivity;
}

- (instancetype)init {
    if ((self = [super init])) {
        _session = [AVCaptureSession new];
        _sessionQueue = dispatch_queue_create("dk.azuria.campresence.session", DISPATCH_QUEUE_SERIAL);
        _videoQueue = dispatch_queue_create("dk.azuria.campresence.video", DISPATCH_QUEUE_SERIAL);
        _sensitivity = 60;

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        [nc addObserver:self selector:@selector(sessionProblem:) name:AVCaptureSessionRuntimeErrorNotification object:_session];
        [nc addObserver:self selector:@selector(sessionProblem:) name:AVCaptureSessionInterruptionEndedNotification object:_session];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (AVCaptureSession *)session { return _session; }
- (BOOL)isRunning { return _session.isRunning; }
- (NSInteger)sensitivity { return _sensitivity; }
- (void)setSensitivity:(NSInteger)sensitivity { _sensitivity = MAX(1, MIN(100, sensitivity)); }

#pragma mark - Session

- (BOOL)configure {
    if (_configured) return YES;

    AVCaptureDevice *device = nil;
    AVCaptureDeviceDiscoverySession *discovery =
        [AVCaptureDeviceDiscoverySession discoverySessionWithDeviceTypes:@[AVCaptureDeviceTypeBuiltInWideAngleCamera]
                                                               mediaType:AVMediaTypeVideo
                                                                position:AVCaptureDevicePositionFront];
    device = discovery.devices.firstObject ?: [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
    if (!device) { NSLog(@"[CamPresence] no camera"); return NO; }

    NSError *err = nil;
    AVCaptureDeviceInput *input = [AVCaptureDeviceInput deviceInputWithDevice:device error:&err];
    if (!input) { NSLog(@"[CamPresence] camera input error: %@", err); return NO; }

    [_session beginConfiguration];
    if ([_session canSetSessionPreset:AVCaptureSessionPreset352x288]) {
        _session.sessionPreset = AVCaptureSessionPreset352x288;
    } else if ([_session canSetSessionPreset:AVCaptureSessionPresetLow]) {
        _session.sessionPreset = AVCaptureSessionPresetLow;
    }
    if ([_session canAddInput:input]) [_session addInput:input];

    AVCaptureVideoDataOutput *output = [AVCaptureVideoDataOutput new];
    output.alwaysDiscardsLateVideoFrames = YES;
    output.videoSettings = @{(id)kCVPixelBufferPixelFormatTypeKey: @(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange)};
    [output setSampleBufferDelegate:self queue:_videoQueue];
    if ([_session canAddOutput:output]) [_session addOutput:output];
    [_session commitConfiguration];

    // Throttle to ~5 fps to save power and heat (device runs 24/7).
    if ([device lockForConfiguration:&err]) {
        CMTime target = CMTimeMake(1, 5);
        for (AVFrameRateRange *range in device.activeFormat.videoSupportedFrameRateRanges) {
            if (range.minFrameRate <= 5.0) {
                device.activeVideoMinFrameDuration = target;
                device.activeVideoMaxFrameDuration = target;
                break;
            }
        }
        [device unlockForConfiguration];
    }

    _configured = YES;
    return YES;
}

- (void)start {
    _wantRunning = YES;
    AVAuthorizationStatus status = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo];
    if (status == AVAuthorizationStatusNotDetermined) {
        [AVCaptureDevice requestAccessForMediaType:AVMediaTypeVideo completionHandler:^(BOOL granted) {
            if (granted) [self start];
        }];
        return;
    }
    if (status != AVAuthorizationStatusAuthorized) {
        NSLog(@"[CamPresence] camera access denied");
        return;
    }
    dispatch_async(_sessionQueue, ^{
        if (!self->_wantRunning) return;
        if (![self configure]) return;
        if (!self->_session.isRunning) {
            [self->_session startRunning];
            [self suppressFor:1.5];
        }
    });
}

- (void)stop {
    _wantRunning = NO;
    dispatch_async(_sessionQueue, ^{
        if (self->_session.isRunning) [self->_session stopRunning];
    });
}

- (void)sessionProblem:(NSNotification *)note {
    NSLog(@"[CamPresence] capture session event %@ %@", note.name, note.userInfo);
    // Restart after a short delay (e.g. camera was interrupted or mediaserverd hiccup).
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2 * NSEC_PER_SEC)), _sessionQueue, ^{
        if (self->_wantRunning && !self->_session.isRunning) [self->_session startRunning];
    });
}

- (void)suppressFor:(NSTimeInterval)seconds {
    dispatch_async(_videoQueue, ^{
        CFAbsoluteTime until = CFAbsoluteTimeGetCurrent() + seconds;
        if (until > self->_suppressUntil) self->_suppressUntil = until;
        self->_hasBackground = NO;
        self->_consecutiveHits = 0;
    });
}

#pragma mark - Frame processing

- (void)captureOutput:(AVCaptureOutput *)output didOutputSampleBuffer:(CMSampleBufferRef)sampleBuffer fromConnection:(AVCaptureConnection *)connection {
    CVImageBufferRef pb = CMSampleBufferGetImageBuffer(sampleBuffer);
    if (!pb) return;

    float grid[GRID_N];
    CVPixelBufferLockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
    const uint8_t *y = CVPixelBufferGetBaseAddressOfPlane(pb, 0);
    size_t w = CVPixelBufferGetWidthOfPlane(pb, 0);
    size_t h = CVPixelBufferGetHeightOfPlane(pb, 0);
    size_t stride = CVPixelBufferGetBytesPerRowOfPlane(pb, 0);
    if (!y || w < GRID_W || h < GRID_H) {
        CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);
        return;
    }
    size_t cw = w / GRID_W, ch = h / GRID_H;
    // Sample every 2nd pixel inside each cell - plenty for motion, half the work.
    for (int gy = 0; gy < GRID_H; gy++) {
        for (int gx = 0; gx < GRID_W; gx++) {
            uint32_t sum = 0, n = 0;
            for (size_t py = gy * ch; py < (gy + 1) * ch; py += 2) {
                const uint8_t *row = y + py * stride;
                for (size_t px = gx * cw; px < (gx + 1) * cw; px += 2) { sum += row[px]; n++; }
            }
            grid[gy * GRID_W + gx] = n ? (float)sum / n : 0;
        }
    }
    CVPixelBufferUnlockBaseAddress(pb, kCVPixelBufferLock_ReadOnly);

    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now < _suppressUntil || !_hasBackground) {
        memcpy(_background, grid, sizeof(grid));
        _hasBackground = YES;
        return;
    }

    // Global brightness compensation (auto-exposure, screen light, clouds...).
    float meanCur = 0, meanBg = 0;
    for (int i = 0; i < GRID_N; i++) { meanCur += grid[i]; meanBg += _background[i]; }
    float offset = (meanCur - meanBg) / GRID_N;

    // Smoothed ambient light estimate (0...1 from average frame luma).
    float luma = MAX(0.f, MIN(1.f, (meanCur / GRID_N) / 255.f));
    if (!_hasAmbient) {
        _ambientLight = luma;
        _hasAmbient = YES;
    } else {
        _ambientLight += 0.08f * (luma - _ambientLight);
    }

    // Map sensitivity (1..100) to thresholds.
    float s = _sensitivity / 100.f;
    float pixelThreshold = 40.f - 30.f * s;            // 40 (dull) ... 10 (very sensitive)
    float areaThreshold = 0.25f * (1.f - s) + 0.004f; // 25% ... 0.4% of the image

    int changed = 0;
    for (int i = 0; i < GRID_N; i++) {
        float d = fabsf(grid[i] - _background[i] - offset);
        if (d > pixelThreshold) changed++;
    }
    float level = (float)changed / GRID_N;

    // Slowly adapt background (lighting drift); adapt faster when a large
    // part of the frame changed so a moved chair doesn't trigger forever.
    float alpha = level > 0.5f ? 0.3f : 0.05f;
    for (int i = 0; i < GRID_N; i++) _background[i] += alpha * (grid[i] - _background[i]);

    BOOL hit = level >= areaThreshold;
    _consecutiveHits = hit ? _consecutiveHits + 1 : 0;

    id<CPMotionDetectorDelegate> delegate = self.delegate;
    if (now - _lastAmbientReport > 2.0 && [delegate respondsToSelector:@selector(motionDetector:ambientLight:)]) {
        _lastAmbientReport = now;
        float light = _ambientLight;
        dispatch_async(dispatch_get_main_queue(), ^{
            [delegate motionDetector:self ambientLight:light];
        });
    }
    if (now - _lastLevelReport > 0.2 && [delegate respondsToSelector:@selector(motionDetector:level:threshold:)]) {
        _lastLevelReport = now;
        dispatch_async(dispatch_get_main_queue(), ^{
            [delegate motionDetector:self level:level threshold:areaThreshold];
        });
    }

    if (_consecutiveHits >= 2 && now - _lastTrigger > 0.5) {
        _lastTrigger = now;
        _consecutiveHits = 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            [delegate motionDetectorDidDetectMotion:self];
        });
    }
}

@end
