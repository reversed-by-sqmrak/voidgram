#import "TLCodexTLPollAnswerParser.h"

#import "NSInputStream+TL.h"
#import "TLCodexTLPollParser.h"

@implementation TLCodexTLPollAnswerParser


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x6ca9c2e9;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x6ca9c2e9;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::shared_ptr<TLMetaObject>)__unused metaObject
{
    return nil;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)__unused context error:(NSError *__autoreleasing *)error
{
    TLPollAnswer *answer = [[TLPollAnswer alloc] init];

    if (signature != (int32_t)0xff16e2ca)
    {
        answer.text = [is readString];
    }
    else
    {
        answer.text = TLPollCodexReadTextWithEntities(is, environment, error);
        if (error != NULL && *error != nil)
            return nil;
    }

    answer.option = [is readBytes];

    return answer;
}


@end
