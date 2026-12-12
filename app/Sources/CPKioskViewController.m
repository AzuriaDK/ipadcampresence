#import "CPKioskViewController.h"
#import "CPAdminViewController.h"
#import "CPAppDelegate.h"
#import "CPScreenController.h"
#import "CPSettings.h"
#import "CPLocalization.h"
#import <WebKit/WebKit.h>

@interface CPKioskViewController () <WKNavigationDelegate, WKUIDelegate, UIGestureRecognizerDelegate>
@end

@implementation CPKioskViewController {
    WKWebView *_webView;
    UILabel *_messageLabel;
    UIView *_motionDot;
    NSTimer *_timer;
    NSTimer *_retryTimer;
    NSInteger _index;
    CFAbsoluteTime _lastSwitch;
    CFAbsoluteTime _lastReload;
    NSInteger _lastNightlyReloadDay;
    NSArray<NSString *> *_loadedDashboards;
    BOOL _adminOpen;
    BOOL _didAutoOpenAdmin;
}

- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures { return UIRectEdgeAll; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    WKWebViewConfiguration *config = [WKWebViewConfiguration new];
    config.websiteDataStore = [WKWebsiteDataStore defaultDataStore]; // persists HA login
    config.allowsInlineMediaPlayback = YES;
    config.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    config.applicationNameForUserAgent = @"CamPresence/1.0 Mobile/15E148 Safari/604.1";

    _webView = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:config];
    _webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _webView.navigationDelegate = self;
    _webView.UIDelegate = self;
    _webView.allowsLinkPreview = NO;
    _webView.scrollView.bounces = NO;
    _webView.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _webView.backgroundColor = [UIColor blackColor];
    _webView.opaque = NO;
    [self.view addSubview:_webView];

    _messageLabel = [UILabel new];
    _messageLabel.translatesAutoresizingMaskIntoConstraints = NO;
    _messageLabel.numberOfLines = 0;
    _messageLabel.textAlignment = NSTextAlignmentCenter;
    _messageLabel.textColor = [UIColor colorWithWhite:0.85 alpha:1];
    _messageLabel.font = [UIFont systemFontOfSize:20 weight:UIFontWeightMedium];
    _messageLabel.hidden = YES;
    [self.view addSubview:_messageLabel];
    [NSLayoutConstraint activateConstraints:@[
        [_messageLabel.centerXAnchor constraintEqualToAnchor:self.view.centerXAnchor],
        [_messageLabel.centerYAnchor constraintEqualToAnchor:self.view.centerYAnchor],
        [_messageLabel.widthAnchor constraintLessThanOrEqualToAnchor:self.view.widthAnchor multiplier:0.8],
    ]];

    _motionDot = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 14, 14)];
    _motionDot.layer.cornerRadius = 7;
    _motionDot.backgroundColor = [UIColor systemGrayColor];
    _motionDot.userInteractionEnabled = NO;
    _motionDot.hidden = YES;
    [self.view addSubview:_motionDot];

    // Hidden admin gesture: hold three fingers on the screen for 2 seconds.
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(adminGesture:)];
    lp.numberOfTouchesRequired = 3;
    lp.minimumPressDuration = 2.0;
    lp.allowableMovement = 60;
    lp.cancelsTouchesInView = NO;
    lp.delegate = self;
    [self.view addGestureRecognizer:lp];

    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(settingsChanged:) name:CPSettingsDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(screenDidWake:) name:CPScreenDidWakeNotification object:nil];
    [nc addObserver:self selector:@selector(motionLevel:) name:CPMotionLevelNotification object:nil];

    _timer = [NSTimer scheduledTimerWithTimeInterval:1.0 target:self selector:@selector(tick) userInfo:nil repeats:YES];
    [self loadDashboardAtIndex:0];
    [self updateIndicator];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect b = self.view.bounds;
    _motionDot.center = CGPointMake(CGRectGetMaxX(b) - 14, CGRectGetMaxY(b) - 14);
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if ([CPSettings shared].dashboards.count == 0 && !_didAutoOpenAdmin) {
        _didAutoOpenAdmin = YES;
        [self openAdmin];
    }
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)g shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)o {
    return YES;
}

#pragma mark - Loading

- (void)showMessage:(NSString *)message {
    _messageLabel.text = message;
    _messageLabel.hidden = message.length == 0;
}

- (void)loadDashboardAtIndex:(NSInteger)index {
    NSArray<NSString *> *dashboards = [CPSettings shared].dashboards;
    _loadedDashboards = dashboards;
    [_retryTimer invalidate];
    _retryTimer = nil;

    if (dashboards.count == 0) {
        [_webView loadHTMLString:@"<html><body style='background:#000'></body></html>" baseURL:nil];
        [self showMessage:[NSString stringWithFormat:@"%@\n\n%@", CPL(@"kiosk.noDashboard"), CPL(@"kiosk.adminHint")]];
        return;
    }
    _index = ((index % (NSInteger)dashboards.count) + dashboards.count) % dashboards.count;
    NSURL *url = [NSURL URLWithString:[dashboards[_index] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]]];
    if (!url || !url.scheme) {
        [self showMessage:[NSString stringWithFormat:CPL(@"kiosk.invalidURL"), dashboards[_index]]];
        return;
    }
    [self showMessage:nil];
    _lastSwitch = _lastReload = CFAbsoluteTimeGetCurrent();
    [_webView loadRequest:[NSURLRequest requestWithURL:url cachePolicy:NSURLRequestUseProtocolCachePolicy timeoutInterval:30]];
}

- (void)reloadCurrent {
    _lastReload = CFAbsoluteTimeGetCurrent();
    if (_webView.URL && ![_webView.URL.absoluteString isEqualToString:@"about:blank"]) [_webView reload];
    else [self loadDashboardAtIndex:_index];
}

- (void)tick {
    CPSettings *s = [CPSettings shared];
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    CPScreenController *screen = [CPScreenController shared];

    // Rotation: only when there are several dashboards and nobody touched the
    // screen for a full interval (so it doesn't flip away while being used).
    if (s.rotateInterval > 0 && s.dashboards.count > 1 && !_adminOpen) {
        CFAbsoluteTime since = now - MAX(_lastSwitch, screen.lastTouch);
        if (since >= s.rotateInterval) [self loadDashboardAtIndex:_index + 1];
    }

    if (s.reloadInterval > 0 && now - _lastReload >= s.reloadInterval && now - screen.lastTouch > 30) {
        [self reloadCurrent];
    }

    if (s.nightlyReloadHour >= 0 && now - screen.lastTouch > 30) {
        NSDateComponents *dc = [[NSCalendar currentCalendar] components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitHour | NSCalendarUnitMinute) fromDate:[NSDate date]];
        NSInteger dayKey = dc.year * 10000 + dc.month * 100 + dc.day;
        if (dc.hour == s.nightlyReloadHour && dc.minute == 0 && _lastNightlyReloadDay != dayKey) {
            _lastNightlyReloadDay = dayKey;
            NSLog(@"[CamPresence] nightly reload at %02ld:00", (long)s.nightlyReloadHour);
            [self reloadCurrent];
        }
    }
}

- (void)scheduleRetry:(NSError *)error {
    if (error.code == NSURLErrorCancelled) return;
    if ([error.domain isEqualToString:@"WebKitErrorDomain"] && error.code == 102) return; // frame load interrupted
    NSString *url = _loadedDashboards.count ? _loadedDashboards[_index] : @"";
    [self showMessage:[NSString stringWithFormat:CPL(@"kiosk.loadError"), url, error.localizedDescription]];
    [_retryTimer invalidate];
    _retryTimer = [NSTimer scheduledTimerWithTimeInterval:10 repeats:NO block:^(NSTimer *t) {
        [self loadDashboardAtIndex:self->_index];
    }];
}

#pragma mark - Notifications

- (void)settingsChanged:(NSNotification *)n {
    if (![[CPSettings shared].dashboards isEqualToArray:_loadedDashboards ?: @[]]) {
        [self loadDashboardAtIndex:MIN(_index, (NSInteger)[CPSettings shared].dashboards.count - 1)];
    }
    [self updateIndicator];
}

- (void)screenDidWake:(NSNotification *)n {
    if ([CPSettings shared].returnToFirstDashboardOnWake && _index != 0) [self loadDashboardAtIndex:0];
}

- (void)updateIndicator {
    CPSettings *s = [CPSettings shared];
    _motionDot.hidden = !(s.showMotionIndicator && s.motionEnabled);
    [self.view bringSubviewToFront:_motionDot];
}

- (void)motionLevel:(NSNotification *)n {
    if (_motionDot.hidden) return;
    float level = [n.userInfo[@"level"] floatValue];
    float threshold = [n.userInfo[@"threshold"] floatValue];
    _motionDot.backgroundColor = level >= threshold ? [UIColor systemGreenColor]
                                : (level > 0 ? [UIColor systemYellowColor] : [UIColor systemGrayColor]);
}

#pragma mark - Admin

- (void)adminGesture:(UILongPressGestureRecognizer *)g {
    if (g.state == UIGestureRecognizerStateBegan) [self openAdmin];
}

- (void)openAdmin {
    if (_adminOpen || self.presentedViewController) return;
    CPSettings *s = [CPSettings shared];
    if (!s.passwordEnabled) { [self presentAdmin]; return; }

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:CPL(@"password.title")
                                                                   message:CPL(@"password.enter")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.secureTextEntry = YES;
        tf.placeholder = CPL(@"password.placeholder");
    }];
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.ok") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *pw = weakAlert.textFields.firstObject.text ?: @"";
        if ([s verifyPassword:pw]) {
            [self presentAdmin];
        } else {
            UIAlertController *wrong = [UIAlertController alertControllerWithTitle:CPL(@"password.wrong") message:nil
                                                                    preferredStyle:UIAlertControllerStyleAlert];
            [wrong addAction:[UIAlertAction actionWithTitle:CPL(@"common.ok") style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:wrong animated:YES completion:nil];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)presentAdmin {
    _adminOpen = YES;
    CPAdminViewController *admin = [CPAdminViewController new];
    admin.kiosk = self;
    __weak typeof(self) weakSelf = self;
    admin.onClose = ^{
        typeof(self) strongSelf = weakSelf;
        if (!strongSelf) return;
        strongSelf->_adminOpen = NO;
        strongSelf->_lastSwitch = CFAbsoluteTimeGetCurrent();
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:admin];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)clearWebsiteDataWithCompletion:(void (^)(void))completion {
    WKWebsiteDataStore *store = [WKWebsiteDataStore defaultDataStore];
    [store removeDataOfTypes:[WKWebsiteDataStore allWebsiteDataTypes]
               modifiedSince:[NSDate dateWithTimeIntervalSince1970:0]
           completionHandler:^{
        [self loadDashboardAtIndex:self->_index];
        if (completion) completion();
    }];
}

#pragma mark - WKNavigationDelegate

- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    [self showMessage:nil];
}

- (void)webView:(WKWebView *)webView didFailNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self scheduleRetry:error];
}

- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    [self scheduleRetry:error];
}

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    NSLog(@"[CamPresence] web content process terminated - reloading");
    [self loadDashboardAtIndex:_index];
}

- (void)webView:(WKWebView *)webView didReceiveAuthenticationChallenge:(NSURLAuthenticationChallenge *)challenge
completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential *))completionHandler {
    if ([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust] &&
        [CPSettings shared].acceptInvalidCertificates && challenge.protectionSpace.serverTrust) {
        completionHandler(NSURLSessionAuthChallengeUseCredential,
                          [NSURLCredential credentialForTrust:challenge.protectionSpace.serverTrust]);
        return;
    }
    completionHandler(NSURLSessionAuthChallengePerformDefaultHandling, nil);
}

#pragma mark - WKUIDelegate

// Links with target=_blank: open in the same view instead of nowhere.
- (WKWebView *)webView:(WKWebView *)webView createWebViewWithConfiguration:(WKWebViewConfiguration *)configuration
   forNavigationAction:(WKNavigationAction *)navigationAction windowFeatures:(WKWindowFeatures *)windowFeatures {
    if (!navigationAction.targetFrame.isMainFrame && navigationAction.request.URL) {
        [webView loadRequest:navigationAction.request];
    }
    return nil;
}

// JS alert/confirm from the dashboard (e.g. HA confirmation dialogs).
- (void)webView:(WKWebView *)webView runJavaScriptAlertPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(void))completionHandler {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:CPL(@"common.ok") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { completionHandler(); }]];
    if (self.presentedViewController) { completionHandler(); return; }
    [self presentViewController:a animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView runJavaScriptConfirmPanelWithMessage:(NSString *)message initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(BOOL))completionHandler {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { completionHandler(NO); }]];
    [a addAction:[UIAlertAction actionWithTitle:CPL(@"common.ok") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { completionHandler(YES); }]];
    if (self.presentedViewController) { completionHandler(NO); return; }
    [self presentViewController:a animated:YES completion:nil];
}

@end
