#import "CPSettings.h"
#import <CommonCrypto/CommonDigest.h>
#import <Security/Security.h>

NSString *const CPSettingsDidChangeNotification = @"CPSettingsDidChangeNotification";

static NSString *const kDashboards = @"dashboards";
static NSString *const kRotate = @"rotateInterval";
static NSString *const kReload = @"reloadInterval";
static NSString *const kNightlyReloadHour = @"nightlyReloadHour";
static NSString *const kInvalidCerts = @"acceptInvalidCertificates";
static NSString *const kMotion = @"motionEnabled";
static NSString *const kSensitivity = @"sensitivity";
static NSString *const kTimeout = @"screenOffTimeout";
static NSString *const kBrightness = @"awakeBrightness";
static NSString *const kAutoDim = @"autoDimEnabled";
static NSString *const kNightMode = @"nightModeEnabled";
static NSString *const kNightStart = @"nightStartHour";
static NSString *const kNightEnd = @"nightEndHour";
static NSString *const kNightBrightness = @"nightBrightness";
static NSString *const kOffMethod = @"screenOffMethod";
static NSString *const kIndicator = @"showMotionIndicator";
static NSString *const kFirstOnWake = @"returnToFirstDashboardOnWake";
static NSString *const kWatchdog = @"watchdogEnabled";
static NSString *const kHAEnabled = @"haEnabled";
static NSString *const kHAURL = @"haURL";
static NSString *const kHAToken = @"haToken";
static NSString *const kHAPrefix = @"haEntityPrefix";
static NSString *const kHAMotionTimeout = @"haMotionTimeout";
static NSString *const kPwHash = @"passwordHash";
static NSString *const kPwSalt = @"passwordSalt";
static NSString *const kLanguage = @"language";

@implementation CPSettings {
    NSUserDefaults *_d;
}

+ (instancetype)shared {
    static CPSettings *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CPSettings new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _d = [NSUserDefaults standardUserDefaults];
        [_d registerDefaults:@{
            kDashboards: @[],
            kRotate: @0,
            kReload: @0,
            kNightlyReloadHour: @(-1),
            kInvalidCerts: @NO,
            kMotion: @YES,
            kSensitivity: @60,
            kTimeout: @120,
            kBrightness: @0.8f,
            kAutoDim: @NO,
            kNightMode: @NO,
            kNightStart: @22,
            kNightEnd: @7,
            kNightBrightness: @0.15f,
            kOffMethod: @(CPScreenOffMethodBacklight),
            kIndicator: @NO,
            kFirstOnWake: @NO,
            kWatchdog: @YES,
            kHAEnabled: @NO,
            kHAURL: @"",
            kHAToken: @"",
            kHAPrefix: @"campresence",
            kHAMotionTimeout: @15,
            kLanguage: @"auto",
        }];
    }
    return self;
}

- (void)notifyChanged {
    [_d synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:CPSettingsDidChangeNotification object:self];
}

#pragma mark - Accessors

- (NSArray<NSString *> *)dashboards { return [_d stringArrayForKey:kDashboards] ?: @[]; }
- (void)setDashboards:(NSArray<NSString *> *)v { [_d setObject:v forKey:kDashboards]; }

- (NSInteger)rotateInterval { return [_d integerForKey:kRotate]; }
- (void)setRotateInterval:(NSInteger)v { [_d setInteger:v forKey:kRotate]; }

- (NSInteger)reloadInterval { return [_d integerForKey:kReload]; }
- (void)setReloadInterval:(NSInteger)v { [_d setInteger:v forKey:kReload]; }

- (NSInteger)nightlyReloadHour { return [_d integerForKey:kNightlyReloadHour]; }
- (void)setNightlyReloadHour:(NSInteger)v { [_d setInteger:v forKey:kNightlyReloadHour]; }

- (BOOL)acceptInvalidCertificates { return [_d boolForKey:kInvalidCerts]; }
- (void)setAcceptInvalidCertificates:(BOOL)v { [_d setBool:v forKey:kInvalidCerts]; }

- (BOOL)motionEnabled { return [_d boolForKey:kMotion]; }
- (void)setMotionEnabled:(BOOL)v { [_d setBool:v forKey:kMotion]; }

- (NSInteger)sensitivity { return MAX(1, MIN(100, [_d integerForKey:kSensitivity])); }
- (void)setSensitivity:(NSInteger)v { [_d setInteger:MAX(1, MIN(100, v)) forKey:kSensitivity]; }

- (NSInteger)screenOffTimeout { return [_d integerForKey:kTimeout]; }
- (void)setScreenOffTimeout:(NSInteger)v { [_d setInteger:v forKey:kTimeout]; }

- (float)awakeBrightness { return MAX(0.05f, MIN(1.f, [_d floatForKey:kBrightness])); }
- (void)setAwakeBrightness:(float)v { [_d setFloat:v forKey:kBrightness]; }

- (BOOL)autoDimEnabled { return [_d boolForKey:kAutoDim]; }
- (void)setAutoDimEnabled:(BOOL)v { [_d setBool:v forKey:kAutoDim]; }

- (BOOL)nightModeEnabled { return [_d boolForKey:kNightMode]; }
- (void)setNightModeEnabled:(BOOL)v { [_d setBool:v forKey:kNightMode]; }

- (NSInteger)nightStartHour { return MAX(0, MIN(23, [_d integerForKey:kNightStart])); }
- (void)setNightStartHour:(NSInteger)v { [_d setInteger:MAX(0, MIN(23, v)) forKey:kNightStart]; }

- (NSInteger)nightEndHour { return MAX(0, MIN(23, [_d integerForKey:kNightEnd])); }
- (void)setNightEndHour:(NSInteger)v { [_d setInteger:MAX(0, MIN(23, v)) forKey:kNightEnd]; }

- (float)nightBrightness { return MAX(0.05f, MIN(0.6f, [_d floatForKey:kNightBrightness])); }
- (void)setNightBrightness:(float)v { [_d setFloat:MAX(0.05f, MIN(0.6f, v)) forKey:kNightBrightness]; }

- (CPScreenOffMethod)screenOffMethod { return (CPScreenOffMethod)[_d integerForKey:kOffMethod]; }
- (void)setScreenOffMethod:(CPScreenOffMethod)v { [_d setInteger:v forKey:kOffMethod]; }

- (BOOL)showMotionIndicator { return [_d boolForKey:kIndicator]; }
- (void)setShowMotionIndicator:(BOOL)v { [_d setBool:v forKey:kIndicator]; }

- (BOOL)returnToFirstDashboardOnWake { return [_d boolForKey:kFirstOnWake]; }
- (void)setReturnToFirstDashboardOnWake:(BOOL)v { [_d setBool:v forKey:kFirstOnWake]; }

- (BOOL)watchdogEnabled { return [_d boolForKey:kWatchdog]; }
- (void)setWatchdogEnabled:(BOOL)v { [_d setBool:v forKey:kWatchdog]; }

- (BOOL)haEnabled { return [_d boolForKey:kHAEnabled]; }
- (void)setHaEnabled:(BOOL)v { [_d setBool:v forKey:kHAEnabled]; }

- (NSString *)haURL { return [_d stringForKey:kHAURL] ?: @""; }
- (void)setHaURL:(NSString *)v { [_d setObject:v ?: @"" forKey:kHAURL]; }

- (NSString *)haToken { return [_d stringForKey:kHAToken] ?: @""; }
- (void)setHaToken:(NSString *)v { [_d setObject:v ?: @"" forKey:kHAToken]; }

- (NSString *)haEntityPrefix { return [_d stringForKey:kHAPrefix] ?: @"campresence"; }
- (void)setHaEntityPrefix:(NSString *)v { [_d setObject:v ?: @"campresence" forKey:kHAPrefix]; }

- (NSInteger)haMotionTimeout { return MAX(3, [_d integerForKey:kHAMotionTimeout]); }
- (void)setHaMotionTimeout:(NSInteger)v { [_d setInteger:MAX(3, v) forKey:kHAMotionTimeout]; }

- (NSString *)language { return [_d stringForKey:kLanguage] ?: @"auto"; }
- (void)setLanguage:(NSString *)v { [_d setObject:v forKey:kLanguage]; }

#pragma mark - Password

- (BOOL)passwordEnabled { return [_d stringForKey:kPwHash].length > 0; }

static NSString *CPHash(NSString *password, NSString *salt) {
    NSData *data = [[salt stringByAppendingString:password] dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [hex appendFormat:@"%02x", digest[i]];
    return hex;
}

- (void)setPassword:(NSString *)password {
    if (password.length == 0) {
        [_d removeObjectForKey:kPwHash];
        [_d removeObjectForKey:kPwSalt];
        return;
    }
    uint8_t bytes[16];
    if (SecRandomCopyBytes(kSecRandomDefault, sizeof(bytes), bytes) != errSecSuccess) {
        arc4random_buf(bytes, sizeof(bytes));
    }
    NSMutableString *salt = [NSMutableString string];
    for (int i = 0; i < 16; i++) [salt appendFormat:@"%02x", bytes[i]];
    [_d setObject:salt forKey:kPwSalt];
    [_d setObject:CPHash(password, salt) forKey:kPwHash];
}

- (BOOL)verifyPassword:(NSString *)password {
    if (!self.passwordEnabled) return YES;
    NSString *salt = [_d stringForKey:kPwSalt] ?: @"";
    return [CPHash(password ?: @"", salt) isEqualToString:[_d stringForKey:kPwHash]];
}

@end
