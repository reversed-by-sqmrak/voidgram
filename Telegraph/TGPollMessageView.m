#import "TGPollMessageView.h"

#import "TGPollAnswerModel.h"
#import "TGPollMediaAttachment.h"

static const CGFloat TGPollMessageViewQuestionFontSize = 15.0f;
static const CGFloat TGPollMessageViewFooterFontSize = 12.0f;
static const CGFloat TGPollMessageViewAnswerHeight = 40.0f;
static const CGFloat TGPollMessageViewAnswerSpacing = 44.0f;
static const CGFloat TGPollMessageViewFooterHeight = 16.0f;

@implementation TGPollMessageView
{
    TGPollMediaAttachment *_poll;
    NSMutableArray *_buttons;
    UILabel *_questionLabel;
    UILabel *_footerLabel;
}

- (instancetype)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil)
    {
        self.backgroundColor = [UIColor clearColor];

        _buttons = [NSMutableArray array];

        _questionLabel = [[UILabel alloc] init];
        _questionLabel.font = [UIFont boldSystemFontOfSize:TGPollMessageViewQuestionFontSize];
        _questionLabel.numberOfLines = 0;
        _questionLabel.backgroundColor = [UIColor clearColor];
        [self addSubview:_questionLabel];

        _footerLabel = [[UILabel alloc] init];
        _footerLabel.font = [UIFont systemFontOfSize:TGPollMessageViewFooterFontSize];
        _footerLabel.textColor = [UIColor grayColor];
        _footerLabel.backgroundColor = [UIColor clearColor];
        [self addSubview:_footerLabel];
    }
    return self;
}

- (void)configureWithPoll:(TGPollMediaAttachment *)poll maxWidth:(CGFloat)maxWidth
{
    _poll = poll;

    for (UIButton *button in _buttons)
        [button removeFromSuperview];
    [_buttons removeAllObjects];

    _questionLabel.text = poll.question;
    CGSize questionSize = [poll.question sizeWithFont:_questionLabel.font constrainedToSize:CGSizeMake(maxWidth, FLT_MAX) lineBreakMode:NSLineBreakByWordWrapping];
    _questionLabel.frame = CGRectMake(0.0f, 0.0f, maxWidth, questionSize.height);

    CGFloat originY = questionSize.height + 10.0f;

    BOOL showsResults = poll.closed || poll.hasVoted || poll.publicVoters;

    for (TGPollAnswerModel *answer in poll.answers)
    {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.frame = CGRectMake(0.0f, originY, maxWidth, TGPollMessageViewAnswerHeight);
        button.tag = answer.answerId;
        button.layer.cornerRadius = 6.0f;
        button.layer.borderWidth = 1.0f;
        button.layer.borderColor = [UIColor colorWithWhite:0.0f alpha:0.15f].CGColor;

        if (answer.chosen || (poll.quiz && poll.closed && answer.correct))
            button.backgroundColor = [UIColor colorWithRed:0.8f green:0.94f blue:0.65f alpha:1.0f];
        else
            button.backgroundColor = [UIColor colorWithWhite:0.97f alpha:1.0f];

        NSString *title = nil;
        if (showsResults)
        {
            int percent = 0;
            if (poll.totalVoters >= 1)
                percent = (int)((double)answer.voters * 100.0 / (double)poll.totalVoters);
            title = [NSString stringWithFormat:@"%@ — %d%%", answer.text, percent];
        }
        else
        {
            title = answer.text;
        }

        [button setTitle:title forState:UIControlStateNormal];
        [button setTitleColor:[UIColor blackColor] forState:UIControlStateNormal];
        button.titleLabel.font = [UIFont systemFontOfSize:13.0f];
        button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        button.contentEdgeInsets = UIEdgeInsetsZero;
        button.enabled = !poll.closed && !poll.hasVoted;
        [button addTarget:self action:@selector(tap:) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:button];
        [_buttons addObject:button];

        originY += TGPollMessageViewAnswerSpacing;
    }

    if (poll.closed)
        _footerLabel.text = [NSString stringWithFormat:@"Опрос завершён · %d голосов", poll.totalVoters];
    else if (poll.quiz)
        _footerLabel.text = [NSString stringWithFormat:@"Викторина · %d голосов", poll.totalVoters];
    else
        _footerLabel.text = [NSString stringWithFormat:@"%d голосов", poll.totalVoters];

    _footerLabel.frame = CGRectMake(0.0f, originY + 4.0f, maxWidth, TGPollMessageViewFooterHeight);
}

- (void)tap:(id)sender
{
    UIButton *button = (UIButton *)sender;
    if (_poll != nil && !_poll.closed && !_poll.hasVoted)
    {
        id<TGPollMessageViewDelegate> delegate = self.delegate;
        if ([delegate respondsToSelector:@selector(pollViewDidRequestVote:answerIndex:)])
            [delegate pollViewDidRequestVote:_poll answerIndex:button.tag];
    }
}

+ (CGFloat)heightForPoll:(TGPollMediaAttachment *)poll maxWidth:(CGFloat)maxWidth
{
    CGSize questionSize = [poll.question sizeWithFont:[UIFont boldSystemFontOfSize:TGPollMessageViewQuestionFontSize] constrainedToSize:CGSizeMake(maxWidth, FLT_MAX) lineBreakMode:NSLineBreakByWordWrapping];
    NSUInteger answersCount = poll.answers.count;
    return questionSize.height + 10.0f + answersCount * TGPollMessageViewAnswerSpacing + 24.0f;
}


@end
