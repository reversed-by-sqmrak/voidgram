#import "TLCodexTLPollAnswerVotersParser.h"

#import "NSInputStream+TL.h"

@implementation TLCodexTLPollAnswerVotersParser


- (int32_t)TLconstructorSignature
{
    return (int32_t)0x3b6ddad2;
}

- (int32_t)TLconstructorName
{
    return (int32_t)0x3b6ddad2;
}

- (id<TLObject>)TLbuildFromMetaObject:(std::shared_ptr<TLMetaObject>)__unused metaObject
{
    return nil;
}

- (void)TLfillFieldsWithValues:(std::map<int32_t, TLConstructedValue> *)__unused values
{
}

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)__unused signature environment:(id<TLSerializationEnvironment>)__unused environment context:(TLSerializationContext *)__unused context error:(NSError *__autoreleasing *)__unused error
{
    TLPollAnswerVoters *voters = [[TLPollAnswerVoters alloc] init];

    NSLog(@"IOS6POLLDBG PollAnswerVoters sig=0x3b6ddad2");

    int32_t flags = [is readInt32];
    voters.flags = flags;
    voters.chosen = (flags & 1) != 0;
    voters.correct = (flags & 2) != 0;
    voters.option = [is readBytes];
    voters.voters = [is readInt32];

    return voters;
}


@end
