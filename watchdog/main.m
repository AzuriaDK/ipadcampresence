// CamPresence Watchdog
// A tiny LaunchDaemon that (re)launches the CamPresence app whenever it is not
// running - after a crash, after it was killed by iOS, or after a reboot /
// re-jailbreak. It respects the "Restart app automatically" switch in the
// app's settings by reading the app's preferences plist.

#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <string.h>
#include <unistd.h>

extern int proc_listallpids(void *buffer, int buffersize);
extern int proc_name(int pid, void *buffer, uint32_t buffersize);

static NSString *const kBundleID = @"dk.azuria.campresence";
static const char *kProcessName = "CamPresence";
static const unsigned kInitialDelay = 45;  // let SpringBoard settle after boot
static const unsigned kInterval = 20;

typedef int (*SBSLaunchFn)(CFStringRef identifier, Boolean suspended);

@interface LSApplicationWorkspace : NSObject
+ (instancetype)defaultWorkspace;
- (BOOL)openApplicationWithBundleID:(NSString *)bundleID;
@end

static BOOL AppIsRunning(void) {
    int count = proc_listallpids(NULL, 0);
    if (count <= 0) return NO;
    int cap = count + 64;
    pid_t *pids = calloc(cap, sizeof(pid_t));
    if (!pids) return NO;
    count = proc_listallpids(pids, cap * (int)sizeof(pid_t));
    BOOL found = NO;
    char name[256];
    for (int i = 0; i < count && !found; i++) {
        if (pids[i] <= 0) continue;
        memset(name, 0, sizeof(name));
        if (proc_name(pids[i], name, sizeof(name)) > 0 && strcmp(name, kProcessName) == 0) found = YES;
    }
    free(pids);
    return found;
}

static NSString *gPrefsPath;

static NSString *FindPrefsPath(void) {
    if (gPrefsPath && [[NSFileManager defaultManager] fileExistsAtPath:gPrefsPath]) return gPrefsPath;
    gPrefsPath = nil;
    NSString *root = @"/var/mobile/Containers/Data/Application";
    for (NSString *uuid in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:root error:nil]) {
        NSString *dir = [root stringByAppendingPathComponent:uuid];
        NSDictionary *meta = [NSDictionary dictionaryWithContentsOfFile:
                              [dir stringByAppendingPathComponent:@".com.apple.mobile_container_manager.metadata.plist"]];
        if ([meta[@"MCMMetadataIdentifier"] isEqualToString:kBundleID]) {
            gPrefsPath = [dir stringByAppendingPathComponent:@"Library/Preferences/dk.azuria.campresence.plist"];
            break;
        }
    }
    return gPrefsPath;
}

static BOOL WatchdogEnabled(void) {
    NSString *path = FindPrefsPath();
    if (!path) return YES; // app never configured yet -> default on
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:path];
    id v = prefs[@"watchdogEnabled"];
    return v ? [v boolValue] : YES;
}

static BOOL LaunchApp(void) {
    static SBSLaunchFn launch;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        void *h = dlopen("/System/Library/PrivateFrameworks/SpringBoardServices.framework/SpringBoardServices", RTLD_LAZY);
        if (h) launch = (SBSLaunchFn)dlsym(h, "SBSLaunchApplicationWithIdentifier");
    });
    if (launch) {
        int err = launch((__bridge CFStringRef)kBundleID, false);
        if (err == 0) return YES;
        NSLog(@"[CamPresenceWatchdog] SBSLaunchApplicationWithIdentifier failed: %d", err);
    }
    Class ws = NSClassFromString(@"LSApplicationWorkspace");
    if (ws && [[ws defaultWorkspace] openApplicationWithBundleID:kBundleID]) return YES;
    return NO;
}

int main(int argc, char *argv[]) {
    @autoreleasepool {
        BOOL once = argc > 1 && strcmp(argv[1], "--once") == 0;
        NSLog(@"[CamPresenceWatchdog] started");
        if (!once) sleep(kInitialDelay);
        unsigned failures = 0;
        while (1) {
            @autoreleasepool {
                if (WatchdogEnabled() && !AppIsRunning()) {
                    NSLog(@"[CamPresenceWatchdog] CamPresence is not running - launching");
                    if (LaunchApp()) failures = 0;
                    else failures++;
                }
            }
            if (once) break;
            // Back off a little if launching keeps failing (e.g. device locked).
            sleep(kInterval * (failures > 5 ? 3 : 1));
        }
    }
    return 0;
}
