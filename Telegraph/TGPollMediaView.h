#import <UIKit/UIKit.h>

@class TGPollMediaAttachment;

@interface TGPollMediaView : UIView

@property (nonatomic) char outgoing;
@property (nonatomic, copy) void (^onAnswerTap)(NSData *option, int32_t answerId);
@property (nonatomic, strong) TGPollMediaAttachment *poll;
@property (nonatomic, strong) UILabel *questionLabel;
@property (nonatomic, strong) NSMutableArray *answerButtons;
@property (nonatomic, strong) NSMutableArray *answerLabels;
@property (nonatomic, strong) UILabel *footerLabel;

- (instancetype)initWithPoll:(TGPollMediaAttachment *)poll width:(CGFloat)width;

+ (CGFloat)heightForPoll:(TGPollMediaAttachment *)poll width:(CGFloat)width;

- (void)applyBackground;
- (void)buildSubviewsForPoll:(TGPollMediaAttachment *)poll;
- (UIView *)rowViewForIndex:(NSUInteger)index;
- (void)setPollWidth:(CGFloat)width;
- (void)updateWithPoll:(TGPollMediaAttachment *)poll;
- (void)answerTapped:(id)sender;

@end
