#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, CPScreenOffMethod) {
    CPScreenOffMethodDim = 0,       // black overlay + minimum brightness (always works)
    CPScreenOffMethodBacklight = 1, // turn backlight fully off via BackBoardServices (jailbreak/TrollStore)
};

extern NSString *const CPSettingsDidChangeNotification;

/// All persisted configuration. Backed by NSUserDefaults (bundle domain), so the
/// optional watchdog daemon can read `watchdogEnabled` from the app's plist.
@interface CPSettings : NSObject

+ (instancetype)shared;

// Dashboards
@property (nonatomic, copy) NSArray<NSString *> *dashboards;
@property (nonatomic) NSInteger rotateInterval;      // seconds, 0 = off
@property (nonatomic) NSInteger reloadInterval;      // seconds, 0 = off
@property (nonatomic) NSInteger nightlyReloadHour;   // 0...23, -1 = off
@property (nonatomic) BOOL acceptInvalidCertificates;

// Motion & screen
@property (nonatomic) BOOL motionEnabled;
@property (nonatomic) NSInteger sensitivity;         // 1...100
@property (nonatomic) NSInteger screenOffTimeout;    // seconds, 0 = never turn off
@property (nonatomic) float awakeBrightness;         // 0.05...1.0
@property (nonatomic) BOOL autoDimEnabled;           // adapt brightness to ambient room light
@property (nonatomic) BOOL nightModeEnabled;         // cap brightness during night hours
@property (nonatomic) NSInteger nightStartHour;      // 0...23
@property (nonatomic) NSInteger nightEndHour;        // 0...23
@property (nonatomic) float nightBrightness;         // 0.05...0.6
@property (nonatomic) CPScreenOffMethod screenOffMethod;
@property (nonatomic) BOOL showMotionIndicator;
@property (nonatomic) BOOL returnToFirstDashboardOnWake;

// Watchdog (only has an effect when the watchdog .deb is installed)
@property (nonatomic) BOOL watchdogEnabled;

// Home Assistant presence reporting
@property (nonatomic) BOOL haEnabled;
@property (nonatomic, copy) NSString *haURL;
@property (nonatomic, copy) NSString *haToken;
@property (nonatomic, copy) NSString *haEntityPrefix;
@property (nonatomic) NSInteger haMotionTimeout;     // seconds before motion clears to off

// Security
@property (nonatomic, readonly) BOOL passwordEnabled;
- (void)setPassword:(nullable NSString *)password; // nil disables protection
- (BOOL)verifyPassword:(NSString *)password;

// Language: "auto", "en", "da", "de"
@property (nonatomic, copy) NSString *language;

- (void)notifyChanged;

@end

NS_ASSUME_NONNULL_END
