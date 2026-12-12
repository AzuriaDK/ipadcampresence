#import "CPLocalization.h"
#import "CPSettings.h"

static NSBundle *gBundle;

void CPReloadLocalization(void) {
    NSString *lang = [CPSettings shared].language;
    NSBundle *main = [NSBundle mainBundle];
    if ([lang isEqualToString:@"auto"]) {
        NSString *preferred = [[NSBundle preferredLocalizationsFromArray:@[@"en", @"da", @"de"]
                                                          forPreferences:[NSLocale preferredLanguages]] firstObject];
        lang = preferred ?: @"en";
    }
    NSString *path = [main pathForResource:lang ofType:@"lproj"];
    gBundle = path ? [NSBundle bundleWithPath:path] : main;
}

NSString *CPL(NSString *key) {
    if (!gBundle) CPReloadLocalization();
    NSString *s = [gBundle localizedStringForKey:key value:nil table:nil];
    if (!s || [s isEqualToString:key]) {
        NSString *en = [[NSBundle mainBundle] pathForResource:@"en" ofType:@"lproj"];
        if (en) s = [[NSBundle bundleWithPath:en] localizedStringForKey:key value:key table:nil];
    }
    return s ?: key;
}
