#import "TGPollMessageViewModel.h"

#import "../submodules/LegacyComponents/LegacyComponents/TGMessage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGPeerIdAdapter.h"
#import "../thirdparty/SSignalKit/SSignalKit/SSignalKit.h"

#import "TGDatabase.h"
#import "TGTelegramNetworking.h"
#import "TGCommon.h"

#import "TGPollAnswerModel.h"
#import "TGPollMediaAttachment.h"
#import "TGPollMediaView.h"

#import "TLRPCmessages_getPollResults.h"
#import "TLRPCmessages_sendVote.h"
#import "TLInputPeer.h"

@implementation TGPollMessageViewModel


- (instancetype)initWithMessage:(TGMessage *)message poll:(TGPollMediaAttachment *)poll authorPeer:(id)authorPeer context:(id)context
{
    self = [super initWithMessage:message hasGame:NO hasInvoice:NO authorPeer:authorPeer viaUser:nil context:context];
    if (self != nil)
    {
        _pollMessage = message;
        _poll = poll;
        _didRequestPollResults = NO;

        [message setText:@""];

        [self restoreLocalVoteIfNeeded];

        _pollView = [[TGPollMediaView alloc] initWithPoll:poll width:260.0f];
        [_pollView setOutgoing:NO];

        __weak TGPollMessageViewModel *weakSelf = self;
        _pollView.onAnswerTap = ^(NSData *option, int32_t answerId)
        {
            [weakSelf pollDidSelectAnswer:answerId optionId:option];
        };
    }
    return self;
}

- (TGPollMediaAttachment *)currentPollAttachment
{
    for (TGMediaAttachment *attachment in _pollMessage.mediaAttachments)
    {
        if ([attachment type] == 126060492)
            return (TGPollMediaAttachment *)attachment;
    }
    return nil;
}

- (void)hideBaseSubviewsInContainer:(UIView *)container
{
    for (UIView *subview in container.subviews)
    {
        if (subview != _pollView)
        {
            [subview setHidden:YES];
            [subview setAlpha:0.0f];
        }
    }
}

- (void)bringPollToFront
{
    UIView *lastContainer = self.lastContainer;
    if (lastContainer != nil && _pollView != nil)
    {
        if (_pollView.superview != lastContainer)
            [lastContainer addSubview:_pollView];
        [lastContainer bringSubviewToFront:_pollView];
        [self hideBaseSubviewsInContainer:lastContainer];
        [_pollView setHidden:NO];
        [_pollView setAlpha:1.0f];
        [_pollView setUserInteractionEnabled:YES];
    }
}

- (void)refreshPollView
{
    [self bringPollToFront];
    [_pollView setNeedsLayout];
    [_pollView updateWithPoll:_poll];
}

- (NSString *)defaultsKeyForPoll
{
    return [NSString stringWithFormat:@"ios6poll_%lld", _poll.pollId];
}

- (void)saveLocalVoteToDefaults:(int32_t)answerId
{
    NSDictionary *value = @{ @"voted": @YES, @"chosen": @(answerId) };
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:value forKey:[self defaultsKeyForPoll]];
    [defaults synchronize];

    NSLog(@"IOS6POLLVM >>> saved local vote pollId=%lld answerId=%d", _poll.pollId, answerId);
}

- (void)restoreLocalVoteIfNeeded
{
    if (_poll == nil)
        return;

    NSDictionary *value = [[NSUserDefaults standardUserDefaults] objectForKey:[self defaultsKeyForPoll]];
    if (![[value objectForKeyedSubscript:@"voted"] boolValue])
        return;

    int32_t chosen = [[value objectForKeyedSubscript:@"chosen"] intValue];
    if (chosen < 0 || chosen >= (int32_t)_poll.answers.count)
        return;

    _poll.hasVoted = YES;
    _poll.chosenAnswerId = chosen;

    NSUInteger index = 0;
    for (TGPollAnswerModel *answer in _poll.answers)
    {
        if ((int32_t)index == chosen)
        {
            answer.chosen = YES;
            if (answer.voters == 0)
                answer.voters = 1;
        }
        else
        {
            answer.chosen = NO;
        }
        index++;
    }

    if (_poll.totalVoters == 0)
    {
        int32_t totalVoters = 0;
        for (TGPollAnswerModel *answer in _poll.answers)
            totalVoters += answer.voters;
        if (totalVoters < 1)
            totalVoters = 1;
        _poll.totalVoters = totalVoters;
    }

    NSLog(@"IOS6POLLVM >>> restored local vote pollId=%lld answerId=%d total=%d", _poll.pollId, chosen, _poll.totalVoters);
}

- (void)layoutForContainerSize:(CGSize)containerSize
{
    [self setLastContainerSize:containerSize];

    CGFloat pollWidth = MIN(280.0f, containerSize.width - 60.0f);
    if (pollWidth < 180.0f)
        pollWidth = MAX(180.0f, containerSize.width - 24.0f);

    bool outgoing = false;
    if (_pollMessage.cid > 0)
        outgoing = _pollMessage.outgoing;

    [_pollView setOutgoing:outgoing];
    [_pollView setPollWidth:pollWidth];

    CGFloat pollHeight = _pollView.frame.size.height;
    [self setFrame:CGRectMake(0.0f, 0.0f, containerSize.width, pollHeight + 8.0f)];

    if (outgoing)
        [_pollView setFrame:CGRectMake(containerSize.width - pollWidth - 8.0f, 4.0f, pollWidth, pollHeight)];
    else
        [_pollView setFrame:CGRectMake(8.0f, 4.0f, pollWidth, pollHeight)];

    [_pollView setNeedsLayout];
    [self bringPollToFront];
}

- (void)bindViewToContainer:(UIView *)container viewStorage:(TGModernViewStorage *)viewStorage
{
    [super bindViewToContainer:container viewStorage:viewStorage];
    [self setLastContainer:container];

    if (_pollView.superview != container)
        [container addSubview:_pollView];

    [self refreshPollView];
    [self requestPollResultsIfNeeded];

    __weak TGPollMessageViewModel *weakSelf = self;
    TGDispatchOnMainThread(^
    {
        [weakSelf refreshPollView];
    });

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^
    {
        [weakSelf refreshPollView];
    });
}

- (void)unbindView:(TGModernViewStorage *)viewStorage
{
    [_pollView removeFromSuperview];
    _didBindPollView = NO;
    [self setLastContainer:nil];
    [super unbindView:viewStorage];
}

- (void)moveViewToContainer:(UIView *)container
{
    [super moveViewToContainer:container];
    [self setLastContainer:container];

    if (_pollView.superview != container)
        [container addSubview:_pollView];

    [self refreshPollView];
}

- (void)updateMessage:(TGMessage *)message viewStorage:(TGModernViewStorage *)viewStorage sizeUpdated:(bool *)sizeUpdated
{
    [super updateMessage:message viewStorage:viewStorage sizeUpdated:sizeUpdated];

    self.pollMessage = message;
    [message setText:@""];

    TGPollMediaAttachment *poll = [self currentPollAttachment];
    if (poll != nil)
    {
        self.poll = poll;
        [self restoreLocalVoteIfNeeded];
    }

    [self refreshPollView];

    CGSize lastContainerSize = self.lastContainerSize;
    if (lastContainerSize.width > 0.0f)
        [self layoutForContainerSize:lastContainerSize];

    __weak TGPollMessageViewModel *weakSelf = self;
    TGDispatchOnMainThread(^
    {
        [weakSelf refreshPollView];
    });

    if (sizeUpdated != NULL)
        *sizeUpdated = true;
}

- (int64_t)accessHashForPeerId:(int64_t)peerId
{
    @try
    {
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
        if (conversation != nil && [conversation respondsToSelector:@selector(accessHash)])
            return [conversation accessHash];

        if (peerId > 0)
        {
            id user = [TGDatabaseInstance() loadUser:(int)peerId];
            if (user != nil)
            {
                id accessHash = [user valueForKey:@"accessHash"];
                if ([accessHash respondsToSelector:@selector(longLongValue)])
                    return [accessHash longLongValue];
            }
        }
    }
    @catch (__unused NSException *exception)
    {
    }

    return 0;
}

- (id)inputPeerForCurrentMessage
{
    int64_t peerId = _pollMessage.cid;
    int64_t accessHash = [self accessHashForPeerId:peerId];

    if (TGPeerIdIsChannel(peerId))
    {
        TLInputPeer$inputPeerChannel *peer = [[TLInputPeer$inputPeerChannel alloc] init];
        [peer setValue:@(-peerId) forKey:@"channel_id"];
        [peer setValue:@(accessHash) forKey:@"access_hash"];
        return peer;
    }
    else if (TGPeerIdIsGroup(peerId))
    {
        TLInputPeer$inputPeerChat *peer = [[TLInputPeer$inputPeerChat alloc] init];
        [peer setValue:@(-(int32_t)peerId) forKey:@"chat_id"];
        return peer;
    }
    else if (TGPeerIdIsUser(peerId))
    {
        TLInputPeer$inputPeerUser *peer = [[TLInputPeer$inputPeerUser alloc] init];
        [peer setValue:@(peerId) forKey:@"user_id"];
        [peer setValue:@(accessHash) forKey:@"access_hash"];
        return peer;
    }

    return nil;
}

- (void)persistCurrentPoll
{
    TGMessage *message = _pollMessage;
    if (message == nil || _poll == nil)
        return;

    @try
    {
        NSMutableArray *attachments = [NSMutableArray arrayWithArray:message.mediaAttachments != nil ? message.mediaAttachments : @[]];
        if (attachments.count != 0)
        {
            for (NSUInteger index = 0; index < attachments.count; index++)
            {
                TGMediaAttachment *attachment = attachments[index];
                if ([attachment type] == 126060492)
                {
                    [attachments setObject:_poll atIndexedSubscript:index];
                    break;
                }
            }
        }
        else
        {
            [attachments addObject:_poll];
        }
        [message setMediaAttachments:attachments];

        [TGDatabaseInstance() transactionAddMessages:@[ message ] updateConversationDatas:@{} notifyAdded:NO];
    }
    @catch (NSException *exception)
    {
        NSLog(@"IOS6POLLVM >>> persist failed: %@", [exception reason]);
    }
}

- (void)requestPollResultsIfNeeded
{
    if (_didRequestPollResults)
        return;

    _didRequestPollResults = YES;

    id inputPeer = [self inputPeerForCurrentMessage];
    if (inputPeer != nil)
    {
        TLRPCmessages_getPollResults$messages_getPollResults *getPollResults = [[TLRPCmessages_getPollResults$messages_getPollResults alloc] init];
        getPollResults.peer = inputPeer;
        getPollResults.n_id = _pollMessage.mid;

        NSLog(@"IOS6POLLVM >>> getPollResults mid=%d", _pollMessage.mid);

        [[[TGTelegramNetworking instance] requestSignal:getPollResults] startWithNext:^(id next)
        {
            NSLog(@"IOS6POLLVM >>> getPollResults OK");
        } error:^(id error)
        {
            NSLog(@"IOS6POLLVM >>> getPollResults ERROR %@", error);
        } completed:nil];
    }
    else
    {
        NSLog(@"IOS6POLLVM >>> getPollResults no inputPeer");
    }
}

- (void)pollDidSelectAnswer:(int32_t)answerId optionId:(NSData *)optionId
{
    if (_poll.hasVoted || _poll.closed || optionId.length == 0)
        return;

    id inputPeer = [self inputPeerForCurrentMessage];
    if (inputPeer == nil)
    {
        NSLog(@"IOS6POLLVM >>> sendVote no inputPeer");
        return;
    }

    _poll.hasVoted = YES;
    _poll.chosenAnswerId = answerId;

    if (answerId >= 0 && (int32_t)_poll.answers.count > answerId)
    {
        TGPollAnswerModel *answer = [_poll.answers objectAtIndexedSubscript:(NSUInteger)answerId];
        answer.chosen = YES;
        if (answer.voters == 0)
            answer.voters = 1;
    }

    if (_poll.totalVoters == 0)
        _poll.totalVoters = 1;

    [self saveLocalVoteToDefaults:answerId];
    [self refreshPollView];
    [self persistCurrentPoll];

    CGSize lastContainerSize = self.lastContainerSize;
    if (lastContainerSize.width > 0.0f)
        [self layoutForContainerSize:lastContainerSize];

    TLRPCmessages_sendVote$messages_sendVote *sendVote = [[TLRPCmessages_sendVote$messages_sendVote alloc] init];
    sendVote.peer = inputPeer;
    sendVote.n_id = _pollMessage.mid;
    sendVote.options = @[ optionId ];

    NSLog(@"IOS6POLLVM >>> sendVote mid=%d answerId=%d", _pollMessage.mid, answerId);

    __weak TGPollMessageViewModel *weakSelf = self;
    [[[TGTelegramNetworking instance] requestSignal:sendVote] startWithNext:^(id next)
    {
        NSLog(@"IOS6POLLVM >>> sendVote OK");

        TGDispatchOnMainThread(^
        {
            TGPollMessageViewModel *strongSelf = weakSelf;
            if (strongSelf != nil)
            {
                strongSelf.didRequestPollResults = NO;
                [strongSelf requestPollResultsIfNeeded];
            }
        });
    } error:^(id error)
    {
        NSLog(@"IOS6POLLVM >>> sendVote ERROR %@", error);
    } completed:nil];
}


@end
