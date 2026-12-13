#import "TGIOS6GetCustomEmojiDocumentsRpc.h"

#import "../legacy/TL/NSInputStream+TL.h"
#import "../legacy/TL/NSOutputStream+TL.h"
#import "../legacy/TL/TLMetaClassStore.h"

#import "../legacy/TL/TL/TLDocument.h"

@implementation TGIOS6GetCustomEmojiDocumentsRpc


- (int32_t)TLconstructorSignature
{
    return (int32_t)0xd9ab0f54;
}

- (int32_t)TLconstructorName
{
    return -1;
}

- (Class)responseClass
{
    return [TLDocument class];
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
    [os writeInt32:(int32_t)[self.documentIds count]];
    for (NSNumber *documentId in self.documentIds)
        [os writeInt64:[documentId longLongValue]];
}

@end
