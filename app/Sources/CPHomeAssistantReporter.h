#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Reports camera motion and screen state directly to Home Assistant's REST API.
@interface CPHomeAssistantReporter : NSObject

+ (instancetype)shared;

- (void)start;
- (void)reportMotionDetected;
- (void)reportScreenState:(BOOL)isOn;
- (void)reportAmbientLight:(float)light;

@end

NS_ASSUME_NONNULL_END
