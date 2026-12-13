#import "TLCodexTLPollParser.h"

#import "NSInputStream+TL.h"
#import "TLMetaClassStore.h"
#import "TLPollAnswer.h"

static const int32_t TLCodexTextWithEntitiesSignature = (int32_t)0x751f3146;
static const int32_t TLCodexPollAnswerSignature = (int32_t)0x6ca9c2e9;
static const int32_t TLCodexPollAnswerTextWithEntitiesSignature = (int32_t)0xff16e2ca;
static const int32_t TLCodexVectorSignature = (int32_t)0x1cb5c415;

id TLPollCodexReadTextWithEntities(NSInputStream *is, id<TLSerializationEnvironment> environment, __autoreleasing NSError **error)
{
    int32_t signature = [is readInt32];
    if (signature == TLCodexTextWithEntitiesSignature)
    {
        NSString *text = [is readString];

        NSError *vectorError = nil;
        TLPollCodexReadEntityVector(is, environment, &vectorError);
        if (vectorError != nil && error != NULL)
            *error = vectorError;

        return text;
    }

    NSLog(@"IOS6POLLDBG TextWithEntities UNEXPECTED sig=0x%08x (want 0x751f3146)", signature);
    if (error != NULL)
        *error = [NSError errorWithDomain:@"TL" code:-1 userInfo:nil];

    return nil;
}

NSArray *TLPollCodexReadEntityVector(NSInputStream *is, id<TLSerializationEnvironment> environment, __autoreleasing NSError **error)
{
    int32_t marker = [is readInt32];
    int32_t count = 0;
    if (marker == TLCodexVectorSignature)
    {
        count = [is readInt32];
    }
    else
    {
        count = marker;
        if ((uint32_t)marker >= 0x2711)
        {
            NSLog(@"IOS6POLLDBG entity vector bad marker=0x%08x", marker);
            if (error != NULL)
                *error = [NSError errorWithDomain:@"TL" code:-1 userInfo:nil];
            return @[];
        }
    }

    NSLog(@"IOS6POLLDBG entity vector marker=0x%08x count=%d", marker, count);

    NSMutableArray *objects = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)count];
    if (count > 0)
    {
        for (int32_t index = 0; index < count; index++)
        {
            int32_t signature = [is readInt32];
            NSError *itemError = nil;
            id object = TLMetaClassStore::constructObject(is, signature, environment, nil, &itemError);
            if (object != nil)
                [objects addObject:object];

            if (itemError != nil)
            {
                NSLog(@"IOS6POLLDBG entity vector failed idx=%d/%d sig=0x%08x err=%@", index, count, signature, itemError);
                if (error != NULL)
                    *error = itemError;
                return objects;
            }
        }
    }

    return objects;
}

@implementation TLCodexTLPollParser


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x58747131;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x58747131;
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
    TLPoll *poll = [[TLPoll alloc] init];

    NSLog(@"IOS6POLLDBG TLPollParser enter sig=0x58747131");

    poll.n_id = [is readInt64];
    int32_t flags = [is readInt32];
    poll.flags = flags;
    poll.closed = (flags & 1) != 0;
    poll.public_voters = (flags & 2) != 0;
    poll.multiple_choice = (flags & 4) != 0;
    poll.quiz = (flags & 8) != 0;

    NSError *questionError = nil;
    poll.question = TLPollCodexReadTextWithEntities(is, environment, &questionError);
    if (questionError != nil)
    {
        NSLog(@"IOS6POLLDBG TLPoll question FAILED err=%@", questionError);
        if (error != NULL)
            *error = questionError;
        return nil;
    }
    NSLog(@"IOS6POLLDBG TLPoll question='%@'", poll.question);

    int32_t marker = [is readInt32];
    int32_t answersCount = 0;
    if (marker == TLCodexVectorSignature)
    {
        answersCount = [is readInt32];
    }
    else
    {
        answersCount = marker;
        if ((uint32_t)marker >= 0x2711)
        {
            NSLog(@"IOS6POLLDBG answers bad marker=0x%08x", marker);
            if (error != NULL)
                *error = [NSError errorWithDomain:@"TL" code:-1 userInfo:nil];
            poll.answers = @[];
            return nil;
        }
    }

    NSLog(@"IOS6POLLDBG answers vector marker=0x%08x count=%d", marker, answersCount);

    NSMutableArray *answers = [[NSMutableArray alloc] initWithCapacity:(NSUInteger)answersCount];
    NSError *answersError = nil;
    if (answersCount >= 1)
    {
        for (int32_t index = 0; index < answersCount; index++)
        {
            int32_t answerSignature = [is readInt32];
            NSLog(@"IOS6POLLDBG answers[%d] sig=0x%08x", index, answerSignature);

            TLPollAnswer *answer = [[TLPollAnswer alloc] init];
            if (answerSignature == TLCodexPollAnswerTextWithEntitiesSignature)
            {
                NSError *textError = nil;
                answer.text = TLPollCodexReadTextWithEntities(is, environment, &textError);
                if (textError != nil)
                {
                    NSLog(@"IOS6POLLDBG answers[%d] TextWithEntities FAILED err=%@", index, textError);
                    answersError = textError;
                    break;
                }
                answer.option = [is readBytes];
            }
            else if (answerSignature == TLCodexPollAnswerSignature)
            {
                answer.text = [is readString];
                answer.option = [is readBytes];
            }
            else
            {
                NSLog(@"IOS6POLLDBG answers[%d] UNKNOWN sig=0x%08x", index, answerSignature);
                answersError = [NSError errorWithDomain:@"TL" code:-1 userInfo:nil];
                break;
            }

            [answers addObject:answer];
            NSLog(@"IOS6POLLDBG answers[%d] text='%@' optionLen=%d", index, answer.text, (int)answer.option.length);
        }
    }

    poll.answers = answers;
    if (answersError != nil)
    {
        NSLog(@"IOS6POLLDBG TLPoll answers FAILED err=%@", answersError);
        if (error != NULL)
            *error = answersError;
        return nil;
    }

    if (flags & 0x10)
        poll.close_period = [is readInt32];
    if (flags & 0x20)
        poll.close_date = [is readInt32];

    NSLog(@"IOS6POLLDBG TLPoll id=%lld flags=0x%08x q='%@' answers=%d", poll.n_id, flags, poll.question, (int)poll.answers.count);

    return poll;
}


@end
