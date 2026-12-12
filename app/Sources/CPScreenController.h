#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const CPScreenDidSleepNotification;
extern NSString *const CPScreenDidWakeNotification;

/// Controls the "screen off" state. The app never lets iOS auto-lock (that
/// would stop the camera); instead it blacks out the display and turns the
/// backlight off, and restores it on motion or touch.
@interface CPScreenController : NSObject

+ (instancetype)shared;

@property (nonatomic, readonly, getter=isAsleep) BOOL asleep;
/// YES if the BackBoardServices backlight API was found on this device.
@property (nonatomic, readonly) BOOL backlightAPIAvailable;

/// Time of the last touch (CFAbsoluteTime). Motion does not update this.
@property (nonatomic, readonly) CFAbsoluteTime lastTouch;

- (void)start;
/// Any activity (touch or motion) - postpones screen off.
- (void)noteActivity;
/// A touch - postpones screen off and dashboard rotation.
- (void)noteTouch;
- (void)wake;
- (void)sleep;
/// Turn the screen off for `seconds`, then wake again (admin "test" button).
- (void)testSleepFor:(NSTimeInterval)seconds;
- (void)applySettings;
/// Updates smoothed ambient room light (0...1) from the front camera for auto-dimming.
- (void)updateAmbientLight:(float)light;

@end

NS_ASSUME_NONNULL_END
