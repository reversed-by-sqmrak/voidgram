#import "TLRPCmessages_getPollResults.h"

#import "../NSInputStream+TL.h"
#import "../NSOutputStream+TL.h"

#import "TLMetaClassStore.h"
#import "TLInputPeer.h"

@implementation TLRPCmessages_getPollResults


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

@implementation TLRPCmessages_getPollResults$messages_getPollResults : TLRPCmessages_getPollResults


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xeec4b2b2;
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
}


@end
