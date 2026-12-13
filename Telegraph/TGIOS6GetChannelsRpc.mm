#import "TGIOS6GetChannelsRpc.h"

#import "../legacy/TL/NSInputStream+TL.h"
#import "../legacy/TL/NSOutputStream+TL.h"
#import "../legacy/TL/TLMetaClassStore.h"

#import "../legacy/TL/TL/TLmessages_Chats.h"

@implementation TGIOS6GetChannelsRpc


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x0a7f6bbb;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return [TLmessages_Chats class];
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
    [os writeInt32:(int32_t)0x1cb5c415];
    [os writeInt32:(int32_t)[self.channels count]];
    for (id channel in self.channels)
        TLMetaClassStore::serializeObject(os, channel, true);
}

@end
