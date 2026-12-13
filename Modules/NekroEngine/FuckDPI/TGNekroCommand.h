// Spawning the NekroWARP helper.
//
// The helper ships inside the app bundle as FuckDPID — LegacyGram does not
// require the separate NekroWARP package to be installed. What it does require
// is a jailbreak, because the helper has to be setuid root to open a utun: it
// calls setuid(0), which does nothing without that bit. /private/var carries no
// nosuid flag, so a setuid binary inside the app bundle works; the bit is set by
// the package's postinst, which runs as root.

#import <Foundation/Foundation.h>

typedef enum
{
    TGNekroReady,          // bundled (or system) helper present and setuid root
    TGNekroMissing,        // no helper at all
    TGNekroNotPrivileged,  // helper present but not setuid root — it cannot open a utun
    TGNekroUnsupportedOS
} TGNekroAvailability;

#define TGNekroExitUnsupportedOS 99

@interface TGNekroCommand : NSObject

+ (NSString *)enginePath;
+ (TGNekroAvailability)availability;
+ (BOOL)isAvailable;   // convenience: availability == TGNekroReady

+ (BOOL)isOSSupported;
+ (NSString *)osVersionDescription;

+ (BOOL)unsupportedOSOverrideEnabled;
+ (void)setUnsupportedOSOverrideEnabled:(BOOL)enabled;

// Both block the calling thread until the helper exits. Never call from the
// main thread: bringing a tunnel up takes seconds.
+ (int)run:(NSArray *)arguments;
// As above, plus whatever the helper wrote to stdout (nil if nothing).
+ (int)run:(NSArray *)arguments output:(NSString **)output;

@end
