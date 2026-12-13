#import "TGPollMediaView.h"

#import "TGPollAnswerModel.h"
#import "TGPollMediaAttachment.h"

static const CGFloat TGPollMediaViewQuestionFontSize = 15.0f;
static const CGFloat TGPollMediaViewAnswerFontSize = 14.0f;
static const CGFloat TGPollMediaViewFooterFontSize = 12.0f;
static const CGFloat TGPollMediaViewHorizontalInset = 10.0f;
static const CGFloat TGPollMediaViewAnswerHeight = 38.0f;
static const CGFloat TGPollMediaViewAnswerSpacing = 6.0f;
static const CGFloat TGPollMediaViewMinimumFooterHeight = 14.0f;
static const CGFloat TGPollMediaViewMinimumHeight = 88.0f;

@implementation TGPollMediaView


- (instancetype)initWithPoll:(TGPollMediaAttachment *)poll width:(CGFloat)width
{
    CGFloat height = [TGPollMediaView heightForPoll:poll width:width];
    self = [super initWithFrame:CGRectMake(0.0f, 0.0f, width, height)];
    if (self != nil)
    {
        self.layer.cornerRadius = 14.0f;
        self.layer.masksToBounds = YES;
        self.userInteractionEnabled = YES;

        _answerButtons = [[NSMutableArray alloc] init];
        _answerLabels = [[NSMutableArray alloc] init];

        [self buildSubviewsForPoll:poll];
        [self applyBackground];
        [self updateWithPoll:poll];
    }
    return self;
}

- (void)setOutgoing:(char)outgoing
{
    if (_outgoing != outgoing)
    {
        _outgoing = outgoing;
        [self applyBackground];
        [self updateWithPoll:_poll];
    }
}

- (void)applyBackground
{
    UIColor *color = _outgoing ? [UIColor colorWithRed:0.3f green:0.6f blue:0.9f alpha:1.0f] : [UIColor colorWithWhite:0.92f alpha:1.0f];
    [self setBackgroundColor:color];
}

- (void)buildSubviewsForPoll:(TGPollMediaAttachment *)poll
{
    _questionLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _questionLabel.font = [UIFont boldSystemFontOfSize:TGPollMediaViewQuestionFontSize];
    _questionLabel.numberOfLines = 0;
    _questionLabel.backgroundColor = [UIColor clearColor];
    _questionLabel.userInteractionEnabled = NO;
    [self addSubview:_questionLabel];

    NSUInteger answersCount = poll.answers.count;
    for (NSUInteger index = 0; index < answersCount; index++)
    {
        UIView *row = [[UIView alloc] initWithFrame:CGRectZero];
        row.layer.cornerRadius = 8.0f;
        row.layer.borderWidth = 1.0f;
        row.userInteractionEnabled = NO;
        [self addSubview:row];

        UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
        label.font = [UIFont systemFontOfSize:TGPollMediaViewAnswerFontSize];
        label.numberOfLines = 1;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        label.backgroundColor = [UIColor clearColor];
        [row addSubview:label];

        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = (NSInteger)index;
        button.backgroundColor = [UIColor clearColor];
        [button addTarget:self action:@selector(answerTapped:) forControlEvents:UIControlEventTouchUpInside];
        [row addSubview:button];

        [_answerButtons addObject:button];
        [_answerLabels addObject:label];
        row.tag = (NSInteger)index + 1000;
    }

    _footerLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    _footerLabel.font = [UIFont systemFontOfSize:TGPollMediaViewFooterFontSize];
    _footerLabel.numberOfLines = 0;
    _footerLabel.backgroundColor = [UIColor clearColor];
    _footerLabel.userInteractionEnabled = NO;
    [self addSubview:_footerLabel];
}

- (UIView *)rowViewForIndex:(NSUInteger)index
{
    return [self viewWithTag:(NSInteger)index + 1000];
}

- (void)setPollWidth:(CGFloat)width
{
    CGRect frame = self.frame;
    frame.size.width = width;
    frame.size.height = [TGPollMediaView heightForPoll:_poll width:width];
    self.frame = frame;
    [self setNeedsLayout];
}

- (void)updateWithPoll:(TGPollMediaAttachment *)poll
{
    self.poll = poll;

    UIColor *primaryTextColor = nil;
    UIColor *secondaryTextColor = nil;
    if (_outgoing)
    {
        primaryTextColor = [UIColor whiteColor];
        secondaryTextColor = [UIColor colorWithWhite:1.0f alpha:0.75f];
    }
    else
    {
        primaryTextColor = [UIColor blackColor];
        secondaryTextColor = [UIColor colorWithWhite:0.42f alpha:1.0f];
    }

    _questionLabel.text = poll.question;
    _questionLabel.textColor = primaryTextColor;
    _footerLabel.textColor = secondaryTextColor;

    BOOL interactionEnabled = !poll.closed && !poll.hasVoted;

    int32_t totalVoters = poll.totalVoters;
    if (totalVoters == 0)
    {
        for (TGPollAnswerModel *answer in poll.answers)
            totalVoters += answer.voters;
    }

    NSLog(@"IOS6POLLUI >>> update q='%@' hasVoted=%d closed=%d total=%d effective=%d", poll.question, (int)poll.hasVoted, (int)poll.closed, (int)poll.totalVoters, (int)totalVoters);

    if (_answerLabels.count != 0)
    {
        for (NSUInteger index = 0; index < _answerLabels.count; index++)
        {
            UILabel *label = [_answerLabels objectAtIndexedSubscript:index];
            UIButton *button = [_answerButtons objectAtIndexedSubscript:index];
            UIView *row = [self rowViewForIndex:index];

            TGPollAnswerModel *answer = nil;
            if (index < poll.answers.count)
                answer = [poll.answers objectAtIndexedSubscript:index];

            NSString *title = nil;
            if (totalVoters < 1)
            {
                title = answer.text != nil ? answer.text : @"";
            }
            else
            {
                int percent = (int)((100LL * (long long)answer.voters) / (long long)totalVoters);
                title = [NSString stringWithFormat:@"%@   %d%% · %d", answer.text != nil ? answer.text : @"", percent, answer.voters];
            }
            label.text = title;
            NSLog(@"IOS6POLLUI >>> row %lu title='%@' (voters=%d chosen=%d)", (unsigned long)index, title, answer.voters, (int)answer.chosen);

            UIColor *borderColor = nil;
            UIColor *backgroundColor = nil;
            if (_outgoing)
            {
                borderColor = [UIColor colorWithWhite:1.0f alpha:0.5f];
                backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.15f];
            }
            else
            {
                borderColor = [UIColor colorWithWhite:0.68f alpha:1.0f];
                backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.6f];
            }

            if (answer.correct)
            {
                borderColor = _outgoing ? [UIColor whiteColor] : [UIColor colorWithRed:0.0f green:0.55f blue:0.1f alpha:1.0f];
                backgroundColor = _outgoing ? [UIColor colorWithWhite:1.0f alpha:0.3f] : [UIColor colorWithRed:0.85f green:0.96f blue:0.85f alpha:1.0f];
            }
            else if (answer.chosen)
            {
                borderColor = _outgoing ? [UIColor whiteColor] : [UIColor colorWithRed:0.0f green:0.4f blue:0.85f alpha:1.0f];
                backgroundColor = _outgoing ? [UIColor colorWithWhite:1.0f alpha:0.3f] : [UIColor colorWithRed:0.83f green:0.91f blue:1.0f alpha:1.0f];
            }

            label.textColor = primaryTextColor;
            row.layer.borderColor = borderColor.CGColor;
            row.backgroundColor = backgroundColor;
            button.userInteractionEnabled = interactionEnabled;
        }
    }

    NSString *marker = @"";
    if (poll.quiz)
        marker = @" · викторина";
    else if (poll.publicVoters)
        marker = @" · открытое";

    if (totalVoters == 0)
        totalVoters = (int32_t)poll.hasVoted;

    if (poll.closed)
        _footerLabel.text = [NSString stringWithFormat:@"%d голосов · опрос закрыт%@", totalVoters, marker];
    else if (poll.hasVoted)
        _footerLabel.text = [NSString stringWithFormat:@"%d голосов · вы проголосовали%@", totalVoters, marker];
    else if (totalVoters != 0)
        _footerLabel.text = [NSString stringWithFormat:@"%d голосов%@", totalVoters, marker];
    else
        _footerLabel.text = [NSString stringWithFormat:@"нет голосов%@", marker];

    [self setNeedsLayout];
    [self layoutIfNeeded];
}

- (void)answerTapped:(id)sender
{
    UIButton *button = (UIButton *)sender;
    NSLog(@"IOS6POLLUI >>> tap tag=%ld hasVoted=%d closed=%d", (long)button.tag, (int)_poll.hasVoted, (int)_poll.closed);

    if (_poll != nil && !_poll.closed && !_poll.hasVoted)
    {
        NSInteger tag = button.tag;
        if (tag < (NSInteger)_poll.answers.count)
        {
            TGPollAnswerModel *answer = [_poll.answers objectAtIndexedSubscript:(NSUInteger)tag];
            if (_onAnswerTap != nil)
                _onAnswerTap(answer.option, answer.answerId);
        }
    }
}

- (void)layoutSubviews
{
    [super layoutSubviews];

    CGSize contentSize = CGSizeMake(self.bounds.size.width - 20.0f, self.bounds.size.height - 20.0f);

    CGSize questionSize = [_questionLabel sizeThatFits:CGSizeMake(contentSize.width, FLT_MAX)];
    _questionLabel.frame = CGRectMake(10.0f, 10.0f, contentSize.width, ceil(questionSize.height));

    CGFloat rowOriginY = CGRectGetMaxY(_questionLabel.frame) + 10.0f;
    NSUInteger answersCount = _answerButtons.count;
    for (NSUInteger index = 0; index < answersCount; index++)
    {
        UIView *row = [self rowViewForIndex:index];
        UILabel *label = [_answerLabels objectAtIndexedSubscript:index];
        UIButton *button = [_answerButtons objectAtIndexedSubscript:index];

        row.frame = CGRectMake(10.0f, rowOriginY, contentSize.width, TGPollMediaViewAnswerHeight);
        label.frame = CGRectMake(12.0f, 0.0f, contentSize.width - 20.0f, TGPollMediaViewAnswerHeight);
        button.frame = row.bounds;

        rowOriginY = CGRectGetMaxY(row.frame) + TGPollMediaViewAnswerSpacing;
    }
    if (answersCount != 0)
        rowOriginY += 2.0f;

    CGSize footerSize = [_footerLabel sizeThatFits:CGSizeMake(contentSize.width, FLT_MAX)];
    CGFloat footerHeight = ceil(footerSize.height);
    if (footerHeight < TGPollMediaViewMinimumFooterHeight)
        footerHeight = TGPollMediaViewMinimumFooterHeight;
    _footerLabel.frame = CGRectMake(10.0f, rowOriginY, contentSize.width, footerHeight);
}

+ (CGFloat)heightForPoll:(TGPollMediaAttachment *)poll width:(CGFloat)width
{
    CGFloat questionHeight = 0.0f;
    NSString *question = poll.question;
    if (question != nil)
    {
        NSDictionary *attributes = @{ NSFontAttributeName: [UIFont boldSystemFontOfSize:TGPollMediaViewQuestionFontSize] };
        CGRect rect = [question boundingRectWithSize:CGSizeMake(width - 20.0f, FLT_MAX) options:(NSStringDrawingOptions)NSStringDrawingUsesLineFragmentOrigin attributes:attributes context:nil];
        questionHeight = rect.size.height;
    }

    NSUInteger answersCount = poll.answers.count;
    CGFloat height = answersCount * TGPollMediaViewAnswerHeight + (ceil(questionHeight) + 10.0f + 10.0f);
    if (answersCount != 0)
        height += (answersCount - 1) * TGPollMediaViewAnswerSpacing;
    height += 2.0f + 16.0f + 10.0f;

    return MAX(TGPollMediaViewMinimumHeight, height);
}


@end
