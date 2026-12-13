#ifndef TG_TELEGRAPH_TGTOPICSSIGNALS_H
#define TG_TELEGRAPH_TGTOPICSSIGNALS_H

#import <Foundation/Foundation.h>

@class SSignal;

@interface TGTopicsSignals : NSObject

+ (void)registerForumChannelId:(int32_t)channelId;
+ (BOOL)isForumChannelId:(int32_t)channelId;
+ (SSignal *)topicsForChannelId:(int64_t)channelId accessHash:(int64_t)accessHash limit:(int32_t)limit;

@end

#endif
