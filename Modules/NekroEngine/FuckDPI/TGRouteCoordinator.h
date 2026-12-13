#import <Foundation/Foundation.h>

typedef enum
{
    TGRouteStateDisabled,
    TGRouteStateSearching,
    TGRouteStateConnecting,
    TGRouteStateConnected,
    TGRouteStateFailed
} TGRouteState;

// Posted on the main thread when the background supervisor changes the route
// state on its own, so a settings screen that is already open follows along.
// userInfo: @"state" (NSNumber TGRouteState), @"message" (NSString).
FOUNDATION_EXPORT NSString *const TGRouteStateChangedNotification;

@interface TGRouteCoordinator : NSObject

@property (nonatomic, copy) void (^stateChanged)(TGRouteState state, NSString *message);

// FuckDPI is jailbreak-only: there is no userspace fallback any more, so the UI
// gates on this. The helper itself ships in the app bundle — what can be missing
// is not the helper but its setuid bit, i.e. the jailbreak.
+ (BOOL)isSupported;
// Why not, in the user's language. nil when supported.
+ (NSString *)unsupportedReason;

+ (BOOL)canBeOffered;

+ (void)checkAndAutoStart;
+ (void)stopForBackground;

// The remembered route is a (profile index, endpoint) pair, so anything that
// changes the profile list — adding a generated one, deleting any — invalidates
// it. Call this from there; a stale index points at the wrong profile.
+ (void)forgetRememberedRoute;
- (void)refreshState;
- (void)enable;
- (void)disable;

@end
