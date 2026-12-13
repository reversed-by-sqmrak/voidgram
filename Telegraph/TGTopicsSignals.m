#import "TGTopicsSignals.h"

#import <objc/runtime.h>

#import "TGTelegramNetworking.h"

#import "TLRPCchannels_getForumTopics.h"
#import "TLInputChannel.h"
#import "TLmessages_ForumTopics.h"
#import "../thirdparty/SSignalKit/SSignalKit/SSignal.h"

static NSMutableSet *TGForumChannelIds(void)
{
    static NSMutableSet *channelIds = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        channelIds = [[NSMutableSet alloc] init];
    });
    return channelIds;
}

static int64_t TGForumTopicSerializedChannelId(int64_t channelId)
{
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
    return ((int64_t)offsetHigh << 32) | (int64_t)offsetLow;
}

@implementation TGTopicsSignals

+ (void)registerForumChannelId:(int32_t)channelId
{
    if (channelId != 0)
    {
        NSMutableSet *channelIds = TGForumChannelIds();
        @synchronized (channelIds)
        {
            [channelIds addObject:[NSNumber numberWithInt:channelId]];
        }
    }
}

+ (BOOL)isForumChannelId:(int32_t)channelId
{
    if (channelId == 0)
        return NO;
    
    BOOL result = NO;
    NSMutableSet *channelIds = TGForumChannelIds();
    @synchronized (channelIds)
    {
        result = [channelIds containsObject:[NSNumber numberWithInt:channelId]];
    }
    return result;
}

+ (SSignal *)topicsForChannelId:(int64_t)channelId accessHash:(int64_t)accessHash limit:(int32_t)limit
{
    return [[SSignal alloc] initWithGenerator:^id<SDisposable>(SSubscriber *subscriber)
    {
        int64_t serializedChannelId = TGForumTopicSerializedChannelId(channelId);
        
        TLRPCchannels_getForumTopics$channels_getForumTopics *rpc = [[TLRPCchannels_getForumTopics$channels_getForumTopics alloc] init];
        TLInputChannel$inputChannel *channel = [[TLInputChannel$inputChannel alloc] init];
        channel.channel_id = serializedChannelId;
        channel.access_hash = accessHash;
        rpc.channel = channel;
        rpc.limit = limit;
        rpc.offset_date = 0;
        rpc.offset_id = 0;
        rpc.offset_topic = 0;
        
        SSignal *requestSignal = [[TGTelegramNetworking instance] requestSignal:rpc];
        return [requestSignal startWithNext:^(id next)
        {
            if ([next isKindOfClass:[TLmessages_ForumTopics$messages_forumTopics class]])
                [subscriber putNext:next];
            else
                [subscriber putNext:nil];
            [subscriber putCompletion];
        } error:^(id error)
        {
            [subscriber putError:error];
        } completed:nil];
    }];
}

@end
