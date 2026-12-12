#import "CPHomeAssistantReporter.h"
#import "CPScreenController.h"
#import "CPSettings.h"

@interface CPHomeAssistantReporter () <NSURLSessionDelegate>
@end

@implementation CPHomeAssistantReporter {
    NSURLSession *_session;
    NSTimer *_motionClearTimer;
    BOOL _motionActive;
    BOOL _started;
    NSInteger _lastAmbientPct;
    CFAbsoluteTime _lastAmbientPost;
}

+ (instancetype)shared {
    static CPHomeAssistantReporter *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CPHomeAssistantReporter new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _lastAmbientPct = -1;
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.timeoutIntervalForRequest = 5.0;
        cfg.timeoutIntervalForResource = 8.0;
        _session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:nil];
    }
    return self;
}

- (void)start {
    if (_started) return;
    _started = YES;

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(settingsChanged:) name:CPSettingsDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(screenDidWake:) name:CPScreenDidWakeNotification object:nil];
    [nc addObserver:self selector:@selector(screenDidSleep:) name:CPScreenDidSleepNotification object:nil];

    [self pushInitialStates];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [_motionClearTimer invalidate];
    [_session invalidateAndCancel];
}

- (void)settingsChanged:(NSNotification *)n {
    [self pushInitialStates];
}

- (void)screenDidWake:(NSNotification *)n {
    [self reportScreenState:YES];
}

- (void)screenDidSleep:(NSNotification *)n {
    [self reportScreenState:NO];
}

- (void)pushInitialStates {
    if (![self isConfigured]) return;
    [self postMotionState:_motionActive];
    [self reportScreenState:![CPScreenController shared].isAsleep];
}

- (BOOL)isConfigured {
    CPSettings *s = [CPSettings shared];
    return s.haEnabled && s.haURL.length > 0 && s.haToken.length > 0;
}

- (NSString *)sanitizedPrefix {
    NSString *raw = [[CPSettings shared].haEntityPrefix lowercaseString];
    if (raw.length == 0) return @"campresence";
    NSMutableString *out = [NSMutableString stringWithCapacity:raw.length];
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyz0123456789_"];
    for (NSUInteger i = 0; i < raw.length; i++) {
        unichar c = [raw characterAtIndex:i];
        if ([allowed characterIsMember:c]) {
            [out appendFormat:@"%C", c];
        } else {
            [out appendString:@"_"];
        }
    }
    return out.length > 0 ? out : @"campresence";
}

- (void)reportMotionDetected {
    if (![self isConfigured]) return;

    if (!_motionActive) {
        _motionActive = YES;
        [self postMotionState:YES];
    }

    [_motionClearTimer invalidate];
    NSInteger timeout = MAX(3, [CPSettings shared].haMotionTimeout);
    _motionClearTimer = [NSTimer scheduledTimerWithTimeInterval:(NSTimeInterval)timeout
                                                         target:self
                                                       selector:@selector(clearMotion)
                                                       userInfo:nil
                                                        repeats:NO];
}

- (void)clearMotion {
    _motionClearTimer = nil;
    if (!_motionActive) return;
    _motionActive = NO;
    if (![self isConfigured]) return;
    [self postMotionState:NO];
}

- (void)postMotionState:(BOOL)on {
    NSString *entity = [NSString stringWithFormat:@"binary_sensor.%@_motion", [self sanitizedPrefix]];
    NSDictionary *payload = @{
        @"state": on ? @"on" : @"off",
        @"attributes": @{
            @"device_class": @"motion",
            @"friendly_name": @"CamPresence Motion",
            @"clear_delay_seconds": @([CPSettings shared].haMotionTimeout),
        }
    };
    [self postEntity:entity payload:payload];
}

- (void)reportScreenState:(BOOL)isOn {
    if (![self isConfigured]) return;
    NSString *entity = [NSString stringWithFormat:@"binary_sensor.%@_screen", [self sanitizedPrefix]];
    NSDictionary *payload = @{
        @"state": isOn ? @"on" : @"off",
        @"attributes": @{
            @"device_class": @"power",
            @"friendly_name": @"CamPresence Screen",
            @"icon": isOn ? @"mdi:tablet" : @"mdi:tablet-off",
        }
    };
    [self postEntity:entity payload:payload];
}

- (void)reportAmbientLight:(float)light {
    if (![self isConfigured]) return;
    NSInteger pct = MAX(0, MIN(100, (NSInteger)lroundf(light * 100.f)));
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (_lastAmbientPct >= 0 && labs(pct - _lastAmbientPct) < 5 && (now - _lastAmbientPost) < 60.0) {
        return;
    }
    _lastAmbientPct = pct;
    _lastAmbientPost = now;
    NSString *entity = [NSString stringWithFormat:@"sensor.%@_ambient_light", [self sanitizedPrefix]];
    NSDictionary *payload = @{
        @"state": [NSString stringWithFormat:@"%ld", (long)pct],
        @"attributes": @{
            @"unit_of_measurement": @"%",
            @"state_class": @"measurement",
            @"friendly_name": @"CamPresence Ambient Light",
            @"icon": @"mdi:brightness-6",
        }
    };
    [self postEntity:entity payload:payload];
}

- (void)postEntity:(NSString *)entityId payload:(NSDictionary *)payload {
    CPSettings *s = [CPSettings shared];
    NSString *base = [s.haURL stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    while ([base hasSuffix:@"/"]) base = [base substringToIndex:base.length - 1];
    if (base.length == 0 || s.haToken.length == 0) return;

    NSString *urlString = [NSString stringWithFormat:@"%@/api/states/%@", base, entityId];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;

    NSError *jsonErr = nil;
    NSData *body = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&jsonErr];
    if (!body || jsonErr) return;

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"POST";
    req.HTTPBody = body;
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [req setValue:[@"Bearer " stringByAppendingString:s.haToken] forHTTPHeaderField:@"Authorization"];

    [[_session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (err) {
            NSLog(@"[CamPresence] HA report %@ failed: %@", entityId, err.localizedDescription);
        }
    }] resume];
}

#pragma mark - NSURLSessionDelegate

- (void)URLSession:(NSURLSession *)session
didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge
 completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))completionHandler {
    if ([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust] &&
        [CPSettings shared].acceptInvalidCertificates && challenge.protectionSpace.serverTrust) {
        completionHandler(NSURLSessionAuthChallengeUseCredential,
                          [NSURLCredential credentialForTrust:challenge.protectionSpace.serverTrust]);
        return;
    }
    completionHandler(NSURLSessionAuthChallengePerformDefaultHandling, nil);
}

@end
