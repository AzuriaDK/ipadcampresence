#import "CPScreenController.h"
#import "CPSettings.h"
#import <dlfcn.h>

NSString *const CPScreenDidSleepNotification = @"CPScreenDidSleepNotification";
NSString *const CPScreenDidWakeNotification = @"CPScreenDidWakeNotification";

typedef void (*BKSSetBacklightFactorFn)(float factor, float duration, BOOL unknown);

#pragma mark - Overlay window (black, catches the wake-up touch)

@interface CPBlackoutWindow : UIWindow
@end

@implementation CPBlackoutWindow
- (void)sendEvent:(UIEvent *)event {
    // Any touch on the black screen wakes it; the touch itself is swallowed
    // so it doesn't accidentally press something on the dashboard.
    if (event.type == UIEventTypeTouches) {
        for (UITouch *t in event.allTouches) {
            if (t.phase == UITouchPhaseBegan) { [[CPScreenController shared] wake]; break; }
        }
        return;
    }
    [super sendEvent:event];
}
@end

#pragma mark -

@implementation CPScreenController {
    NSTimer *_timer;
    CFAbsoluteTime _lastActivity;
    UIWindow *_blackout;
    BKSSetBacklightFactorFn _setBacklight;
    NSTimer *_testTimer;
    float _ambientLight;
    BOOL _hasAmbientLight;
}

+ (instancetype)shared {
    static CPScreenController *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CPScreenController new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        void *bbs = dlopen("/System/Library/PrivateFrameworks/BackBoardServices.framework/BackBoardServices", RTLD_LAZY);
        if (bbs) _setBacklight = (BKSSetBacklightFactorFn)dlsym(bbs, "BKSHIDServicesSetBacklightFactorWithFadeDuration");
        _lastActivity = CFAbsoluteTimeGetCurrent();
    }
    return self;
}

- (BOOL)backlightAPIAvailable { return _setBacklight != NULL; }

- (void)start {
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    // Safety: if we crashed/were killed while the backlight was off, make sure
    // it comes back on at launch.
    if (_setBacklight) _setBacklight(1.0f, 0.0f, NO);
    [_timer invalidate];
    _timer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(tick) userInfo:nil repeats:YES];
    [self applySettings];
}

- (BOOL)isNightTime {
    CPSettings *s = [CPSettings shared];
    NSInteger start = s.nightStartHour;
    NSInteger end = s.nightEndHour;
    if (start == end) return NO;
    NSInteger hour = [[NSCalendar currentCalendar] component:NSCalendarUnitHour fromDate:[NSDate date]];
    if (start < end) return hour >= start && hour < end;
    return hour >= start || hour < end;
}

- (float)targetAwakeBrightness {
    CPSettings *s = [CPSettings shared];
    float target = s.awakeBrightness;
    if (s.autoDimEnabled && _hasAmbientLight) {
        // Map front-camera luma (0.12 dark ... 0.55 bright) to [minB ... awakeBrightness].
        float minB = s.nightModeEnabled ? s.nightBrightness : 0.15f;
        if (minB > target) minB = target;
        float t = (_ambientLight - 0.12f) / (0.55f - 0.12f);
        t = MAX(0.f, MIN(1.f, t));
        target = minB + t * (target - minB);
    }
    if (s.nightModeEnabled && [self isNightTime]) {
        if (target > s.nightBrightness) target = s.nightBrightness;
    }
    return MAX(0.05f, MIN(1.f, target));
}

- (void)applySettings {
    [UIApplication sharedApplication].idleTimerDisabled = YES;
    if (!_asleep) [UIScreen mainScreen].brightness = [self targetAwakeBrightness];
}

- (void)updateAmbientLight:(float)light {
    _ambientLight = MAX(0.f, MIN(1.f, light));
    _hasAmbientLight = YES;
    if (_asleep || ![CPSettings shared].autoDimEnabled) return;
    float desired = [self targetAwakeBrightness];
    float current = (float)[UIScreen mainScreen].brightness;
    if (fabsf(desired - current) >= 0.03f) {
        [UIScreen mainScreen].brightness = current + 0.35f * (desired - current);
    }
}

- (void)noteActivity {
    _lastActivity = CFAbsoluteTimeGetCurrent();
}

- (void)noteTouch {
    _lastActivity = _lastTouch = CFAbsoluteTimeGetCurrent();
}

- (void)tick {
    // iOS can reset this when the app is re-activated; keep enforcing it.
    if (![UIApplication sharedApplication].idleTimerDisabled) [UIApplication sharedApplication].idleTimerDisabled = YES;
    if (_asleep || _testTimer) return;
    if ([CPSettings shared].nightModeEnabled) {
        float desired = [self targetAwakeBrightness];
        float current = (float)[UIScreen mainScreen].brightness;
        if (fabsf(desired - current) >= 0.04f) {
            [UIScreen mainScreen].brightness = desired;
        }
    }
    NSInteger timeout = [CPSettings shared].screenOffTimeout;
    if (timeout <= 0) return;
    if (CFAbsoluteTimeGetCurrent() - _lastActivity >= timeout) [self sleep];
}

- (void)sleep {
    if (_asleep) return;
    _asleep = YES;

    if (!_blackout) {
        UIWindowScene *scene = nil;
        for (UIScene *s in [UIApplication sharedApplication].connectedScenes) {
            if ([s isKindOfClass:[UIWindowScene class]]) { scene = (UIWindowScene *)s; break; }
        }
        _blackout = scene ? [[CPBlackoutWindow alloc] initWithWindowScene:scene]
                          : [[CPBlackoutWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        _blackout.windowLevel = UIWindowLevelAlert + 100;
        _blackout.backgroundColor = [UIColor blackColor];
        _blackout.rootViewController = [UIViewController new];
        _blackout.rootViewController.view.backgroundColor = [UIColor blackColor];
    }
    _blackout.hidden = NO;

    [UIScreen mainScreen].brightness = 0.0;
    if ([CPSettings shared].screenOffMethod == CPScreenOffMethodBacklight && _setBacklight) {
        _setBacklight(0.0f, 0.5f, NO);
    }
    NSLog(@"[CamPresence] screen off");
    [[NSNotificationCenter defaultCenter] postNotificationName:CPScreenDidSleepNotification object:self];
}

- (void)wake {
    _lastActivity = CFAbsoluteTimeGetCurrent();
    [_testTimer invalidate];
    _testTimer = nil;
    if (!_asleep) return;
    _asleep = NO;

    if (_setBacklight) _setBacklight(1.0f, 0.15f, NO);
    [UIScreen mainScreen].brightness = [self targetAwakeBrightness];
    _blackout.hidden = YES;
    NSLog(@"[CamPresence] screen on");
    [[NSNotificationCenter defaultCenter] postNotificationName:CPScreenDidWakeNotification object:self];
}

- (void)testSleepFor:(NSTimeInterval)seconds {
    [self sleep];
    [_testTimer invalidate];
    _testTimer = [NSTimer scheduledTimerWithTimeInterval:seconds repeats:NO block:^(NSTimer *t) {
        self->_testTimer = nil;
        [self wake];
    }];
}

@end
