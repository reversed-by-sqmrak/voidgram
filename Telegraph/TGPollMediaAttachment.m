#import "TGPollMediaAttachment.h"

#import "TGPollAnswerModel.h"

static const int32_t TGPollMediaAttachmentType = 126060492;

NSData *TGPollReadExact(NSInputStream *is, unsigned int length)
{
    if (length == 0)
        return [NSData data];

    NSMutableData *data = [NSMutableData dataWithLength:length];
    uint8_t *bytes = (uint8_t *)data.mutableBytes;
    unsigned int read = 0;
    while (true)
    {
        NSInteger result = [is read:&bytes[read] maxLength:length - read];
        if (result <= 0)
            break;

        read += (unsigned int)result;
        if (read >= length)
            return data;
    }

    NSLog(@"IOS6POLL readExact short want=%lu got=%lu", (unsigned long)length, (unsigned long)read);
    return nil;
}

@implementation TGPollMediaAttachment


- (int)type
{
    return TGPollMediaAttachmentType;
}

- (void)serialize:(NSMutableData *)data
{
    NSLog(@"IOS6POLL serialize pollId=%lld q='%@' answers=%d", self.pollId, self.question, (int)self.answers.count);

    int64_t pollId = self.pollId;
    [data appendBytes:&pollId length:8];

    int32_t flags = self.closed;
    if (self.publicVoters)
        flags |= 2;
    if (self.multipleChoice)
        flags |= 4;
    if (self.quiz)
        flags |= 8;
    if (self.hasVoted)
        flags |= 16;
    [data appendBytes:&flags length:4];

    NSString *question = self.question != nil ? self.question : @"";
    NSData *questionData = [question dataUsingEncoding:NSUTF8StringEncoding];
    int32_t questionLength = (int32_t)questionData.length;
    [data appendBytes:&questionLength length:4];
    [data appendData:questionData];

    int32_t answersCount = (int32_t)self.answers.count;
    [data appendBytes:&answersCount length:4];

    for (TGPollAnswerModel *answer in self.answers)
    {
        int32_t answerId = answer.answerId;
        [data appendBytes:&answerId length:4];

        NSData *textData = [(answer.text != nil ? answer.text : @"") dataUsingEncoding:NSUTF8StringEncoding];
        int32_t textLength = (int32_t)textData.length;
        [data appendBytes:&textLength length:4];
        [data appendData:textData];

        int32_t optionLength = (int32_t)answer.option.length;
        [data appendBytes:&optionLength length:4];
        if (optionLength >= 1)
            [data appendData:answer.option];

        int32_t voters = answer.voters;
        [data appendBytes:&voters length:4];

        int32_t answerFlags = 0;
        if (answer.chosen)
            answerFlags |= 1;
        if (answer.correct)
            answerFlags |= 2;
        [data appendBytes:&answerFlags length:4];
    }

    int32_t totalVoters = self.totalVoters;
    [data appendBytes:&totalVoters length:4];
    int32_t chosenAnswerId = self.chosenAnswerId;
    [data appendBytes:&chosenAnswerId length:4];
    int32_t correctAnswerId = self.correctAnswerId;
    [data appendBytes:&correctAnswerId length:4];
}

- (TGMediaAttachment *)parseMediaAttachment:(NSInputStream *)is
{
    NSLog(@"IOS6POLL parseMediaAttachment enter");

    TGPollMediaAttachment *poll = [[TGPollMediaAttachment alloc] init];

    NSData *pollIdData = TGPollReadExact(is, 8);
    if (pollIdData == nil)
    {
        NSLog(@"IOS6POLL parse ABORT at pollId");
        return nil;
    }
    int64_t pollId = 0;
    [pollIdData getBytes:&pollId length:8];
    poll.pollId = pollId;

    NSData *flagsData = TGPollReadExact(is, 4);
    if (flagsData == nil)
    {
        NSLog(@"IOS6POLL parse ABORT at flags");
        return nil;
    }
    int32_t flags = 0;
    [flagsData getBytes:&flags length:4];
    poll.closed = (flags & 1) != 0;
    poll.publicVoters = (flags & 2) != 0;
    poll.multipleChoice = (flags & 4) != 0;
    poll.quiz = (flags & 8) != 0;
    poll.hasVoted = (flags & 16) != 0;

    NSData *questionLengthData = TGPollReadExact(is, 4);
    if (questionLengthData == nil)
    {
        NSLog(@"IOS6POLL parse ABORT at question len");
        return nil;
    }
    int32_t questionLength = 0;
    [questionLengthData getBytes:&questionLength length:4];
    if (questionLength < 1)
    {
        poll.question = @"";
    }
    else
    {
        NSData *questionData = TGPollReadExact(is, (unsigned int)questionLength);
        if (questionData == nil)
        {
            NSLog(@"IOS6POLL parse ABORT at question bytes");
            return nil;
        }
        poll.question = [[NSString alloc] initWithData:questionData encoding:NSUTF8StringEncoding];
    }

    NSData *answersCountData = TGPollReadExact(is, 4);
    if (answersCountData == nil)
    {
        NSLog(@"IOS6POLL parse ABORT at ans count");
        return nil;
    }
    int32_t answersCount = 0;
    [answersCountData getBytes:&answersCount length:4];
    NSMutableArray *answers = [NSMutableArray arrayWithCapacity:(NSUInteger)answersCount];
    BOOL answersFailed = NO;
    if (answersCount >= 1)
    {
        for (int32_t index = 0; index < answersCount; index++)
        {
            TGPollAnswerModel *answer = [[TGPollAnswerModel alloc] init];

            NSData *answerIdData = TGPollReadExact(is, 4);
            if (answerIdData == nil)
            {
                answersFailed = YES;
                break;
            }
            int32_t answerId = 0;
            [answerIdData getBytes:&answerId length:4];
            answer.answerId = answerId;

            NSData *textLengthData = TGPollReadExact(is, 4);
            if (textLengthData == nil)
            {
                answersFailed = YES;
                break;
            }
            int32_t textLength = 0;
            [textLengthData getBytes:&textLength length:4];
            if (textLength < 1)
            {
                answer.text = @"";
            }
            else
            {
                NSData *textData = TGPollReadExact(is, (unsigned int)textLength);
                if (textData == nil)
                {
                    answersFailed = YES;
                    break;
                }
                answer.text = [[NSString alloc] initWithData:textData encoding:NSUTF8StringEncoding];
            }

            NSData *optionLengthData = TGPollReadExact(is, 4);
            if (optionLengthData == nil)
            {
                answersFailed = YES;
                break;
            }
            int32_t optionLength = 0;
            [optionLengthData getBytes:&optionLength length:4];
            if (optionLength >= 1)
            {
                NSData *optionData = TGPollReadExact(is, (unsigned int)optionLength);
                answer.option = optionData;
            }

            NSData *votersData = TGPollReadExact(is, 4);
            if (votersData == nil)
            {
                answersFailed = YES;
                break;
            }
            int32_t voters = 0;
            [votersData getBytes:&voters length:4];
            answer.voters = voters;

            NSData *answerFlagsData = TGPollReadExact(is, 4);
            if (answerFlagsData == nil)
            {
                answersFailed = YES;
                break;
            }
            int32_t answerFlags = 0;
            [answerFlagsData getBytes:&answerFlags length:4];
            answer.chosen = (answerFlags & 1) != 0;
            answer.correct = (answerFlags & 2) != 0;

            [answers addObject:answer];
        }
    }
    if (answersFailed)
        return nil;

    poll.answers = answers;

    NSData *totalVotersData = TGPollReadExact(is, 4);
    if (totalVotersData != nil)
    {
        int32_t totalVoters = 0;
        [totalVotersData getBytes:&totalVoters length:4];
        poll.totalVoters = totalVoters;
    }

    NSData *chosenAnswerIdData = TGPollReadExact(is, 4);
    if (chosenAnswerIdData != nil)
    {
        int32_t chosenAnswerId = 0;
        [chosenAnswerIdData getBytes:&chosenAnswerId length:4];
        poll.chosenAnswerId = chosenAnswerId;
    }

    NSData *correctAnswerIdData = TGPollReadExact(is, 4);
    if (correctAnswerIdData != nil)
    {
        int32_t correctAnswerId = 0;
        [correctAnswerIdData getBytes:&correctAnswerId length:4];
        poll.correctAnswerId = correctAnswerId;
    }

    NSLog(@"IOS6POLL parseMediaAttachment OK pollId=%lld q='%@' answers=%d", poll.pollId, poll.question, (int)answers.count);

    return poll;
}

- (id)copyWithZone:(NSZone *)__unused zone
{
    TGPollMediaAttachment *copy = [[TGPollMediaAttachment alloc] init];
    copy.pollId = self.pollId;
    copy.closed = self.closed;
    copy.publicVoters = self.publicVoters;
    copy.multipleChoice = self.multipleChoice;
    copy.quiz = self.quiz;
    copy.question = self.question;
    copy.totalVoters = self.totalVoters;
    copy.chosenAnswerId = self.chosenAnswerId;
    copy.correctAnswerId = self.correctAnswerId;
    copy.hasVoted = self.hasVoted;

    NSMutableArray *answers = [[NSMutableArray alloc] initWithCapacity:self.answers.count];
    for (TGPollAnswerModel *answer in self.answers)
        [answers addObject:[answer copy]];
    copy.answers = answers;

    return copy;
}


@end
