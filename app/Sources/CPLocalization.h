#import <Foundation/Foundation.h>

/// Localized string honoring the in-app language override (auto/en/da/de).
FOUNDATION_EXPORT NSString *CPL(NSString *key);

/// Call after the language setting changes.
FOUNDATION_EXPORT void CPReloadLocalization(void);
