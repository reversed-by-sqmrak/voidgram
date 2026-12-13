#import "TGPollAnswerModel.h"

@implementation TGPollAnswerModel


- (id)copyWithZone:(NSZone *)__unused zone
{
    TGPollAnswerModel *copy = [[TGPollAnswerModel alloc] init];
    copy.answerId = self.answerId;
    copy.text = self.text;
    copy.option = self.option;
    copy.voters = self.voters;
    copy.chosen = self.chosen;
    copy.correct = self.correct;
    return copy;
}


@end
