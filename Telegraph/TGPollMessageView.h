#import <UIKit/UIKit.h>

@class TGPollMediaAttachment;
@class TGPollMessageView;

@protocol TGPollMessageViewDelegate <NSObject>

- (void)pollViewDidRequestVote:(TGPollMediaAttachment *)poll answerIndex:(NSInteger)answerIndex;

@end

@interface TGPollMessageView : UIView

@property (nonatomic, weak) id<TGPollMessageViewDelegate> delegate;

- (void)configureWithPoll:(TGPollMediaAttachment *)poll maxWidth:(CGFloat)maxWidth;
- (void)tap:(id)sender;

+ (CGFloat)heightForPoll:(TGPollMediaAttachment *)poll maxWidth:(CGFloat)maxWidth;

@end
