#import "CPAdminViewController.h"
#import "CPKioskViewController.h"
#import "CPAppDelegate.h"
#import "CPScreenController.h"
#import "CPSettings.h"
#import "CPLocalization.h"
#import <AVFoundation/AVFoundation.h>

#pragma mark - Helper cells

@interface CPSliderCell : UITableViewCell
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *valueLabel;
@property (nonatomic, strong) UISlider *slider;
@property (nonatomic, copy) void (^onChange)(float value, BOOL finished);
@end

@implementation CPSliderCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _titleLabel = [UILabel new];
        _valueLabel = [UILabel new];
        _valueLabel.textColor = [UIColor secondaryLabelColor];
        _valueLabel.textAlignment = NSTextAlignmentRight;
        _valueLabel.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightRegular];
        _slider = [UISlider new];
        [_slider addTarget:self action:@selector(changed) forControlEvents:UIControlEventValueChanged];
        [_slider addTarget:self action:@selector(finished) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside];
        for (UIView *v in @[_titleLabel, _valueLabel, _slider]) {
            v.translatesAutoresizingMaskIntoConstraints = NO;
            [self.contentView addSubview:v];
        }
        UILayoutGuide *m = self.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[
            [_titleLabel.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [_titleLabel.topAnchor constraintEqualToAnchor:m.topAnchor],
            [_valueLabel.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [_valueLabel.firstBaselineAnchor constraintEqualToAnchor:_titleLabel.firstBaselineAnchor],
            [_valueLabel.leadingAnchor constraintGreaterThanOrEqualToAnchor:_titleLabel.trailingAnchor constant:8],
            [_slider.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [_slider.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [_slider.topAnchor constraintEqualToAnchor:_titleLabel.bottomAnchor constant:10],
            [_slider.bottomAnchor constraintEqualToAnchor:m.bottomAnchor],
        ]];
    }
    return self;
}
- (void)changed { if (self.onChange) self.onChange(self.slider.value, NO); }
- (void)finished { if (self.onChange) self.onChange(self.slider.value, YES); }
@end

@interface CPPreviewCell : UITableViewCell
@property (nonatomic, strong) AVCaptureVideoPreviewLayer *previewLayer;
@property (nonatomic, strong) UIView *previewView;
@property (nonatomic, strong) UIProgressView *levelBar;
@property (nonatomic, strong) UIView *thresholdMark;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic) float threshold;
@end

@implementation CPPreviewCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:rid])) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _previewView = [UIView new];
        _previewView.backgroundColor = [UIColor blackColor];
        _previewView.layer.cornerRadius = 8;
        _previewView.clipsToBounds = YES;
        _levelBar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
        _levelBar.progressTintColor = [UIColor systemYellowColor];
        _thresholdMark = [UIView new];
        _thresholdMark.backgroundColor = [UIColor systemRedColor];
        _statusLabel = [UILabel new];
        _statusLabel.font = [UIFont systemFontOfSize:13];
        _statusLabel.textColor = [UIColor secondaryLabelColor];
        for (UIView *v in @[_previewView, _levelBar, _statusLabel]) {
            v.translatesAutoresizingMaskIntoConstraints = NO;
            [self.contentView addSubview:v];
        }
        [_levelBar addSubview:_thresholdMark];
        UILayoutGuide *m = self.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[
            [_previewView.topAnchor constraintEqualToAnchor:m.topAnchor],
            [_previewView.centerXAnchor constraintEqualToAnchor:m.centerXAnchor],
            [_previewView.heightAnchor constraintEqualToConstant:180],
            [_previewView.widthAnchor constraintEqualToConstant:240],
            [_levelBar.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [_levelBar.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [_levelBar.topAnchor constraintEqualToAnchor:_previewView.bottomAnchor constant:14],
            [_statusLabel.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [_statusLabel.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
            [_statusLabel.topAnchor constraintEqualToAnchor:_levelBar.bottomAnchor constant:8],
            [_statusLabel.bottomAnchor constraintEqualToAnchor:m.bottomAnchor],
        ]];
    }
    return self;
}
- (void)attachSession:(AVCaptureSession *)session {
    if (self.previewLayer.session == session) return;
    [self.previewLayer removeFromSuperlayer];
    self.previewLayer = [AVCaptureVideoPreviewLayer layerWithSession:session];
    self.previewLayer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    [self.previewView.layer addSublayer:self.previewLayer];
    [self setNeedsLayout];
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.previewLayer.frame = self.previewView.bounds;
    AVCaptureConnection *c = self.previewLayer.connection;
    if (c.isVideoOrientationSupported) {
        UIInterfaceOrientation o = self.window.windowScene.interfaceOrientation;
        AVCaptureVideoOrientation vo = AVCaptureVideoOrientationPortrait;
        switch (o) {
            case UIInterfaceOrientationLandscapeLeft: vo = AVCaptureVideoOrientationLandscapeLeft; break;
            case UIInterfaceOrientationLandscapeRight: vo = AVCaptureVideoOrientationLandscapeRight; break;
            case UIInterfaceOrientationPortraitUpsideDown: vo = AVCaptureVideoOrientationPortraitUpsideDown; break;
            default: break;
        }
        c.videoOrientation = vo;
    }
    CGRect b = self.levelBar.bounds;
    // Bar is shown on a 0..threshold*3 scale so the interesting range is visible.
    CGFloat x = b.size.width / 3.0;
    self.thresholdMark.frame = CGRectMake(x - 1, -4, 2, b.size.height + 8);
}
@end

#pragma mark - Admin

static NSString *const R_DashAdd = @"dash.add";
static NSString *const R_Rotate = @"rotate";
static NSString *const R_FirstOnWake = @"firstOnWake";
static NSString *const R_Reload = @"reload";
static NSString *const R_NightlyReload = @"nightlyReload";
static NSString *const R_Certs = @"certs";
static NSString *const R_ReloadNow = @"reloadNow";
static NSString *const R_ClearData = @"clearData";
static NSString *const R_Motion = @"motion";
static NSString *const R_Sensitivity = @"sensitivity";
static NSString *const R_Preview = @"preview";
static NSString *const R_Indicator = @"indicator";
static NSString *const R_Timeout = @"timeout";
static NSString *const R_Brightness = @"brightness";
static NSString *const R_AutoDim = @"autoDim";
static NSString *const R_NightMode = @"nightMode";
static NSString *const R_NightStart = @"nightStart";
static NSString *const R_NightEnd = @"nightEnd";
static NSString *const R_NightBrightness = @"nightBrightness";
static NSString *const R_OffMethod = @"offMethod";
static NSString *const R_TestOff = @"testOff";
static NSString *const R_HAEnabled = @"ha.enabled";
static NSString *const R_HAURL = @"ha.url";
static NSString *const R_HAToken = @"ha.token";
static NSString *const R_HAPrefix = @"ha.prefix";
static NSString *const R_HAMotionTimeout = @"ha.motionTimeout";
static NSString *const R_Watchdog = @"watchdog";
static NSString *const R_Password = @"password";
static NSString *const R_ChangePassword = @"changePassword";
static NSString *const R_Language = @"language";
static NSString *const R_Version = @"version";

@implementation CPAdminViewController {
    NSArray<NSArray<NSString *> *> *_sections;
    NSArray<NSString *> *_sectionTitles;
    NSArray<NSString *> *_sectionFooters;
    __weak CPPreviewCell *_previewCell;
}

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 50;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(motionLevel:) name:CPMotionLevelNotification object:nil];
    [self rebuild];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)rebuild {
    CPSettings *s = [CPSettings shared];
    self.title = CPL(@"admin.title");
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:CPL(@"common.done")
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self action:@selector(close)];

    NSMutableArray *dash = [NSMutableArray array];
    for (NSUInteger i = 0; i < s.dashboards.count; i++) [dash addObject:[NSString stringWithFormat:@"dash.%lu", (unsigned long)i]];
    [dash addObject:R_DashAdd];

    NSMutableArray *security = [NSMutableArray arrayWithObject:R_Password];
    if (s.passwordEnabled) [security addObject:R_ChangePassword];

    NSMutableArray *motion = [NSMutableArray arrayWithObject:R_Motion];
    if (s.motionEnabled) [motion addObjectsFromArray:@[R_Sensitivity, R_Preview, R_Indicator]];

    NSMutableArray *screenRows = [NSMutableArray arrayWithArray:@[R_Timeout, R_Brightness, R_AutoDim, R_NightMode]];
    if (s.nightModeEnabled) [screenRows addObjectsFromArray:@[R_NightStart, R_NightEnd, R_NightBrightness]];
    [screenRows addObjectsFromArray:@[R_OffMethod, R_TestOff]];

    NSMutableArray *ha = [NSMutableArray arrayWithObject:R_HAEnabled];
    if (s.haEnabled) [ha addObjectsFromArray:@[R_HAURL, R_HAToken, R_HAPrefix, R_HAMotionTimeout]];

    _sections = @[
        dash,
        @[R_Rotate, R_FirstOnWake, R_Reload, R_NightlyReload, R_Certs, R_ReloadNow, R_ClearData],
        motion,
        screenRows,
        ha,
        @[R_Watchdog],
        security,
        @[R_Language],
        @[R_Version],
    ];
    _sectionTitles = @[
        CPL(@"section.dashboards"), CPL(@"section.display"), CPL(@"section.motion"), CPL(@"section.screen"),
        CPL(@"section.ha"), CPL(@"section.watchdog"), CPL(@"section.security"), CPL(@"section.language"), CPL(@"section.about"),
    ];
    NSString *screenFooter = [CPScreenController shared].backlightAPIAvailable
        ? CPL(@"footer.screen") : [NSString stringWithFormat:@"%@\n\n%@", CPL(@"footer.screen"), CPL(@"footer.noBacklightAPI")];
    _sectionFooters = @[
        CPL(@"footer.dashboards"), CPL(@"footer.display"), CPL(@"footer.motion"), screenFooter,
        CPL(@"footer.ha"), CPL(@"footer.watchdog"), CPL(@"footer.security"), @"", CPL(@"footer.about"),
    ];
    [self.tableView reloadData];
}

- (void)close {
    [self.view endEditing:YES];
    [[CPSettings shared] notifyChanged];
    void (^onClose)(void) = self.onClose;
    [self.navigationController dismissViewControllerAnimated:YES completion:^{ if (onClose) onClose(); }];
}

- (void)save {
    [[CPSettings shared] notifyChanged];
}

#pragma mark - Formatting

- (NSLocale *)locale {
    NSString *lang = [CPSettings shared].language;
    if ([lang isEqualToString:@"auto"]) return [NSLocale currentLocale];
    return [NSLocale localeWithLocaleIdentifier:lang];
}

- (NSString *)durationString:(NSInteger)seconds offKey:(NSString *)offKey {
    if (seconds <= 0) return CPL(offKey);
    NSDateComponentsFormatter *f = [NSDateComponentsFormatter new];
    NSCalendar *cal = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    cal.locale = [self locale];
    f.calendar = cal;
    f.unitsStyle = NSDateComponentsFormatterUnitsStyleShort;
    f.allowedUnits = NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond;
    return [f stringFromTimeInterval:seconds] ?: [NSString stringWithFormat:@"%lds", (long)seconds];
}

#pragma mark - Table data

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return _sections.count; }
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s { return _sections[s].count; }
- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s { return _sectionTitles[s]; }
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s {
    return _sectionFooters[s].length ? _sectionFooters[s] : nil;
}

- (NSString *)rowAt:(NSIndexPath *)ip { return _sections[ip.section][ip.row]; }

- (UITableViewCell *)valueCell:(NSString *)title value:(NSString *)value {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    c.textLabel.text = title;
    c.detailTextLabel.text = value;
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return c;
}

- (UITableViewCell *)switchCell:(NSString *)title on:(BOOL)on action:(SEL)action {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.textLabel.text = title;
    c.textLabel.numberOfLines = 0;
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    UISwitch *sw = [UISwitch new];
    sw.on = on;
    [sw addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    c.accessoryView = sw;
    return c;
}

- (UITableViewCell *)buttonCell:(NSString *)title destructive:(BOOL)destructive {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.textLabel.text = title;
    c.textLabel.textColor = destructive ? [UIColor systemRedColor] : self.view.tintColor;
    return c;
}

- (UITableViewCell *)segmentCell:(NSArray<NSString *> *)items selected:(NSInteger)idx action:(SEL)action title:(NSString *)title {
    UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:items];
    seg.selectedSegmentIndex = idx;
    [seg addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    seg.translatesAutoresizingMaskIntoConstraints = NO;
    [c.contentView addSubview:seg];
    UILayoutGuide *m = c.contentView.layoutMarginsGuide;
    if (title) {
        UILabel *l = [UILabel new];
        l.text = title;
        l.translatesAutoresizingMaskIntoConstraints = NO;
        [c.contentView addSubview:l];
        [NSLayoutConstraint activateConstraints:@[
            [l.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
            [l.topAnchor constraintEqualToAnchor:m.topAnchor],
            [seg.topAnchor constraintEqualToAnchor:l.bottomAnchor constant:10],
        ]];
    } else {
        [seg.topAnchor constraintEqualToAnchor:m.topAnchor].active = YES;
    }
    [NSLayoutConstraint activateConstraints:@[
        [seg.leadingAnchor constraintEqualToAnchor:m.leadingAnchor],
        [seg.trailingAnchor constraintEqualToAnchor:m.trailingAnchor],
        [seg.bottomAnchor constraintEqualToAnchor:m.bottomAnchor],
    ]];
    return c;
}

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    CPSettings *s = [CPSettings shared];
    NSString *r = [self rowAt:ip];

    if ([r hasPrefix:@"dash."] && ![r isEqualToString:R_DashAdd]) {
        NSInteger i = [[r substringFromIndex:5] integerValue];
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
        c.textLabel.text = [NSString stringWithFormat:@"%@ %ld", CPL(@"dash.item"), (long)i + 1];
        c.detailTextLabel.text = s.dashboards[i];
        c.detailTextLabel.textColor = [UIColor secondaryLabelColor];
        c.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
        c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return c;
    }
    if ([r isEqualToString:R_DashAdd]) return [self buttonCell:CPL(@"dash.add") destructive:NO];
    if ([r isEqualToString:R_Rotate]) return [self valueCell:CPL(@"display.rotate") value:[self durationString:s.rotateInterval offKey:@"common.off"]];
    if ([r isEqualToString:R_FirstOnWake]) return [self switchCell:CPL(@"display.firstOnWake") on:s.returnToFirstDashboardOnWake action:@selector(toggleFirstOnWake:)];
    if ([r isEqualToString:R_Reload]) return [self valueCell:CPL(@"display.reload") value:[self durationString:s.reloadInterval offKey:@"common.off"]];
    if ([r isEqualToString:R_NightlyReload]) {
        NSString *val = s.nightlyReloadHour < 0 ? CPL(@"common.off") : [NSString stringWithFormat:@"%02ld:00", (long)s.nightlyReloadHour];
        return [self valueCell:CPL(@"display.nightlyReload") value:val];
    }
    if ([r isEqualToString:R_Certs]) return [self switchCell:CPL(@"display.certs") on:s.acceptInvalidCertificates action:@selector(toggleCerts:)];
    if ([r isEqualToString:R_ReloadNow]) return [self buttonCell:CPL(@"display.reloadNow") destructive:NO];
    if ([r isEqualToString:R_ClearData]) return [self buttonCell:CPL(@"display.clearData") destructive:YES];
    if ([r isEqualToString:R_Motion]) return [self switchCell:CPL(@"motion.enabled") on:s.motionEnabled action:@selector(toggleMotion:)];
    if ([r isEqualToString:R_Sensitivity]) {
        CPSliderCell *c = [[CPSliderCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.titleLabel.text = CPL(@"motion.sensitivity");
        c.slider.minimumValue = 1; c.slider.maximumValue = 100;
        c.slider.value = s.sensitivity;
        c.valueLabel.text = [NSString stringWithFormat:@"%ld", (long)s.sensitivity];
        __weak CPSliderCell *wc = c;
        c.onChange = ^(float v, BOOL finished) {
            wc.valueLabel.text = [NSString stringWithFormat:@"%d", (int)lroundf(v)];
            [CPSettings shared].sensitivity = lroundf(v);
            [CPAppDelegate shared].motionDetector.sensitivity = lroundf(v);
            if (finished) [[CPSettings shared] notifyChanged];
        };
        return c;
    }
    if ([r isEqualToString:R_Preview]) {
        CPPreviewCell *c = [[CPPreviewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        [c attachSession:[CPAppDelegate shared].motionDetector.session];
        c.statusLabel.text = CPL(@"motion.waiting");
        AVAuthorizationStatus st = [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeVideo];
        if (st == AVAuthorizationStatusDenied || st == AVAuthorizationStatusRestricted) c.statusLabel.text = CPL(@"motion.denied");
        _previewCell = c;
        return c;
    }
    if ([r isEqualToString:R_Indicator]) return [self switchCell:CPL(@"motion.indicator") on:s.showMotionIndicator action:@selector(toggleIndicator:)];
    if ([r isEqualToString:R_Timeout]) return [self valueCell:CPL(@"screen.timeout") value:[self durationString:s.screenOffTimeout offKey:@"common.never"]];
    if ([r isEqualToString:R_Brightness]) {
        CPSliderCell *c = [[CPSliderCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.titleLabel.text = CPL(@"screen.brightness");
        c.slider.minimumValue = 0.05; c.slider.maximumValue = 1.0;
        c.slider.value = s.awakeBrightness;
        c.valueLabel.text = [NSString stringWithFormat:@"%d %%", (int)lroundf(s.awakeBrightness * 100)];
        __weak CPSliderCell *wc = c;
        c.onChange = ^(float v, BOOL finished) {
            wc.valueLabel.text = [NSString stringWithFormat:@"%d %%", (int)lroundf(v * 100)];
            [CPSettings shared].awakeBrightness = v;
            [UIScreen mainScreen].brightness = v;
            if (finished) [[CPSettings shared] notifyChanged];
        };
        return c;
    }
    if ([r isEqualToString:R_AutoDim]) return [self switchCell:CPL(@"screen.autoDim") on:s.autoDimEnabled action:@selector(toggleAutoDim:)];
    if ([r isEqualToString:R_NightMode]) return [self switchCell:CPL(@"screen.nightMode") on:s.nightModeEnabled action:@selector(toggleNightMode:)];
    if ([r isEqualToString:R_NightStart]) return [self valueCell:CPL(@"screen.nightStart") value:[NSString stringWithFormat:@"%02ld:00", (long)s.nightStartHour]];
    if ([r isEqualToString:R_NightEnd]) return [self valueCell:CPL(@"screen.nightEnd") value:[NSString stringWithFormat:@"%02ld:00", (long)s.nightEndHour]];
    if ([r isEqualToString:R_NightBrightness]) {
        CPSliderCell *c = [[CPSliderCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        c.titleLabel.text = CPL(@"screen.nightBrightness");
        c.slider.minimumValue = 0.05; c.slider.maximumValue = 0.60;
        c.slider.value = s.nightBrightness;
        c.valueLabel.text = [NSString stringWithFormat:@"%d %%", (int)lroundf(s.nightBrightness * 100)];
        __weak CPSliderCell *wc = c;
        c.onChange = ^(float v, BOOL finished) {
            wc.valueLabel.text = [NSString stringWithFormat:@"%d %%", (int)lroundf(v * 100)];
            [CPSettings shared].nightBrightness = v;
            if (finished) [[CPSettings shared] notifyChanged];
        };
        return c;
    }
    if ([r isEqualToString:R_OffMethod]) {
        return [self segmentCell:@[CPL(@"screen.method.dim"), CPL(@"screen.method.backlight")]
                        selected:s.screenOffMethod action:@selector(offMethodChanged:) title:CPL(@"screen.method")];
    }
    if ([r isEqualToString:R_TestOff]) return [self buttonCell:CPL(@"screen.test") destructive:NO];
    if ([r isEqualToString:R_HAEnabled]) return [self switchCell:CPL(@"ha.enabled") on:s.haEnabled action:@selector(toggleHA:)];
    if ([r isEqualToString:R_HAURL]) return [self valueCell:CPL(@"ha.url") value:s.haURL.length ? s.haURL : CPL(@"ha.notSet")];
    if ([r isEqualToString:R_HAToken]) return [self valueCell:CPL(@"ha.token") value:s.haToken.length ? @"••••••••" : CPL(@"ha.notSet")];
    if ([r isEqualToString:R_HAPrefix]) return [self valueCell:CPL(@"ha.prefix") value:s.haEntityPrefix];
    if ([r isEqualToString:R_HAMotionTimeout]) return [self valueCell:CPL(@"ha.motionTimeout") value:[self durationString:s.haMotionTimeout offKey:@"common.off"]];
    if ([r isEqualToString:R_Watchdog]) return [self switchCell:CPL(@"watchdog.enabled") on:s.watchdogEnabled action:@selector(toggleWatchdog:)];
    if ([r isEqualToString:R_Password]) return [self switchCell:CPL(@"security.password") on:s.passwordEnabled action:@selector(togglePassword:)];
    if ([r isEqualToString:R_ChangePassword]) return [self buttonCell:CPL(@"security.change") destructive:NO];
    if ([r isEqualToString:R_Language]) {
        NSArray *codes = @[@"auto", @"en", @"da", @"de"];
        NSUInteger found = [codes indexOfObject:s.language];
        NSInteger idx = found == NSNotFound ? 0 : (NSInteger)found;
        return [self segmentCell:@[CPL(@"language.auto"), @"English", @"Dansk", @"Deutsch"]
                        selected:idx action:@selector(languageChanged:) title:nil];
    }
    if ([r isEqualToString:R_Version]) {
        UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
        c.textLabel.text = CPL(@"about.version");
        NSDictionary *info = [NSBundle mainBundle].infoDictionary;
        c.detailTextLabel.text = [NSString stringWithFormat:@"%@ (%@)", info[@"CFBundleShortVersionString"], info[@"CFBundleVersion"]];
        c.selectionStyle = UITableViewCellSelectionStyleNone;
        return c;
    }
    return [UITableViewCell new];
}

- (BOOL)tableView:(UITableView *)tv canEditRowAtIndexPath:(NSIndexPath *)ip {
    NSString *r = [self rowAt:ip];
    return [r hasPrefix:@"dash."] && ![r isEqualToString:R_DashAdd];
}

- (void)tableView:(UITableView *)tv commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)ip {
    if (style != UITableViewCellEditingStyleDelete) return;
    [self removeDashboardAtIndex:[[[self rowAt:ip] substringFromIndex:5] integerValue]];
}

#pragma mark - Selection

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    NSString *r = [self rowAt:ip];
    UITableViewCell *cell = [tv cellForRowAtIndexPath:ip];
    CPSettings *s = [CPSettings shared];

    if ([r isEqualToString:R_DashAdd]) { [self editDashboardAtIndex:-1]; return; }
    if ([r hasPrefix:@"dash."]) { [self dashboardActions:[[r substringFromIndex:5] integerValue] cell:cell]; return; }

    if ([r isEqualToString:R_Rotate]) {
        [self chooseDuration:@[@0, @15, @30, @60, @120, @300, @600, @1800] offKey:@"common.off" title:CPL(@"display.rotate") cell:cell
                     handler:^(NSInteger v) { s.rotateInterval = v; }];
    } else if ([r isEqualToString:R_Reload]) {
        [self chooseDuration:@[@0, @900, @1800, @3600, @10800, @21600, @43200, @86400] offKey:@"common.off" title:CPL(@"display.reload") cell:cell
                     handler:^(NSInteger v) { s.reloadInterval = v; }];
    } else if ([r isEqualToString:R_NightlyReload]) {
        [self chooseHour:@[@(-1), @0, @1, @2, @3, @4, @5] includeOff:YES title:CPL(@"display.nightlyReload") cell:cell
                 handler:^(NSInteger h) { s.nightlyReloadHour = h; }];
    } else if ([r isEqualToString:R_NightStart]) {
        [self chooseHour:@[@19, @20, @21, @22, @23, @0] includeOff:NO title:CPL(@"screen.nightStart") cell:cell
                 handler:^(NSInteger h) { s.nightStartHour = h; }];
    } else if ([r isEqualToString:R_NightEnd]) {
        [self chooseHour:@[@5, @6, @7, @8, @9, @10] includeOff:NO title:CPL(@"screen.nightEnd") cell:cell
                 handler:^(NSInteger h) { s.nightEndHour = h; }];
    } else if ([r isEqualToString:R_Timeout]) {
        [self chooseDuration:@[@0, @15, @30, @60, @120, @300, @600, @900, @1800, @3600] offKey:@"common.never" title:CPL(@"screen.timeout") cell:cell
                     handler:^(NSInteger v) { s.screenOffTimeout = v; }];
    } else if ([r isEqualToString:R_ReloadNow]) {
        [self.kiosk reloadCurrent];
    } else if ([r isEqualToString:R_ClearData]) {
        [self confirm:CPL(@"display.clearData.confirm") destructiveTitle:CPL(@"display.clearData") cell:cell action:^{
            [self.kiosk clearWebsiteDataWithCompletion:nil];
        }];
    } else if ([r isEqualToString:R_TestOff]) {
        [self close];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [[CPScreenController shared] testSleepFor:5];
        });
    } else if ([r isEqualToString:R_HAURL]) {
        [self editTextFieldWithTitle:CPL(@"ha.url") placeholder:@"http://192.168.1.10:8123" current:s.haURL secure:NO keyboard:UIKeyboardTypeURL handler:^(NSString *v) {
            NSString *url = [v stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            if (url.length > 0 && ![url containsString:@"://"]) url = [@"http://" stringByAppendingString:url];
            s.haURL = url;
        }];
    } else if ([r isEqualToString:R_HAToken]) {
        [self editTextFieldWithTitle:CPL(@"ha.token") placeholder:@"Long-Lived Access Token" current:s.haToken secure:YES keyboard:UIKeyboardTypeASCIICapable handler:^(NSString *v) {
            s.haToken = [v stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        }];
    } else if ([r isEqualToString:R_HAPrefix]) {
        [self editTextFieldWithTitle:CPL(@"ha.prefix") placeholder:@"campresence" current:s.haEntityPrefix secure:NO keyboard:UIKeyboardTypeASCIICapable handler:^(NSString *v) {
            NSString *p = [v stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            s.haEntityPrefix = p.length ? p : @"campresence";
        }];
    } else if ([r isEqualToString:R_HAMotionTimeout]) {
        [self chooseDuration:@[@5, @10, @15, @30, @60, @120, @300] offKey:@"common.off" title:CPL(@"ha.motionTimeout") cell:cell
                     handler:^(NSInteger v) { s.haMotionTimeout = v; }];
    } else if ([r isEqualToString:R_ChangePassword]) {
        [self askNewPassword];
    }
}

- (void)presentSheet:(UIAlertController *)sheet fromCell:(UITableViewCell *)cell {
    sheet.popoverPresentationController.sourceView = cell ?: self.view;
    sheet.popoverPresentationController.sourceRect = cell ? cell.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)chooseDuration:(NSArray<NSNumber *> *)values offKey:(NSString *)offKey title:(NSString *)title
                  cell:(UITableViewCell *)cell handler:(void (^)(NSInteger))handler {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *v in values) {
        [sheet addAction:[UIAlertAction actionWithTitle:[self durationString:v.integerValue offKey:offKey] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            handler(v.integerValue);
            [self save];
            [self rebuild];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentSheet:sheet fromCell:cell];
}

- (void)confirm:(NSString *)message destructiveTitle:(NSString *)title cell:(UITableViewCell *)cell action:(void (^)(void))action {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:message preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) { action(); }]];
    [sheet addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentSheet:sheet fromCell:cell];
}

#pragma mark - Dashboards

- (void)dashboardActions:(NSInteger)index cell:(UITableViewCell *)cell {
    NSArray *list = [CPSettings shared].dashboards;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:list[index] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:CPL(@"dash.edit") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        [self editDashboardAtIndex:index];
    }]];
    if (index > 0) {
        [sheet addAction:[UIAlertAction actionWithTitle:CPL(@"dash.moveUp") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSMutableArray *m = [[CPSettings shared].dashboards mutableCopy];
            [m exchangeObjectAtIndex:index withObjectAtIndex:index - 1];
            [CPSettings shared].dashboards = m;
            [self save];
            [self rebuild];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:CPL(@"dash.delete") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
        [self removeDashboardAtIndex:index];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentSheet:sheet fromCell:cell];
}

- (void)removeDashboardAtIndex:(NSInteger)index {
    NSMutableArray *m = [[CPSettings shared].dashboards mutableCopy];
    if (index < 0 || index >= (NSInteger)m.count) return;
    [m removeObjectAtIndex:index];
    [CPSettings shared].dashboards = m;
    [self save];
    [self rebuild];
}

- (void)editDashboardAtIndex:(NSInteger)index {
    NSArray *list = [CPSettings shared].dashboards;
    BOOL isNew = index < 0 || index >= (NSInteger)list.count;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:isNew ? CPL(@"dash.add") : CPL(@"dash.edit")
                                                                   message:CPL(@"dash.urlHelp")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"http://homeassistant.local:8123/lovelace/0";
        tf.keyboardType = UIKeyboardTypeURL;
        tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
        tf.autocorrectionType = UITextAutocorrectionTypeNo;
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
        tf.text = isNew ? @"http://" : list[index];
    }];
    __weak UIAlertController *wa = alert;
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *url = [wa.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (url.length == 0) return;
        if (![url containsString:@"://"]) url = [@"http://" stringByAppendingString:url];
        NSMutableArray *m = [[CPSettings shared].dashboards mutableCopy];
        if (isNew) [m addObject:url]; else m[index] = url;
        [CPSettings shared].dashboards = m;
        [self save];
        [self rebuild];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - Switch / segment actions

- (void)toggleFirstOnWake:(UISwitch *)sw { [CPSettings shared].returnToFirstDashboardOnWake = sw.on; [self save]; }
- (void)toggleCerts:(UISwitch *)sw { [CPSettings shared].acceptInvalidCertificates = sw.on; [self save]; }
- (void)toggleIndicator:(UISwitch *)sw { [CPSettings shared].showMotionIndicator = sw.on; [self save]; }
- (void)toggleWatchdog:(UISwitch *)sw { [CPSettings shared].watchdogEnabled = sw.on; [self save]; }

- (void)toggleMotion:(UISwitch *)sw {
    [CPSettings shared].motionEnabled = sw.on;
    [self save];
    [self rebuild];
}

- (void)toggleHA:(UISwitch *)sw {
    [CPSettings shared].haEnabled = sw.on;
    [self save];
    [self rebuild];
}

- (void)toggleAutoDim:(UISwitch *)sw {
    [CPSettings shared].autoDimEnabled = sw.on;
    [self save];
}

- (void)toggleNightMode:(UISwitch *)sw {
    [CPSettings shared].nightModeEnabled = sw.on;
    [self save];
    [self rebuild];
}

- (void)chooseHour:(NSArray<NSNumber *> *)hours includeOff:(BOOL)includeOff title:(NSString *)title
              cell:(UITableViewCell *)cell handler:(void (^)(NSInteger))handler {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSNumber *h in hours) {
        NSInteger hv = h.integerValue;
        NSString *label = (includeOff && hv < 0) ? CPL(@"common.off") : [NSString stringWithFormat:@"%02ld:00", (long)hv];
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            handler(hv);
            [self save];
            [self rebuild];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentSheet:sheet fromCell:cell];
}

- (void)editTextFieldWithTitle:(NSString *)title placeholder:(NSString *)placeholder current:(NSString *)current
                        secure:(BOOL)secure keyboard:(UIKeyboardType)kb handler:(void (^)(NSString *))handler {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = placeholder;
        tf.text = current;
        tf.secureTextEntry = secure;
        tf.keyboardType = kb;
        tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
        tf.autocorrectionType = UITextAutocorrectionTypeNo;
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak UIAlertController *wa = alert;
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        handler(wa.textFields.firstObject.text ?: @"");
        [self save];
        [self rebuild];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)offMethodChanged:(UISegmentedControl *)seg {
    [CPSettings shared].screenOffMethod = (CPScreenOffMethod)seg.selectedSegmentIndex;
    [self save];
}

- (void)languageChanged:(UISegmentedControl *)seg {
    NSArray *codes = @[@"auto", @"en", @"da", @"de"];
    [CPSettings shared].language = codes[seg.selectedSegmentIndex];
    [self save];
    CPReloadLocalization();
    [self rebuild];
}

- (void)togglePassword:(UISwitch *)sw {
    if (sw.on) {
        sw.on = NO; // only turns on once a password is actually set
        [self askNewPassword];
    } else {
        [[CPSettings shared] setPassword:nil];
        [self save];
        [self rebuild];
    }
}

- (void)askNewPassword {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:CPL(@"security.set") message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.secureTextEntry = YES; tf.placeholder = CPL(@"security.new"); }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.secureTextEntry = YES; tf.placeholder = CPL(@"security.repeat"); }];
    __weak UIAlertController *wa = alert;
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.cancel") style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) { [self rebuild]; }]];
    [alert addAction:[UIAlertAction actionWithTitle:CPL(@"common.save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        NSString *p1 = wa.textFields[0].text ?: @"", *p2 = wa.textFields[1].text ?: @"";
        NSString *error = nil;
        if (p1.length < 4) error = CPL(@"security.tooShort");
        else if (![p1 isEqualToString:p2]) error = CPL(@"security.mismatch");
        if (error) {
            UIAlertController *e = [UIAlertController alertControllerWithTitle:error message:nil preferredStyle:UIAlertControllerStyleAlert];
            [e addAction:[UIAlertAction actionWithTitle:CPL(@"common.ok") style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { [self rebuild]; }]];
            [self presentViewController:e animated:YES completion:nil];
            return;
        }
        [[CPSettings shared] setPassword:p1];
        [self save];
        [self rebuild];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - Live motion level

- (void)motionLevel:(NSNotification *)n {
    CPPreviewCell *c = _previewCell;
    if (!c) return;
    float level = [n.userInfo[@"level"] floatValue];
    float threshold = [n.userInfo[@"threshold"] floatValue];
    float scale = threshold * 3.f;
    c.levelBar.progress = scale > 0 ? MIN(1.f, level / scale) : 0;
    BOOL hit = level >= threshold;
    c.levelBar.progressTintColor = hit ? [UIColor systemGreenColor] : [UIColor systemYellowColor];
    c.statusLabel.text = [NSString stringWithFormat:@"%@: %.1f %%  ·  %@: %.1f %%%@",
                          CPL(@"motion.level"), level * 100, CPL(@"motion.threshold"), threshold * 100,
                          hit ? [@"  ·  " stringByAppendingString:CPL(@"motion.detected")] : @""];
}

@end
