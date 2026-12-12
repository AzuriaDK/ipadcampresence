#import <UIKit/UIKit.h>
#import "CPMotionDetector.h"

NS_ASSUME_NONNULL_BEGIN

/// userInfo: @"level" (NSNumber float), @"threshold" (NSNumber float)
extern NSString *const CPMotionLevelNotification;
extern NSString *const CPMotionDetectedNotification;

@interface CPAppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong, readonly) CPMotionDetector *motionDetector;
+ (instancetype)shared;
@end

NS_ASSUME_NONNULL_END
