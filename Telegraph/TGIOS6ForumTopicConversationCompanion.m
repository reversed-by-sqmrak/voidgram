#import "TGIOS6ForumTopicConversationCompanion.h"

#import <objc/runtime.h>

#import "../submodules/LegacyComponents/LegacyComponents/SGraphObjectNode.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGConversation.h"
#import "../legacy/TelegraphKit/TGDatabase.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMessage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGUser.h"

#import "TGMessage+Telegraph.h"

#import "../thirdparty/SSignalKit/SSignalKit/SSignalKit.h"

#import "TGModernConversationController.h"
#import "TGModernViewContext.h"
#import "TGModernConversationInputPanel.h"
#import "TGMessageModernConversationItem.h"
#import "TGPreparedForwardedMessage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGReplyMessageMediaAttachment.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"
#import "TGUserDataRequestBuilder.h"

#import "TGIOS6ForumTopicConversationCompanionReference.h"
#import "TGIOS6GetRepliesRpc.h"
#import "TGIOS6ReadDiscussionRpc.h"
#import "TGMessageForumTopicContentProperty.h"

#import "../legacy/TL/TL/TLMessage.h"
#import "../legacy/TL/TL/TLmessages_Messages.h"

@interface TGChannelConversationCompanion (TGIOS6ForumTopicPrivate)

- (SSignal *)_requestPinnedMessages;
- (NSArray *)_createPreparedMessagesFromFiles:(NSArray *)files asReplyToMessageId:(int32_t)replyMessageId;
- (NSArray *)_createPreparedForwardMessagesFromMessages:(NSArray *)messages;

@end

static TGIOS6ForumTopicConversationCompanion *TGIOS6ResolveForumTopicConversationCompanion(TGIOS6ForumTopicConversationCompanionReference *reference)
{
    if (reference == nil)
        return nil;
    TGIOS6ForumTopicConversationCompanion *result = nil;
    @synchronized (reference)
    {
        result = reference.value;
    }
    return result;
}

@implementation TGIOS6ForumTopicConversationCompanion
{
    TGConversation *_ios6TopicConversation;
    int32_t _ios6TopicId;
    int32_t _ios6TopicTopMessageId;
    NSString *_ios6TopicTitle;
    bool _ios6TopicLoadingAbove;
    bool _ios6TopicHasMoreAbove;
    id<SDisposable> _ios6TopicHistoryDisposable;
    id<SDisposable> _ios6TopicReadDisposable;
    int32_t _ios6TopicRequestedReadMaxId;
    int32_t _ios6TopicLastReadMaxId;
    bool _ios6DiscussionThread;
    TGMessage *_ios6DiscussionRootMessage;
    TGIOS6ForumTopicConversationCompanionReference *_ios6LifetimeReference;
    int _ios6TopicHistoryGeneration;
    int _ios6TopicReadGeneration;
}

- (instancetype)initWithConversation:(TGConversation *)conversation
                      userActivities:(NSDictionary *)userActivities
                             topicId:(int32_t)topicId
                        topMessageId:(int32_t)topMessageId
                               title:(NSString *)title
{
    self = [super initWithConversation:conversation userActivities:userActivities];
    if (self != nil)
    {
        _ios6TopicConversation = conversation;
        _ios6TopicId = topicId;
        _ios6TopicTopMessageId = topMessageId;
        _ios6TopicTitle = title.length != 0 ? [title copy] : [conversation.chatTitle copy];
        _ios6TopicHasMoreAbove = true;
        _ios6TopicLoadingAbove = false;
        _ios6LifetimeReference = [[TGIOS6ForumTopicConversationCompanionReference alloc] init];
        _ios6LifetimeReference.value = self;
    }
    return self;
}

- (void)dealloc
{
    @synchronized (_ios6LifetimeReference)
    {
        _ios6LifetimeReference.value = nil;
    }
    [_ios6TopicHistoryDisposable dispose];
    [_ios6TopicReadDisposable dispose];
}

- (int32_t)forumTopicId
{
    return _ios6TopicId;
}

- (void)_validatePts
{
}

- (void)setDiscussionThread:(bool)discussionThread
{
    _ios6DiscussionThread = discussionThread;
}

- (void)setDiscussionRootMessage:(TGMessage *)rootMessage
{
    _ios6DiscussionRootMessage = [rootMessage copy];
    if (_ios6DiscussionRootMessage != nil)
    {
        _ios6DiscussionRootMessage.cid = _ios6TopicConversation.conversationId;
        NSMutableDictionary *properties = _ios6DiscussionRootMessage.contentProperties != nil ? [_ios6DiscussionRootMessage.contentProperties mutableCopy] : [[NSMutableDictionary alloc] init];
        properties[@"ios6ForumTopicId"] = [[TGMessageForumTopicContentProperty alloc] initWithTopicId:_ios6TopicId];
        _ios6DiscussionRootMessage.contentProperties = properties;
    }
}

- (TGModernConversationInputPanel *)_conversationGenericInputPanel
{
    if (_ios6DiscussionThread)
        return nil;
    return [super _conversationGenericInputPanel];
}

- (bool)allowReplies
{
    return _ios6DiscussionThread ? true : [super allowReplies];
}

- (NSString *)title
{
    return _ios6TopicTitle.length != 0 ? _ios6TopicTitle : [super title];
}

- (SSignal *)primaryTitlePanel
{
    return [super primaryTitlePanel];
}

- (SSignal *)_requestPinnedMessages
{
    int32_t topicId = _ios6TopicId;
    return [[super _requestPinnedMessages] map:^id(id value)
    {
        if (![value isKindOfClass:[NSArray class]])
            return value;
        
        NSMutableArray *result = [[NSMutableArray alloc] init];
        for (TGMessage *message in (NSArray *)value)
        {
            if (message == nil)
                continue;
            if (message.mid == topicId)
            {
                [result addObject:message];
                continue;
            }
            
            id topicProperty = message.contentProperties[@"ios6ForumTopicId"];
            int32_t messageTopicId = 0;
            if ([topicProperty isKindOfClass:[TGMessageForumTopicContentProperty class]])
                messageTopicId = ((TGMessageForumTopicContentProperty *)topicProperty).topicId;
            else if ([topicProperty respondsToSelector:@selector(intValue)])
                messageTopicId = [topicProperty intValue];
            
            if (messageTopicId == topicId || (topicId == 1 && messageTopicId == 0))
                [result addObject:message];
        }
        return result;
    }];
}

- (void)_ios6ApplyTopicIdentity
{
    [self _setTitle:_ios6TopicTitle];
    [self _setAvatarConversationId:_ios6TopicConversation.conversationId
                              title:_ios6TopicConversation.chatTitle
                               icon:nil];
    [self _setAvatarUrl:_ios6TopicConversation.chatPhotoFullSmall];
}

- (void)_ios6ReadDiscussionUpTo:(int32_t)readMaxId reason:(NSString *)reason
{
    if (_ios6TopicId == 0 || readMaxId <= 0 || _ios6TopicConversation == nil)
        return;
    if (readMaxId <= _ios6TopicRequestedReadMaxId)
        return;
    
    TLInputPeer *peer = [TGTelegraphInstance createInputPeerForConversation:_ios6TopicConversation.conversationId
                                                                 accessHash:_ios6TopicConversation.accessHash];
    if (peer == nil)
    {
        NSLog(@"FORUM thread.read.invalidPeer peer=%lld topic=%d max=%d reason=%@",
              _ios6TopicConversation.conversationId, _ios6TopicId, readMaxId, reason);
        return;
    }
    
    TGIOS6ReadDiscussionRpc *rpc = [[TGIOS6ReadDiscussionRpc alloc] init];
    rpc.peer = peer;
    rpc.messageId = _ios6TopicId;
    rpc.readMaxId = readMaxId;
    
    _ios6TopicRequestedReadMaxId = readMaxId;
    
    NSLog(@"FORUM thread.read.request peer=%lld topic=%d max=%d reason=%@",
          _ios6TopicConversation.conversationId, _ios6TopicId, readMaxId, reason);
    
    [_ios6TopicReadDisposable dispose];
    int generation = ++_ios6TopicReadGeneration;
    TGIOS6ForumTopicConversationCompanionReference *reference = _ios6LifetimeReference;
    _ios6TopicReadDisposable = [[[[TGTelegramNetworking instance] requestSignal:rpc]
        deliverOn:[SQueue mainQueue]]
        startWithNext:^(__unused id result)
        {
            TGIOS6ForumTopicConversationCompanion *strongSelf = TGIOS6ResolveForumTopicConversationCompanion(reference);
            if (strongSelf == nil || strongSelf->_ios6TopicReadGeneration != generation)
                return;
            
            strongSelf->_ios6TopicLastReadMaxId = MAX(strongSelf->_ios6TopicLastReadMaxId, readMaxId);
            NSLog(@"FORUM thread.read.ok peer=%lld topic=%d max=%d",
                  strongSelf->_ios6TopicConversation.conversationId, strongSelf->_ios6TopicId, readMaxId);
        }
        error:^(id error)
        {
            TGIOS6ForumTopicConversationCompanion *strongSelf = TGIOS6ResolveForumTopicConversationCompanion(reference);
            if (strongSelf == nil || strongSelf->_ios6TopicReadGeneration != generation)
                return;
            
            if (strongSelf->_ios6TopicRequestedReadMaxId == readMaxId)
                strongSelf->_ios6TopicRequestedReadMaxId = strongSelf->_ios6TopicLastReadMaxId;
            
            NSString *errorType = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
            NSLog(@"FORUM thread.read.error peer=%lld topic=%d max=%d error=%@",
                  strongSelf->_ios6TopicConversation.conversationId, strongSelf->_ios6TopicId, readMaxId, errorType);
        }
        completed:nil];
}

- (void)loadInitialState
{
    TGModernConversationController *controller = self.controller;
    
    [controller setConversationHeader:[self _conversationHeader]];
    self.viewContext.isPublicGroup = _ios6TopicConversation.isChannelGroup && _ios6TopicConversation.username.length != 0;
    self.viewContext.conversation = _ios6TopicConversation;
    [controller setBannedStickers:_ios6TopicConversation.channelBannedRights.banSendStickers];
    [controller setBannedMedia:_ios6TopicConversation.channelBannedRights.banSendMedia];
    [self _updateInputPanel];
    [self _ios6ApplyTopicIdentity];
    
    [controller setEnableBelowHistoryRequests:false];
    [controller setEnableAboveHistoryRequests:false];
    [controller setLoadingMessages:true];
    
    NSLog(@"FORUM thread.native.init peer=%lld topic=%d top=%d title=%@",
          _ios6TopicConversation.conversationId, _ios6TopicId, _ios6TopicTopMessageId, _ios6TopicTitle);
    
    [self _ios6ReadDiscussionUpTo:_ios6TopicTopMessageId reason:@"open"];
    [self _ios6LoadRepliesWithOffsetId:0 initial:true];
}

- (NSArray *)_ios6ParsedTopicMessages:(TLmessages_Messages *)result
{
    if ([result.users isKindOfClass:[NSArray class]] && result.users.count != 0)
        [TGUserDataRequestBuilder executeUserDataUpdate:result.users];
    
    NSMutableArray *messages = [[NSMutableArray alloc] init];
    for (TLMessage *desc in result.messages)
    {
        TGMessage *message = [[TGMessage alloc] initWithTelegraphMessageDesc:desc];
        if (message == nil)
            continue;
        
        NSMutableDictionary *properties = message.contentProperties != nil ? [message.contentProperties mutableCopy] : [[NSMutableDictionary alloc] init];
        properties[@"ios6ForumTopicId"] = [[TGMessageForumTopicContentProperty alloc] initWithTopicId:_ios6TopicId];
        message.contentProperties = properties;
        [messages addObject:message];
    }
    
    [messages sortUsingComparator:^NSComparisonResult(TGMessage *a, TGMessage *b)
    {
        if (a.date != b.date)
            return a.date > b.date ? NSOrderedAscending : NSOrderedDescending;
        if (a.mid != b.mid)
            return a.mid > b.mid ? NSOrderedAscending : NSOrderedDescending;
        return NSOrderedSame;
    }];
    return messages;
}

- (void)_ios6LoadRepliesWithOffsetId:(int32_t)offsetId initial:(bool)initial
{
    if (_ios6TopicId == 0 || _ios6TopicConversation == nil)
        return;
    
    TLInputPeer *peer = [TGTelegraphInstance createInputPeerForConversation:_ios6TopicConversation.conversationId
                                                                 accessHash:_ios6TopicConversation.accessHash];
    if (peer == nil)
    {
        NSLog(@"FORUM thread.history.invalidPeer peer=%lld topic=%d",
              _ios6TopicConversation.conversationId, _ios6TopicId);
        TGModernConversationController *controller = self.controller;
        TGDispatchOnMainThread(^
        {
            [controller setLoadingMessages:false];
        });
        return;
    }
    
    const int32_t pageSize = 64;
    TGIOS6GetRepliesRpc *rpc = [[TGIOS6GetRepliesRpc alloc] init];
    rpc.peer = peer;
    rpc.messageId = _ios6TopicId;
    rpc.offsetId = offsetId;
    rpc.offsetDate = 0;
    rpc.addOffset = 0;
    rpc.limit = pageSize;
    rpc.maxId = 0;
    rpc.minId = 0;
    rpc.hashValue = 0;
    
    [_ios6TopicHistoryDisposable dispose];
    int generation = ++_ios6TopicHistoryGeneration;
    TGIOS6ForumTopicConversationCompanionReference *reference = _ios6LifetimeReference;
    _ios6TopicHistoryDisposable = [[[TGTelegramNetworking instance] requestSignal:rpc]
        startWithNext:^(TLmessages_Messages *result)
        {
            [TGModernConversationCompanion dispatchOnMessageQueue:^
            {
                TGIOS6ForumTopicConversationCompanion *strongSelf = TGIOS6ResolveForumTopicConversationCompanion(reference);
                if (strongSelf == nil || strongSelf->_ios6TopicHistoryGeneration != generation)
                    return;
                
                NSArray *parsedMessages = [strongSelf _ios6ParsedTopicMessages:result];
                NSUInteger serverMessageCount = parsedMessages.count;
                NSMutableArray *messages = [parsedMessages mutableCopy];
                
                bool replace = initial;
                if (initial && strongSelf->_ios6DiscussionThread && strongSelf->_ios6DiscussionRootMessage != nil)
                {
                    bool containsRoot = false;
                    for (TGMessage *message in messages)
                    {
                        if (message.mid == strongSelf->_ios6TopicId)
                        {
                            containsRoot = true;
                            break;
                        }
                    }
                    
                    if (!containsRoot)
                        [messages addObject:[strongSelf->_ios6DiscussionRootMessage copy]];
                    
                    [messages sortUsingComparator:^NSComparisonResult(TGMessage *a, TGMessage *b)
                    {
                        if (a.date != b.date)
                            return a.date > b.date ? NSOrderedAscending : NSOrderedDescending;
                        if (a.mid != b.mid)
                            return a.mid > b.mid ? NSOrderedAscending : NSOrderedDescending;
                        return NSOrderedSame;
                    }];
                }
                
                bool hasMore = serverMessageCount > 63;
                
                if (replace)
                    [strongSelf _replaceMessages:messages];
                else
                    [strongSelf _addMessages:messages animated:false intent:TGModernConversationAddMessageIntentLoadMoreMessagesAbove];
                
                strongSelf->_ios6TopicHasMoreAbove = hasMore;
                strongSelf->_ios6TopicLoadingAbove = false;
                
                TGDispatchOnMainThread(^
                {
                    if (strongSelf->_ios6TopicHistoryGeneration != generation)
                        return;
                    TGModernConversationController *controller = strongSelf.controller;
                    [controller setLoadingMessages:false];
                    [controller setEnableBelowHistoryRequests:false];
                    [controller setEnableAboveHistoryRequests:hasMore];
                    [strongSelf _ios6ApplyTopicIdentity];
                    [strongSelf scheduleReadHistory];
                });
            }];
        }
        error:^(id error)
        {
            TGDispatchOnMainThread(^
            {
                TGIOS6ForumTopicConversationCompanion *strongSelf = TGIOS6ResolveForumTopicConversationCompanion(reference);
                if (strongSelf == nil || strongSelf->_ios6TopicHistoryGeneration != generation)
                    return;
                
                NSLog(@"FORUM thread.history.error peer=%lld topic=%d offset=%d error=%@",
                      strongSelf->_ios6TopicConversation.conversationId,
                      strongSelf->_ios6TopicId, offsetId, error);
                strongSelf->_ios6TopicLoadingAbove = false;
                TGModernConversationController *controller = strongSelf.controller;
                [controller setLoadingMessages:false];
                [controller setEnableAboveHistoryRequests:false];
            });
        }
        completed:nil];
}

- (void)loadMoreMessagesAbove
{
    if (_ios6TopicLoadingAbove || !_ios6TopicHasMoreAbove)
        return;
    
    _ios6TopicLoadingAbove = true;
    [TGModernConversationCompanion dispatchOnMessageQueue:^
    {
        int32_t oldestMessageId = 0;
        for (TGMessageModernConversationItem *item in _items)
        {
            if (![item isKindOfClass:[TGMessageModernConversationItem class]] || item->_message == nil)
                continue;
            int32_t mid = item->_message.mid;
            if (mid > 0 && (oldestMessageId == 0 || mid < oldestMessageId))
                oldestMessageId = mid;
        }
        
        TGDispatchOnMainThread(^
        {
            if (oldestMessageId == 0)
            {
                _ios6TopicLoadingAbove = false;
                _ios6TopicHasMoreAbove = false;
                TGModernConversationController *controller = self.controller;
                [controller setEnableAboveHistoryRequests:false];
            }
            else
            {
                [self _ios6LoadRepliesWithOffsetId:oldestMessageId initial:false];
            }
        });
    }];
}

- (void)loadMoreMessagesBelow
{
}

- (void)unloadMessagesAbove
{
}

- (void)unloadMessagesBelow
{
}

- (void)scheduleReadHistory
{
    if (self.previewMode)
        return;
    
    TGDispatchOnMainThread(^
    {
        TGModernConversationController *controller = self.controller;
        if (![controller canReadHistory])
            return;
        
        [TGModernConversationCompanion dispatchOnMessageQueue:^
        {
            int32_t maxMessageId = 0;
            for (TGMessageModernConversationItem *item in _items)
            {
                if (![item isKindOfClass:[TGMessageModernConversationItem class]] || item->_message == nil)
                    continue;
                if (item->_message.mid > 0)
                    maxMessageId = MAX(maxMessageId, item->_message.mid);
            }
            
            TGDispatchOnMainThread(^
            {
                [self _ios6ReadDiscussionUpTo:maxMessageId reason:@"visible"];
            });
        }];
    });
}

- (void)controllerCanReadHistoryUpdated
{
    [self scheduleReadHistory];
}

- (bool)_ios6MessageBelongsToTopic:(TGMessage *)message
{
    if (message == nil)
        return false;
    if (message.mid == _ios6TopicId)
        return true;
    
    id topicProperty = message.contentProperties[@"ios6ForumTopicId"];
    int32_t topicId = 0;
    if ([topicProperty isKindOfClass:[TGMessageForumTopicContentProperty class]])
        topicId = ((TGMessageForumTopicContentProperty *)topicProperty).topicId;
    else if ([topicProperty respondsToSelector:@selector(intValue)])
        topicId = [topicProperty intValue];
    if (topicId == _ios6TopicId)
        return true;
    
    if (_ios6TopicId == 1 && topicId == 0)
        return true;
    
    return false;
}

- (NSArray *)_ios6FilterMessages:(NSArray *)messages
{
    NSMutableArray *result = [[NSMutableArray alloc] init];
    for (TGMessage *message in messages)
    {
        if ([self _ios6MessageBelongsToTopic:message])
            [result addObject:message];
    }
    return result;
}

- (void)actionStageResourceDispatched:(NSString *)path resource:(id)resource arguments:(id)arguments
{
    NSString *messagesPath = [[NSString alloc] initWithFormat:@"/tg/conversation/(%lld)/messages", _conversationId];
    NSString *importantPath = [[NSString alloc] initWithFormat:@"/tg/conversation/(%lld)/importantMessages", _conversationId];
    NSString *unimportantPath = [[NSString alloc] initWithFormat:@"/tg/conversation/(%lld)/unimportantMessages", _conversationId];
    NSString *conversationPath = [[NSString alloc] initWithFormat:@"/tg/conversation/(%lld)/conversation", _conversationId];
    
    if ([path isEqualToString:messagesPath])
    {
        id object = [resource isKindOfClass:[SGraphObjectNode class]] ? ((SGraphObjectNode *)resource).object : resource;
        if ([object isKindOfClass:[NSArray class]])
        {
            NSArray *filtered = [self _ios6FilterMessages:object];
            if (filtered.count == 0)
                return;
            NSLog(@"FORUM thread.live peer=%lld topic=%d in=%d out=%d",
                  _conversationId, _ios6TopicId, (int)[(NSArray *)object count], (int)filtered.count);
            [super actionStageResourceDispatched:path
                                        resource:[[SGraphObjectNode alloc] initWithObject:filtered]
                                       arguments:arguments];
            [self scheduleReadHistory];
            return;
        }
    }
    else if ([path isEqualToString:importantPath] || [path isEqualToString:unimportantPath])
    {
        id object = [resource isKindOfClass:[SGraphObjectNode class]] ? ((SGraphObjectNode *)resource).object : resource;
        if ([object isKindOfClass:[NSDictionary class]])
        {
            NSArray *added = object[@"added"];
            NSArray *filtered = [added isKindOfClass:[NSArray class]] ? [self _ios6FilterMessages:added] : @[];
            if (filtered.count != 0)
            {
                NSLog(@"FORUM thread.live.channel peer=%lld topic=%d in=%d out=%d",
                      _conversationId, _ios6TopicId, (int)[added count], (int)filtered.count);
                [super actionStageResourceDispatched:messagesPath
                                            resource:[[SGraphObjectNode alloc] initWithObject:filtered]
                                           arguments:@{ @"treatIncomingAsUnread": @true }];
                [self scheduleReadHistory];
            }
        }
        return;
    }
    
    [super actionStageResourceDispatched:path resource:resource arguments:arguments];
    
    if ([path isEqualToString:conversationPath])
    {
        TGDispatchOnMainThread(^
        {
            [self _ios6ApplyTopicIdentity];
        });
    }
}

- (void)_setupOutgoingMessage:(TGMessage *)message
{
    [super _setupOutgoingMessage:message];
    
    NSMutableDictionary *properties = message.contentProperties != nil ? [message.contentProperties mutableCopy] : [[NSMutableDictionary alloc] init];
    properties[@"ios6ForumTopicId"] = [[TGMessageForumTopicContentProperty alloc] initWithTopicId:_ios6TopicId];
    message.contentProperties = properties;
    
    if (_ios6TopicId != 1 && message.mediaAttachments.count != 0)
    {
        NSMutableArray *filteredAttachments = [[NSMutableArray alloc] init];
        for (id attachment in message.mediaAttachments)
        {
            if ([attachment isKindOfClass:[TGReplyMessageMediaAttachment class]] &&
                ((TGReplyMessageMediaAttachment *)attachment).replyMessageId == _ios6TopicId)
                continue;
            [filteredAttachments addObject:attachment];
        }
        message.mediaAttachments = filteredAttachments;
    }
}

- (int32_t)_ios6EffectiveReplyMessageId:(int32_t)replyMessageId
{
    if (replyMessageId == 0)
    {
        replyMessageId = _ios6TopicId;
        if (replyMessageId == 1)
            return 0;
    }
    return replyMessageId;
}

- (NSArray *)_createPreparedMessagesFromFiles:(NSArray *)files asReplyToMessageId:(int32_t)replyMessageId
{
    return [super _createPreparedMessagesFromFiles:files asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId]];
}

- (NSArray *)_createPreparedForwardMessagesFromMessages:(NSArray *)messages
{
    NSArray *result = [super _createPreparedForwardMessagesFromMessages:messages];
    
    int32_t replyMessageId = [self _ios6EffectiveReplyMessageId:0];
    if (replyMessageId != 0)
    {
        TGMessage *replyMessage = [TGDatabaseInstance() loadMessageWithMid:replyMessageId peerId:_conversationId];
        if (replyMessage == nil)
        {
            replyMessage = [[TGMessage alloc] init];
            replyMessage.mid = replyMessageId;
            replyMessage.cid = _conversationId;
        }
        
        for (id message in result)
        {
            if ([message isKindOfClass:[TGPreparedForwardedMessage class]])
                [(TGPreparedForwardedMessage *)message setReplyMessage:replyMessage];
        }
    }
    return result;
}

- (void)controllerWantsToSendTextMessage:(NSString *)text entities:(NSArray *)entities asReplyToMessageId:(int32_t)replyMessageId withAttachedMessages:(NSArray *)withAttachedMessages completeGroups:(NSSet *)completeGroups disableLinkPreviews:(bool)disableLinkPreviews botContextResult:(TGBotContextResultAttachment *)botContextResult botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    int32_t effectiveReplyMessageId = [self _ios6EffectiveReplyMessageId:replyMessageId];
    NSLog(@"FORUM thread.send.text peer=%lld topic=%d reply=%d effective=%d",
          _conversationId, _ios6TopicId, replyMessageId, effectiveReplyMessageId);
    [super controllerWantsToSendTextMessage:text
                                   entities:entities
                        asReplyToMessageId:effectiveReplyMessageId
                       withAttachedMessages:withAttachedMessages
                             completeGroups:(effectiveReplyMessageId != 0 ? nil : completeGroups)
                       disableLinkPreviews:disableLinkPreviews
                            botContextResult:botContextResult
                              botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendMapWithLatitude:(double)latitude longitude:(double)longitude venue:(TGVenueAttachment *)venue period:(int32_t)period asReplyToMessageId:(int32_t)replyMessageId botContextResult:(TGBotContextResultAttachment *)botContextResult botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendMapWithLatitude:latitude longitude:longitude venue:venue period:period asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] botContextResult:botContextResult botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendImagesWithDescriptions:(NSArray *)imageDescriptions asReplyToMessageId:(int32_t)replyMessageId botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendImagesWithDescriptions:imageDescriptions asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendLocalVideoWithTempFilePath:(NSString *)tempVideoFilePath fileSize:(int32_t)fileSize previewImage:(UIImage *)previewImage duration:(NSTimeInterval)duration dimensions:(CGSize)dimensions caption:(NSString *)caption entities:(NSArray *)entities assetUrl:(NSString *)assetUrl liveUploadData:(TGLiveUploadActorData *)liveUploadData asReplyToMessageId:(int32_t)replyMessageId botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendLocalVideoWithTempFilePath:tempVideoFilePath fileSize:fileSize previewImage:previewImage duration:duration dimensions:dimensions caption:caption entities:entities assetUrl:assetUrl liveUploadData:liveUploadData asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendDocumentWithTempFileUrl:(NSURL *)tempFileUrl fileName:(NSString *)fileName mimeType:(NSString *)mimeType asReplyToMessageId:(int32_t)replyMessageId
{
    [super controllerWantsToSendDocumentWithTempFileUrl:tempFileUrl fileName:fileName mimeType:mimeType asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId]];
}

- (void)controllerWantsToSendDocumentsWithDescriptions:(NSArray *)descriptions asReplyToMessageId:(int32_t)replyMessageId
{
    [super controllerWantsToSendDocumentsWithDescriptions:descriptions asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId]];
}

- (void)controllerWantsToSendRemoteDocument:(TGDocumentMediaAttachment *)document asReplyToMessageId:(int32_t)replyMessageId text:(NSString *)text entities:(NSArray *)entities botContextResult:(TGBotContextResultAttachment *)botContextResult botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendRemoteDocument:document asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] text:text entities:entities botContextResult:botContextResult botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendRemoteImage:(TGImageMediaAttachment *)image text:(NSString *)text entities:(NSArray *)entities asReplyToMessageId:(int32_t)replyMessageId botContextResult:(TGBotContextResultAttachment *)botContextResult botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendRemoteImage:image text:text entities:entities asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] botContextResult:botContextResult botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendCloudDocumentsWithDescriptions:(NSArray *)descriptions asReplyToMessageId:(int32_t)replyMessageId
{
    [super controllerWantsToSendCloudDocumentsWithDescriptions:descriptions asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId]];
}

- (void)controllerWantsToSendLocalAudioWithDataItem:(TGDataItem *)dataItem duration:(NSTimeInterval)duration liveData:(TGLiveUploadActorData *)liveData waveform:(TGAudioWaveform *)waveform asReplyToMessageId:(int32_t)replyMessageId botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendLocalAudioWithDataItem:dataItem duration:duration liveData:liveData waveform:waveform asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendRemoteVideoWithMedia:(TGVideoMediaAttachment *)media asReplyToMessageId:(int32_t)replyMessageId text:(NSString *)text entities:(NSArray *)entities botContextResult:(TGBotContextResultAttachment *)botContextResult botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendRemoteVideoWithMedia:media asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] text:text entities:entities botContextResult:botContextResult botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendContact:(TGUser *)contactUser asReplyToMessageId:(int32_t)replyMessageId botContextResult:(TGBotContextResultAttachment *)botContextResult botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendContact:contactUser asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] botContextResult:botContextResult botReplyMarkup:botReplyMarkup];
}

- (void)controllerWantsToSendGame:(TGGameMediaAttachment *)gameMedia asReplyToMessageId:(int32_t)replyMessageId botContextResult:(TGBotContextResultAttachment *)botContextResult botReplyMarkup:(TGBotReplyMarkup *)botReplyMarkup
{
    [super controllerWantsToSendGame:gameMedia asReplyToMessageId:[self _ios6EffectiveReplyMessageId:replyMessageId] botContextResult:botContextResult botReplyMarkup:botReplyMarkup];
}

@end
