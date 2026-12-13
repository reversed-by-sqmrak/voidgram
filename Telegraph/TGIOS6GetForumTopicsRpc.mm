#import "TGIOS6GetForumTopicsRpc.h"

#import "../legacy/TL/NSInputStream+TL.h"
#import "../legacy/TL/NSOutputStream+TL.h"
#import "../legacy/TL/TLMetaClassStore.h"

#import "../legacy/TL/TL/TLInputPeer.h"
#import "../legacy/TL/TL/TLmessages_Messages.h"

@implementation TGIOS6GetForumTopicsRpc


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x3ba47bff;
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
    [os writeInt32:self.flags];
    TLMetaClassStore::serializeObject(os, self.peer, true);
    if ((self.flags & 1) != 0)
    {
        NSString *query = self.query;
        [os writeString:(query != nil ? query : @"")];
    }
    [os writeInt32:self.offsetDate];
    [os writeInt32:self.offsetId];
    [os writeInt32:self.offsetTopic];
    [os writeInt32:self.limit];
}

@end
