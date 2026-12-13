// The WARP/AmneziaWG profile list FuckDPI picks routes from.
//
// This used to live inside TGWarpTunnel, which went away with the userspace
// path. Two things changed with the move: profiles generated on the device are
// kept in Documents/Profiles and are writable, and any profile — bundled ones
// included — can be taken out of the list.

#import <Foundation/Foundation.h>

// Keys in each entry of +orderedProfiles.
FOUNDATION_EXPORT NSString *const TGWarpProfileName;       // file name, e.g. WARP_STR1606.conf
FOUNDATION_EXPORT NSString *const TGWarpProfileConf;       // full .conf text
FOUNDATION_EXPORT NSString *const TGWarpProfileGenerated;  // NSNumber BOOL: written by us

@interface TGWarpProfileStore : NSObject

// Ordered and deduplicated by name; hidden profiles are already filtered out.
// The daemon parses the same conf text, so this order is the route order.
+ (NSArray *)orderedProfiles;
+ (NSArray *)availableProfileNames;

// Where generated profiles live. Created on demand.
+ (NSString *)generatedProfilesDirectory;

// Writes a generated profile and returns its file name, or nil on failure.
+ (NSString *)writeGeneratedProfile:(NSString *)conf;

// Generated profiles are deleted from disk; bundled ones cannot be, so their
// names go on a hidden list instead. Both disappear from the list either way.
+ (BOOL)deleteProfileNamed:(NSString *)name;
+ (BOOL)hasHiddenProfiles;
+ (void)restoreHiddenProfiles;

@end
