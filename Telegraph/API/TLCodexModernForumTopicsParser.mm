#import "TLCodexModernForumTopicsParser.h"

#import "../../legacy/TL/NSInputStream+TL.h"
#import "../../legacy/TL/TLMetaClassStore.h"

#import "../../legacy/TL/TL/TLmessages_ForumTopics.h"

static NSArray *CodexReadObjectVectorWithMarker(NSInputStream *is, int32_t vectorMarker, id<TLSerializationEnvironment> environment, __autoreleasing NSError **error);

static NSArray *CodexReadObjectVectorWithMarker(NSInputStream *is, int32_t vectorMarker, id<TLSerializationEnvironment> environment, __autoreleasing NSError **error)
{
    int32_t count = 0;
    if (vectorMarker == (int32_t)0x1cb5c415)
        count = [is readInt32];
    else if (vectorMarker >= 0 && vectorMarker <= 10000)
        count = vectorMarker;
    else
    {
        NSLog(@"IOS6AUTH expected vector/count, got 0x%x", vectorMarker);
        id object = TLMetaClassStore::constructObject(is, vectorMarker, environment, nil, error);
        if (error != NULL && *error != nil)
            *error = nil;
        return @[];
    }
    
    NSMutableArray *array = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)MAX(0, count)];
    for (int32_t i = 0; i < count; i++)
    {
        @autoreleasepool
        {
            NSError *itemError = nil;
            int32_t objectSignature = [is readInt32];
            id object = TLMetaClassStore::constructObject(is, objectSignature, environment, nil, &itemError);
            if (object != nil)
                [array addObject:object];
            if (itemError != nil)
            {
                NSLog(@"IOS6AUTH vector failed index=%d/%d sig=0x%08x error=%@", i, count, objectSignature, itemError);
                if (error != NULL)
                    *error = itemError;
                return array;
            }
        }
    }
    return array;
}

static NSArray *CodexReadObjectVectorOrSingle(NSInputStream *is, id<TLSerializationEnvironment> environment, __autoreleasing NSError **error)
{
    int32_t vectorMarker = [is readInt32];
    if (vectorMarker == (int32_t)0x1cb5c415 || (vectorMarker >= 0 && vectorMarker <= 10000))
        return CodexReadObjectVectorWithMarker(is, vectorMarker, environment, error);
    
    id object = TLMetaClassStore::constructObject(is, vectorMarker, environment, nil, error);
    if (object != nil)
        return @[ object ];
    return @[];
}

@implementation TLCodexModernForumTopicsParser


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x367617d3;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x367617d3;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::shared_ptr<TLMetaObject>)__unused metaObject
{
    return nil;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(__autoreleasing NSError **)error
{
    TLmessages_ForumTopics$messages_forumTopics *result = [[TLmessages_ForumTopics$messages_forumTopics alloc] init];
    result.flags = [is readInt32];
    result.count = [is readInt32];
    NSLog(@"IOS6TOPIC forumTopics enter flags=0x%08x count=%d", result.flags, result.count);
    
    result.topics = CodexReadObjectVectorOrSingle(is, environment, error);
    if (error != NULL)
        *error = nil;
    NSLog(@"IOS6TOPIC forumTopics topics=%d", (int)result.topics.count);
    
    result.messages = CodexReadObjectVectorOrSingle(is, environment, error);
    if (error != NULL)
        *error = nil;
    NSLog(@"IOS6TOPIC forumTopics messages=%d", (int)result.messages.count);
    
    result.chats = CodexReadObjectVectorOrSingle(is, environment, error);
    if (error != NULL)
        *error = nil;
    NSLog(@"IOS6TOPIC forumTopics chats=%d", (int)result.chats.count);
    
    result.users = CodexReadObjectVectorOrSingle(is, environment, error);
    if (error != NULL)
        *error = nil;
    NSLog(@"IOS6TOPIC forumTopics users=%d", (int)result.users.count);
    
    result.pts = [is readInt32];
    NSLog(@"IOS6TOPIC forumTopics ok pts=%d", result.pts);
    
    return result;
}

@end
