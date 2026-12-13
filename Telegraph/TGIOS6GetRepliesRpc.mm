#import "TGIOS6GetRepliesRpc.h"

#import "../legacy/TL/NSInputStream+TL.h"
#import "../legacy/TL/NSOutputStream+TL.h"
#import "../legacy/TL/TLMetaClassStore.h"

#import "../legacy/TL/TL/TLInputPeer.h"
#import "../legacy/TL/TL/TLmessages_Messages.h"

@implementation TGIOS6GetRepliesRpc


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x22ddd30c;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return [TLmessages_Messages class];
}

- (int)impliedResponseSignature
{
    return 0;
}

- (int)layerVersion
{
    return 181;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::shared_ptr<TLMetaObject>)__unused metaObject
{
    return nil;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (void)TLserialize:(NSOutputStream *)os
{
    TLMetaClassStore::serializeObject(os, self.peer, true);
    [os writeInt32:self.messageId];
    [os writeInt32:self.offsetId];
    [os writeInt32:self.offsetDate];
    [os writeInt32:self.addOffset];
    [os writeInt32:self.limit];
    [os writeInt32:self.maxId];
    [os writeInt32:self.minId];
    [os writeInt64:self.hashValue];
}

@end
