#import "TGTextMessageModernViewModel.h"

#import <UIKit/UIKit.h>

@class TGMessage;
@class TGPollMediaAttachment;
@class TGPollMediaView;

@interface TGPollMessageViewModel : TGTextMessageModernViewModel

@property (nonatomic, strong) TGMessage *pollMessage;
@property (nonatomic, strong) TGPollMediaAttachment *poll;
@property (nonatomic, strong) TGPollMediaView *pollView;
@property (nonatomic) char didBindPollView;
@property (nonatomic, weak) UIView *lastContainer;
@property (nonatomic) CGSize lastContainerSize;
@property (nonatomic) char didRequestPollResults;

- (instancetype)initWithMessage:(TGMessage *)message poll:(TGPollMediaAttachment *)poll authorPeer:(id)authorPeer context:(id)context;

- (TGPollMediaAttachment *)currentPollAttachment;
- (NSString *)defaultsKeyForPoll;
- (void)saveLocalVoteToDefaults:(int32_t)answerId;
- (void)restoreLocalVoteIfNeeded;
- (void)persistCurrentPoll;
- (void)requestPollResultsIfNeeded;
- (void)pollDidSelectAnswer:(int32_t)answerId optionId:(NSData *)optionId;
- (int64_t)accessHashForPeerId:(int64_t)peerId;
- (id)inputPeerForCurrentMessage;
- (void)refreshPollView;
- (void)bringPollToFront;
- (void)hideBaseSubviewsInContainer:(UIView *)container;
- (void)moveViewToContainer:(UIView *)container;

@end
