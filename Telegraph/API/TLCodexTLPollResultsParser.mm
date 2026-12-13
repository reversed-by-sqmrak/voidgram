#import "TLCodexTLPollResultsParser.h"

#import "NSInputStream+TL.h"
#import "TLMetaClassStore.h"
#import "TLCodexTLPollParser.h"

static const int32_t TLCodexResultsVectorSignature = (int32_t)0x1cb5c415;

@implementation TLCodexTLPollResultsParser


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x7adf2420;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x7adf2420;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::shared_ptr<TLMetaObject>)__unused metaObject
{
    return nil;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError *__autoreleasing *)error
{
    TLPollResults *results = [[TLPollResults alloc] init];

    NSLog(@"IOS6POLLDBG TLPollResultsParser enter sig=0x7adf2420");

    int32_t flags = [is readInt32];
    results.flags = flags;
    results.min = (flags & 1) != 0;

    if ((flags & 4) == 0)
    {
        results.results = @[];
    }
    else
    {
        int32_t marker = [is readInt32];
        int32_t count = 0;
        NSError *vectorError = nil;
        NSMutableArray *objects = nil;

        if (marker == TLCodexResultsVectorSignature)
        {
            count = [is readInt32];
        }
        else
        {
            count = marker;
            if ((uint32_t)marker >= 0x2711)
            {
                NSLog(@"IOS6POLLDBG object vector bad marker=0x%08x", marker);
                vectorError = [NSError errorWithDomain:@"TL" code:-1 userInfo:nil];
            }
        }

        if (vectorError == nil)
        {
            NSLog(@"IOS6POLLDBG object vector marker=0x%08x count=%d", marker, count);

            objects = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];
            for (int32_t index = 0; index < count; index++)
            {
                int32_t itemSignature = [is readInt32];
                NSError *itemError = nil;
                id object = TLMetaClassStore::constructObject(is, itemSignature, environment, nil, &itemError);
                if (object != nil)
                    [objects addObject:object];

                if (itemError != nil)
                {
                    NSLog(@"IOS6POLLDBG object vector failed idx=%d/%d sig=0x%08x err=%@", index, count, itemSignature, itemError);
                    vectorError = itemError;
                    break;
                }
            }
        }

        results.results = objects != nil ? objects : @[];
        if (vectorError != nil)
        {
            NSLog(@"IOS6POLLDBG TLPollResults results vector FAILED err=%@", vectorError);
            if (error != NULL)
                *error = vectorError;
            return nil;
        }
    }

    if ((flags & 8) != 0)
        results.total_voters = [is readInt32];

    if ((flags & 0x10) != 0)
    {
        int32_t count = [is readInt32];
        if (count == TLCodexResultsVectorSignature)
            count = [is readInt32];
        if ((uint32_t)count > 0x2710)
            count = 0;

        NSMutableArray *recentVoters = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];
        for (int32_t index = 0; index < count; index++)
            [recentVoters addObject:@([is readInt32])];
        results.recent_voters = recentVoters;
    }

    if ((flags & 0x20) != 0)
        results.solution = [is readString];

    if ((flags & 0x40) != 0)
    {
        NSError *entitiesError = nil;
        NSArray *entities = TLPollCodexReadEntityVector(is, environment, &entitiesError);
        results.solution_entities = entities;
        if (entitiesError != nil)
            NSLog(@"IOS6POLLDBG TLPollResults solution_entities FAILED err=%@", entitiesError);
    }

    NSLog(@"IOS6POLLDBG TLPollResults flags=0x%08x results=%d total=%d", flags, (int)results.results.count, results.total_voters);

    return results;
}


@end
