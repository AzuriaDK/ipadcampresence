#import <Foundation/Foundation.h>
#import <AVFoundation/AVFoundation.h>

NS_ASSUME_NONNULL_BEGIN

@class CPMotionDetector;

@protocol CPMotionDetectorDelegate <NSObject>
/// Called on the main thread when motion is detected.
- (void)motionDetectorDidDetectMotion:(CPMotionDetector *)detector;
@optional
/// Called on the main thread a few times per second. `level` is the fraction of
/// the image that changed (0...1), `threshold` the fraction needed to trigger.
- (void)motionDetector:(CPMotionDetector *)detector level:(float)level threshold:(float)threshold;
/// Called on the main thread every ~2 seconds with smoothed ambient luma (0...1).
- (void)motionDetector:(CPMotionDetector *)detector ambientLight:(float)light;
@end

/// Low-power front-camera motion detector: ~5 fps, tiny resolution, luma-only
/// frame differencing against a slowly adapting background with global
/// brightness compensation (so the screen turning on/off doesn't self-trigger).
@interface CPMotionDetector : NSObject

@property (nonatomic, weak, nullable) id<CPMotionDetectorDelegate> delegate;
@property (nonatomic, readonly) AVCaptureSession *session;
@property (nonatomic, readonly, getter=isRunning) BOOL running;
@property (nonatomic) NSInteger sensitivity; // 1...100

- (void)start;
- (void)stop;
/// Ignore frames for `seconds` and re-learn the background afterwards.
- (void)suppressFor:(NSTimeInterval)seconds;

@end

NS_ASSUME_NONNULL_END
