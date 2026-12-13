#import "TGIOS6ReadDiscussionRpc.h"

#import "../legacy/TL/NSInputStream+TL.h"
#import "../legacy/TL/NSOutputStream+TL.h"
#import "../legacy/TL/TLMetaClassStore.h"

#import "../legacy/TL/TL/TLInputPeer.h"

@implementation TGIOS6ReadDiscussionRpc


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xf731a9f4;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return [NSNumber class];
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
    [os writeInt32:self.readMaxId];
}

@end
