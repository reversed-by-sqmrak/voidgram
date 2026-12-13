// -[NSArray firstObject] is not part of the iOS 6 runtime, and Telegraph calls it
// from dozens of files. This backport used to sit at the top of
// TGFuckDPILocalServer.m; it has nothing to do with the SOCKS5 server and stays
// behind now that the userspace path is gone. Removing it makes the app crash
// with an unrecognized selector far away from here.

#import <Foundation/Foundation.h>

@implementation NSArray (LegacyGramiOS6FirstObject)
- (id)firstObject {
    return self.count > 0 ? [self objectAtIndex:0] : nil;
}
@end
