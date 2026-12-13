#import "TLRPCmessages_getReplies.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLInputPeer.h"
#import "TLMetaClassStore.h"

@implementation TLRPCmessages_getReplies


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
    return NSClassFromString(@"TLmessages_Messages");
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (void)TLserialize:(NSOutputStream *)__unused os
{
}

@end

@implementation TLRPCmessages_getReplies$messages_getReplies


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x24b581ba;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return NSClassFromString(@"TLmessages_Messages");
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (void)TLserialize:(NSOutputStream *)os
{
    TLInputPeer *peer = [self peer];
    if (peer != nil)
        TLMetaClassStore::serializeObject(os, peer, true);
    else
        NSLog(@"IOS6REPLIES serialize with nil peer!");
    
    [os writeInt32:[self msg_id]];
    [os writeInt32:[self offset]];
    [os writeInt32:[self limit]];
    [os writeInt64:[self n_hash]];
    
    NSLog(@"IOS6REPLIES serialize peer=%@ msgId=%d offset=%d limit=%d hash=%lld", NSStringFromClass([[self peer] class]), [self msg_id], [self offset], [self limit], [self n_hash]);
}

@end
