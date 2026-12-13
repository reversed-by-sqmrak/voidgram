#import "TLRPCchannels_getForumTopics.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputChannel.h"
#import "TLMetaClassStore.h"

@implementation TLRPCchannels_getForumTopics


- (int32_t)TLconstructorSignature
{
    return 0;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return NSClassFromString(@"TLmessages_ForumTopics");
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (void)TLserialize:(NSOutputStream *)__unused os
{
}

@end

@implementation TLRPCchannels_getForumTopics$channels_getForumTopics


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x0de560d1;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return NSClassFromString(@"TLmessages_ForumTopics");
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (void)TLserialize:(NSOutputStream *)os
{
    [os writeInt32:0];
    
    TLInputChannel *channel = [self channel];
    if ([channel isKindOfClass:[TLInputChannel class]] && [channel respondsToSelector:NSSelectorFromString(@"channel_id")])
    {
        int64_t channelId = [[channel valueForKey:@"channel_id"] longLongValue];
        int64_t accessHash = 0;
        if ([channel respondsToSelector:NSSelectorFromString(@"access_hash")])
            accessHash = [[channel valueForKey:@"access_hash"] longLongValue];
        
        int64_t sign = channelId >> 63;
        uint32_t low = (uint32_t)((channelId + sign) ^ sign);
        int32_t high = (int32_t)(((channelId + (sign | (sign << 32))) >> 32) ^ sign);
        bool needsOffset = false;
        if (high > 232)
            needsOffset = true;
        if (high == 232)
            needsOffset = low > 0xd4a50fff;
        uint32_t offsetLow = low + 727379968;
        int32_t offsetHigh = high - ((offsetLow < low ? 1 : 0) + 232);
        if (!needsOffset)
        {
            offsetHigh = high;
            offsetLow = low;
        }
        int64_t serializedId = ((int64_t)offsetHigh << 32) | (int64_t)offsetLow;
        NSLog(@"IOS6TOPIC serialize inputChannel rawId=%lld accessHash=%lld", serializedId, accessHash);
        [os writeInt32:(int32_t)0xf35aec28];
        [os writeInt64:serializedId];
        [os writeInt64:accessHash];
    }
    else
    {
        NSLog(@"IOS6TOPIC serialize inputChannel fallback class=%@", NSStringFromClass([channel class]));
        TLMetaClassStore::serializeObject(os, channel, true);
    }
    
    [os writeInt32:[self offset_date]];
    [os writeInt32:[self offset_id]];
    [os writeInt32:[self offset_topic]];
    [os writeInt32:[self limit]];
}

@end
