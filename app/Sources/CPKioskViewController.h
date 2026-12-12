#import <UIKit/UIKit.h>

@interface CPKioskViewController : UIViewController
- (void)reloadCurrent;
- (void)clearWebsiteDataWithCompletion:(void (^)(void))completion;
@end
