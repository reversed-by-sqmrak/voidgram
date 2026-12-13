#import "TGFileReferenceManager.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMediaOriginInfo.h"
#import "../thirdparty/SSignalKit/SSignalKit/SMulticastSignalManager.h"
#import "TGDownloadMessagesSignal.h"

@interface TGFileReferenceManager ()
{
    SMulticastSignalManager *_signalManager;
}
@end

@implementation TGFileReferenceManager

- (instancetype)init {
    self = [super init];
    if (self != nil) {
        _signalManager = [[SMulticastSignalManager alloc] init];
    }
    return self;
}

// Coalesces the refreshes that are in flight for the same media, and nothing
// more.
//
// This used to keep an SVariable per origin key forever. SVariable replays its
// last value to every new subscriber, so the *second* time a file reference
// expired — which is the normal case, they expire again after a while — the
// download actor got the stale info back in about two milliseconds, retried
// with the same dead reference and gave up. The photo then stayed black for the
// rest of the app's life, and a refresh that had come back empty once was
// cached as empty forever.
//
// SMulticastSignalManager drops the key when the underlying signal finishes, so
// concurrent requests still share one round trip and a later expiry asks the
// server again. Errors reach the subscriber too, instead of leaving it waiting
// for a value that will never arrive.
- (SSignal *)updatedOriginInfo:(TGMediaOriginInfo *)originInfo
{
    if (originInfo == nil)
        return [SSignal fail:nil];

    NSString *key = originInfo.key;
    if (key == nil)
        return [[TGDownloadMessagesSignal remoteOriginInfo:originInfo] take:1];

    return [_signalManager multicastedSignalForKey:key producer:^SSignal *
    {
        return [[TGDownloadMessagesSignal remoteOriginInfo:originInfo] take:1];
    }];
}

@end
