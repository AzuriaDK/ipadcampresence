#import <UIKit/UIKit.h>

@class CPKioskViewController;

@interface CPAdminViewController : UITableViewController
@property (nonatomic, weak) CPKioskViewController *kiosk;
@property (nonatomic, copy) void (^onClose)(void);
@end
