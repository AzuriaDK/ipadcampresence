#import "CPAppDelegate.h"
#import "CPHomeAssistantReporter.h"
#import "CPKioskViewController.h"
#import "CPScreenController.h"
#import "CPSettings.h"
#import "CPLocalization.h"

NSString *const CPMotionLevelNotification = @"CPMotionLevelNotification";
NSString *const CPMotionDetectedNotification = @"CPMotionDetectedNotification";

#pragma mark - Window that registers every touch as activity

@interface CPKioskWindow : UIWindow
@end

@implementation CPKioskWindow
- (void)sendEvent:(UIEvent *)event {
    if (event.type == UIEventTypeTouches) [[CPScreenController shared] noteTouch];
    [super sendEvent:event];
}
@end

#pragma mark -

@interface CPAppDelegate () <CPMotionDetectorDelegate>
@end

@implementation CPAppDelegate

+ (instancetype)shared {
    return (CPAppDelegate *)[UIApplication sharedApplication].delegate;
}

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    CPReloadLocalization();

    _motionDetector = [CPMotionDetector new];
    _motionDetector.delegate = self;

    self.window = [[CPKioskWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [UIColor blackColor];
    self.window.rootViewController = [CPKioskViewController new];
    [self.window makeKeyAndVisible];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(settingsChanged:)
                                                 name:CPSettingsDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(screenChanged:)
                                                 name:CPScreenDidWakeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(screenChanged:)
                                                 name:CPScreenDidSleepNotification object:nil];

    [[CPScreenController shared] start];
    [[CPHomeAssistantReporter shared] start];
    [self applyMotionSettings];
    return YES;
}

- (void)applicationDidBecomeActive:(UIApplication *)application {
    [[CPScreenController shared] wake];
    [[CPScreenController shared] applySettings];
    [self applyMotionSettings];
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    [_motionDetector stop];
}

- (BOOL)application:(UIApplication *)app openURL:(NSURL *)url options:(NSDictionary *)options {
    // campresence://wake  (used by the watchdog / automations)
    if ([url.host isEqualToString:@"wake"]) [[CPScreenController shared] wake];
    else if ([url.host isEqualToString:@"sleep"]) [[CPScreenController shared] sleep];
    return YES;
}

- (void)applyMotionSettings {
    CPSettings *s = [CPSettings shared];
    _motionDetector.sensitivity = s.sensitivity;
    BOOL active = [UIApplication sharedApplication].applicationState != UIApplicationStateBackground;
    if (s.motionEnabled && active) [_motionDetector start];
    else [_motionDetector stop];
}

- (void)settingsChanged:(NSNotification *)n {
    CPReloadLocalization();
    [self applyMotionSettings];
    [[CPScreenController shared] applySettings];
}

- (void)screenChanged:(NSNotification *)n {
    // Backlight change alters the scene lighting; give the detector a moment.
    [_motionDetector suppressFor:2.5];
}

#pragma mark - CPMotionDetectorDelegate

- (void)motionDetectorDidDetectMotion:(CPMotionDetector *)detector {
    if (![CPSettings shared].motionEnabled) return;
    CPScreenController *screen = [CPScreenController shared];
    [screen noteActivity];
    if (screen.isAsleep) [screen wake];
    [[NSNotificationCenter defaultCenter] postNotificationName:CPMotionDetectedNotification object:self];
    [[CPHomeAssistantReporter shared] reportMotionDetected];
}

- (void)motionDetector:(CPMotionDetector *)detector level:(float)level threshold:(float)threshold {
    [[NSNotificationCenter defaultCenter] postNotificationName:CPMotionLevelNotification object:self
                                                      userInfo:@{@"level": @(level), @"threshold": @(threshold)}];
}

- (void)motionDetector:(CPMotionDetector *)detector ambientLight:(float)light {
    [[CPScreenController shared] updateAmbientLight:light];
    [[CPHomeAssistantReporter shared] reportAmbientLight:light];
}

@end
