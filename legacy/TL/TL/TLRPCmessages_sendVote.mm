#import "TLRPCmessages_sendVote.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLMetaClassStore.h"
#import "TLInputPeer.h"

@implementation TLRPCmessages_sendVote


- (Class)responseClass
{
    return NSClassFromString(@"TLUpdates");
}

- (int32_t)TLconstructorSignature
{
    return 0;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (void)TLserialize:(NSOutputStream *)__unused os
{
}


@end

@implementation TLRPCmessages_sendVote$messages_sendVote : TLRPCmessages_sendVote


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x10ea6184;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return NSClassFromString(@"TLUpdates");
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (void)TLserialize:(NSOutputStream *)os
{
    TLMetaClassStore::serializeObject(os, self.peer, true);
    [os writeInt32:self.n_id];
    [os writeInt32:(int32_t)0x1cb5c415];
    [os writeInt32:(int32_t)self.options.count];
    for (NSData *option in self.options)
    {
        [os writeBytes:option];
    }
}


@end
