#import "TGInterfaceManager.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import "TGAppDelegate.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"

#import "TGTelegraph.h"

#import "TGDatabase.h"

#import "TGLinearProgressView.h"

#import "TGModernConversationController.h"
#import "TGGroupModernConversationCompanion.h"
#import "TGPrivateModernConversationCompanion.h"
#import "TGSecretModernConversationCompanion.h"
#import "TGChannelConversationCompanion.h"

#import "TGTelegraphUserInfoController.h"
#import "TGSecretChatUserInfoController.h"
#import "TGPhonebookUserInfoController.h"
#import "TGBotUserInfoController.h"

#import "TGGenericPeerMediaListModel.h"
#import "TGModernMediaListController.h"

#import "TGNotificationController.h"

#import "TGSharedMediaController.h"
#import "TGEmbedPIPController.h"

#import "TGHashtagOverviewController.h"

#import "TGCustomAlertView.h"

#import "TGCallSession.h"
#import "TGCallController.h"
#import "TGCallStatusBarView.h"
#import "TGCallAlertView.h"
#import "TGCallUtils.h"

#import "TGCallRatingView.h"

#import "TGMusicPlayerController.h"

#import "TGAdminLogConversationCompanion.h"
#import "TGFeedConversationCompanion.h"

#import "TGLegacyComponentsContext.h"

#import "TGPresentation.h"

#import "TGIOS6ForumTopicsController.h"
#import "TGIOS6ForumTopicConversationCompanion.h"
#import "TGTopicsSignals.h"
#import "TGIOS6GetChannelsRpc.h"
#import "TGIOS6GetDiscussionMessageRpc.h"

#import "../legacy/TL/TL/TLChat.h"
#import "../legacy/TL/TL/TLInputChannel.h"
#import "../legacy/TL/TL/TLInputPeer.h"
#import "../legacy/TL/TL/TLMessage.h"
#import "../legacy/TL/TL/TLmessages_Chats.h"

#import "TGUserDataRequestBuilder.h"
#import "TGConversation+Telegraph.h"
#import "TGMessage+Telegraph.h"

@interface TGInterfaceManager ()
{
    TGNotificationController *_notificationController;
    SMetaDisposable *_incomingCallsDisposable;
    
    SPipe *_conversationControllerPipe;
    SPipe *_callControllerPipe;
    
    TGModernConversationController *_feedContr;
}

@property (nonatomic, strong) UIWindow *preloadWindow;

@end

@implementation TGInterfaceManager

@synthesize actionHandle = _actionHandle;

@synthesize preloadWindow = _preloadWindow;

+ (TGInterfaceManager *)instance
{
    static TGInterfaceManager *singleton = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        singleton = [[TGInterfaceManager alloc] init];
    });
    return singleton;
}

- (id)init
{
    self = [super init];
    if (self != nil)
    {
        _actionHandle = [[ASHandle alloc] initWithDelegate:self releaseOnMainThread:false];
        _conversationControllerPipe = [[SPipe alloc] init];
        _callControllerPipe = [[SPipe alloc] init];
        
//        TGDispatchAfter(3.0, dispatch_get_main_queue(), ^{
//            TGModernConversationController *conversationController = [[TGModernConversationController alloc] init];
//            conversationController.presentation = TGPresentation.current;
//            
//            TGFeedConversationCompanion *companion = [[TGFeedConversationCompanion alloc] init];
//            conversationController.companion = companion;
//            
//            [conversationController.companion bindController:conversationController];
//            
//            //conversationController.shouldIgnoreAppearAnimationOnce = !animated;
//            _feedContr = conversationController;
//        });
    }
    return self;
}

- (void)dealloc
{
    [_actionHandle reset];
    [ActionStageInstance() removeWatcher:self];
}

- (void)preload
{
}

- (void)navigateToConversationWithId:(int64_t)conversationId conversation:(TGConversation *)conversation
{
    [self navigateToConversationWithId:conversationId conversation:conversation performActions:nil animated:true];
}

- (void)navigateToConversationWithId:(int64_t)conversationId conversation:(TGConversation *)conversation animated:(bool)animated
{
    [self navigateToConversationWithId:conversationId conversation:conversation performActions:nil animated:animated];
}

- (void)navigateToConversationWithId:(int64_t)conversationId conversation:(TGConversation *)conversation performActions:(NSDictionary *)performActions
{
    [self navigateToConversationWithId:conversationId conversation:conversation performActions:performActions animated:true];
}

- (void)navigateToConversationWithId:(int64_t)conversationId conversation:(TGConversation *)conversation performActions:(NSDictionary *)performActions animated:(bool)animated
{
    [self navigateToConversationWithId:conversationId conversation:conversation performActions:performActions atMessage:nil clearStack:true openKeyboard:false canOpenKeyboardWhileInTransition:false animated:animated];
}

- (void)navigateToConversationWithId:(int64_t)conversationId conversation:(TGConversation *)__unused conversation performActions:(NSDictionary *)performActions atMessage:(NSDictionary *)atMessage clearStack:(bool)clearStack openKeyboard:(bool)openKeyboard canOpenKeyboardWhileInTransition:(bool)canOpenKeyboardWhileInTransition animated:(bool)animated
{
    if (TGPeerIdIsAd(conversationId)) {
        conversationId = TGPeerIdFromChannelId(TGAdIdFromPeerId(conversationId));
        
        NSData *data = [TGDatabaseInstance() customProperty:@"didDisplayProxyAdNotice"];
        if (data.length == 0) {
            int8_t one = 1;
            [TGDatabaseInstance() setCustomProperty:@"didDisplayProxyAdNotice" value:[NSData dataWithBytes:&one length:1]];
            [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"DialogList.AdNoticeAlert") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:^(__unused bool okButtonPressed) {
                [[TGInterfaceManager instance] navigateToConversationWithId:conversationId conversation:conversation performActions:performActions atMessage:atMessage clearStack:clearStack openKeyboard:openKeyboard canOpenKeyboardWhileInTransition:canOpenKeyboardWhileInTransition animated:animated];
            }];
        }
    }
    
    [self navigateToConversationWithId:conversationId conversation:conversation performActions:performActions atMessage:atMessage clearStack:clearStack openKeyboard:openKeyboard canOpenKeyboardWhileInTransition:canOpenKeyboardWhileInTransition navigationController:nil selectChat:true animated:animated];
}

- (void)navigateToConversationWithId:(int64_t)conversationId conversation:(TGConversation *)conversation performActions:(NSDictionary *)performActions atMessage:(NSDictionary *)atMessage clearStack:(bool)clearStack openKeyboard:(bool)openKeyboard canOpenKeyboardWhileInTransition:(bool)canOpenKeyboardWhileInTransition navigationController:(TGNavigationController *)navigationController animated:(bool)animated
{
       [self navigateToConversationWithId:conversationId conversation:conversation performActions:performActions atMessage:atMessage clearStack:clearStack openKeyboard:openKeyboard canOpenKeyboardWhileInTransition:canOpenKeyboardWhileInTransition navigationController:navigationController selectChat:true animated:animated];
}

- (void)navigateToConversationWithId:(int64_t)conversationId conversation:(TGConversation *)conversation performActions:(NSDictionary *)performActions atMessage:(NSDictionary *)atMessage clearStack:(bool)clearStack openKeyboard:(bool)openKeyboard canOpenKeyboardWhileInTransition:(bool)canOpenKeyboardWhileInTransition navigationController:(TGNavigationController *)navigationController selectChat:(bool)selectChat animated:(bool)animated
{
    int32_t requestedForumTopicId = [performActions[@"ios6ForumTopicId"] intValue];
    int32_t requestedForumTopicTopMessageId = [performActions[@"ios6ForumTopicTopMessageId"] intValue];
    NSString *requestedForumTopicTitle = [performActions[@"ios6ForumTopicTitle"] isKindOfClass:[NSString class]] ? performActions[@"ios6ForumTopicTitle"] : nil;
    bool forceForumTopicPicker = [performActions[@"ios6ForceForumTopicPicker"] boolValue];
    
    NSLog(@"NAV enter peer=%lld channel=%d actions=%@ atMessage=%d openKeyboard=%d", conversationId, TGPeerIdIsChannel(conversationId), performActions != nil ? performActions.allKeys : @[], atMessage != nil, openKeyboard);
    
    if (selectChat)
        [TGAppDelegateInstance.rootController.dialogListController selectConversationWithId:conversationId];
    
    [self dismissBannerForConversationId:conversationId];
    
    TGModernConversationController *conversationController = nil;
    
    NSArray *viewControllers = navigationController ? navigationController.viewControllers : TGAppDelegateInstance.rootController.viewControllers;
    for (UIViewController *viewController in viewControllers)
    {
        if ([viewController isKindOfClass:[TGModernConversationController class]])
        {
            TGModernConversationController *existingConversationController = (TGModernConversationController *)viewController;
            id companion = existingConversationController.companion;
            if ([companion isKindOfClass:[TGGenericModernConversationCompanion class]])
            {
                if (((TGGenericModernConversationCompanion *)companion).conversationId == conversationId)
                {
                    bool forumTopicMatches = false;
                    if (requestedForumTopicId != 0)
                    {
                        if ([companion isKindOfClass:[TGIOS6ForumTopicConversationCompanion class]] && [(TGIOS6ForumTopicConversationCompanion *)companion forumTopicId] == requestedForumTopicId)
                            forumTopicMatches = true;
                    }
                    else
                    {
                        if (![companion isKindOfClass:[TGIOS6ForumTopicConversationCompanion class]])
                            forumTopicMatches = true;
                    }
                    if (forumTopicMatches)
                    {
                        conversationController = existingConversationController;
                        break;
                    }
                }
            }
        }
    }
    
    if (navigationController == nil && [TGAppDelegateInstance.rootController.presentedViewController isKindOfClass:[TGHashtagOverviewController class]])
    {
        navigationController = (TGHashtagOverviewController *)TGAppDelegateInstance.rootController.presentedViewController;
    }
    
    if (conversationController == nil || (atMessage[@"mid"] != nil && ![atMessage[@"openMedia"] boolValue] && ![atMessage[@"useExisting"] boolValue]))
    {
        int conversationUnreadCount = [TGDatabaseInstance() unreadCountForConversation:conversationId];
        int globalUnreadCount = [TGDatabaseInstance() cachedUnreadCount];
        
        conversationController = [[TGModernConversationController alloc] init];
        conversationController.presentation = TGPresentation.current;
        conversationController.shouldOpenKeyboardOnce = openKeyboard;
        conversationController.canOpenKeyboardWhileInTransition = canOpenKeyboardWhileInTransition;
        conversationController.willChangeDim = ^(bool dim, UIView *keyboardSnapshotView, bool restoringFocus)
        {
            if (TGAppDelegateInstance.rootController.currentSizeClass == UIUserInterfaceSizeClassRegular)
                [TGAppDelegateInstance.rootController.dialogListController setDimmed:dim animated:true keyboardSnapshot:keyboardSnapshotView restoringFocus:restoringFocus];
        };
        
        if (TGPeerIdIsChannel(conversationId))
        {
            bool forumResolvedOverride = [performActions[@"ios6ForumResolved"] boolValue];
            bool forumResolvedIsForum = [performActions[@"ios6ForumResolvedIsForum"] boolValue];
            
            TGConversation *providedConversation = conversation;
            TGConversation *databaseConversation = nil;
            if (providedConversation != nil && providedConversation.conversationId == conversationId)
                databaseConversation = providedConversation;
            else
                databaseConversation = [TGDatabaseInstance() loadChannels:@[@(conversationId)]][@(conversationId)];
            if (databaseConversation == nil)
            {
                // The channel table did not have it. The conversation list table
                // usually still does, and a row from there is enough to open the
                // chat.
                databaseConversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
            }
            if (forumResolvedOverride && providedConversation != nil && providedConversation.conversationId == conversationId)
                conversation = providedConversation;
            else
                conversation = databaseConversation;
            
            NSLog(@"NAV channel.loaded peer=%lld db=%d provided=%d override=%d flags=0x%llx", conversationId, databaseConversation != nil, providedConversation != nil, forumResolvedOverride, conversation.flags);

            if (conversation == nil)
            {
                // Every other branch below falls back to a placeholder
                // conversation when the load fails; this one used to leave
                // companion unset and push the controller anyway, which produced
                // a chat that is simply dead — no messages, no input, nothing to
                // explain it. A channel cannot be reconstructed from its id
                // alone, so stop here and say so instead.
                TGLog(@"[TGInterfaceManager] no stored conversation for channel %lld, refusing to open an empty controller", conversationId);

                if (!navigationController)
                    [TGAppDelegateInstance.rootController.dialogListController selectConversationWithId:0];

                [TGCustomAlertView presentAlertWithTitle:nil message:TGLocalized(@"Legacy.ConversationOpenFailed") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];

                return;
            }

            if (conversation.hasExplicitContent) {
                if (!navigationController)
                    [TGAppDelegateInstance.rootController.dialogListController selectConversationWithId:0];

                [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"ExplicitContent.AlertTitle") message:conversation.restrictionReason.length == 0 ? TGLocalized(@"ExplicitContent.AlertChannel") : [self explicitContentReason:conversation.restrictionReason] cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];

                return;
            }
            
            bool registryForum = [TGTopicsSignals isForumChannelId:-(int32_t)conversationId];
            bool forumKnown = false;
            bool cachedForum = false;
            if (forumResolvedOverride)
            {
                forumKnown = true;
                cachedForum = forumResolvedIsForum;
            }
            else
            {
                int64_t conversationFlags = conversation.flags;
                forumKnown = registryForum || (conversationFlags & TGConversationFlagForumKnown) != 0;
                cachedForum = (conversationFlags & TGConversationFlagIsForum) != 0;
            }
            
            bool skipForumTopics = [performActions[@"ios6SkipForumTopics"] boolValue];
            
            NSUInteger internalActionCount = 0;
            if (performActions[@"ios6SkipForumTopics"] != nil)
                internalActionCount++;
            if (performActions[@"ios6ForumResolved"] != nil)
                internalActionCount++;
            if (performActions[@"ios6ForumResolvedIsForum"] != nil)
                internalActionCount++;
            if (performActions[@"ios6ForumTopicId"] != nil)
                internalActionCount++;
            if (performActions[@"ios6ForumTopicTopMessageId"] != nil)
                internalActionCount++;
            if (performActions[@"ios6ForumTopicTitle"] != nil)
                internalActionCount++;
            if (performActions[@"ios6ForceForumTopicPicker"] != nil)
                internalActionCount++;
            if (performActions[@"ios6DiscussionThread"] != nil)
                internalActionCount++;
            bool hasExplicitConversationAction = openKeyboard || atMessage != nil || performActions.count > internalActionCount;
            
            NSLog(@"NAV channel.route peer=%lld known=%d forum=%d skip=%d explicit=%d forceTopic=%d flags=0x%llx", conversationId, forumKnown, registryForum || cachedForum, skipForumTopics, hasExplicitConversationAction, forceForumTopicPicker, conversation.flags);
            
            if (!skipForumTopics)
            {
                if (conversation.isChannelGroup && !forumKnown && (!hasExplicitConversationAction || forceForumTopicPicker))
                {
                    TLInputPeer *metadataPeer = [TGTelegraphInstance createInputPeerForConversation:conversation.conversationId accessHash:conversation.accessHash];
                    if ([metadataPeer isKindOfClass:[TLInputPeer$inputPeerChannel class]])
                    {
                        TLInputPeer$inputPeerChannel *peerChannel = (TLInputPeer$inputPeerChannel *)metadataPeer;
                        TLInputChannel$inputChannel *inputChannel = [[TLInputChannel$inputChannel alloc] init];
                        inputChannel.channel_id = peerChannel.channel_id;
                        inputChannel.access_hash = peerChannel.access_hash;
                        
                        TGIOS6GetChannelsRpc *request = [[TGIOS6GetChannelsRpc alloc] init];
                        request.channels = @[inputChannel];
                        
                        NSLog(@"FORUM nav.resolveForum peer=%lld channel=%lld hash=%lld", conversationId, inputChannel.channel_id, inputChannel.access_hash);
                        
                        __weak TGInterfaceManager *weakSelf = self;
                        [[[[TGTelegramNetworking instance] requestSignal:request] deliverOn:[SQueue mainQueue]] startWithNext:^(TLmessages_Chats *result)
                        {
                            __strong TGInterfaceManager *strongSelf = weakSelf;
                            if (strongSelf == nil)
                                return;
                            
                            TGConversation *freshConversation = nil;
                            if ([result.chats isKindOfClass:[NSArray class]] && result.chats.count != 0)
                                freshConversation = [[TGConversation alloc] initWithTelegraphChatDesc:result.chats.firstObject];
                            
                            if (freshConversation != nil)
                            {
                                freshConversation.flags |= TGConversationFlagForumKnown;
                                [TGDatabaseInstance() updateChannels:@[freshConversation]];
                                
                                bool freshForum = (freshConversation.flags & TGConversationFlagIsForum) != 0;
                                NSLog(@"FORUM nav.resolved peer=%lld forum=%d flags=0x%llx", conversationId, freshForum, freshConversation.flags);
                                
                                NSMutableDictionary *resolvedActions = performActions != nil ? [performActions mutableCopy] : [[NSMutableDictionary alloc] init];
                                resolvedActions[@"ios6ForumResolved"] = @(YES);
                                resolvedActions[@"ios6ForumResolvedIsForum"] = @(freshForum);
                                
                                [strongSelf navigateToConversationWithId:conversationId conversation:freshConversation performActions:resolvedActions atMessage:atMessage clearStack:clearStack openKeyboard:openKeyboard canOpenKeyboardWhileInTransition:canOpenKeyboardWhileInTransition navigationController:navigationController selectChat:selectChat animated:animated];
                                return;
                            }
                            
                            NSLog(@"FORUM nav.resolveEmpty peer=%lld -> normal chat", conversationId);
                            NSMutableDictionary *fallbackActions = performActions != nil ? [performActions mutableCopy] : [[NSMutableDictionary alloc] init];
                            fallbackActions[@"ios6SkipForumTopics"] = @(YES);
                            [strongSelf navigateToConversationWithId:conversationId conversation:conversation performActions:fallbackActions atMessage:atMessage clearStack:clearStack openKeyboard:openKeyboard canOpenKeyboardWhileInTransition:canOpenKeyboardWhileInTransition navigationController:navigationController selectChat:selectChat animated:animated];
                        } error:^(__unused id error)
                        {
                            __strong TGInterfaceManager *strongSelf = weakSelf;
                            if (strongSelf == nil)
                                return;
                            
                            NSLog(@"FORUM nav.resolveError peer=%lld -> normal chat", conversationId);
                            NSMutableDictionary *fallbackActions = performActions != nil ? [performActions mutableCopy] : [[NSMutableDictionary alloc] init];
                            fallbackActions[@"ios6SkipForumTopics"] = @(YES);
                            [strongSelf navigateToConversationWithId:conversationId conversation:conversation performActions:fallbackActions atMessage:atMessage clearStack:clearStack openKeyboard:openKeyboard canOpenKeyboardWhileInTransition:canOpenKeyboardWhileInTransition navigationController:navigationController selectChat:selectChat animated:animated];
                        } completed:nil];
                        return;
                    }
                }
                
                if (conversation.isChannelGroup && forumKnown && cachedForum && (!hasExplicitConversationAction || forceForumTopicPicker))
                {
                    NSLog(@"FORUM nav.openTopics peer=%lld forumKnown=%d cachedForum=%d force=%d flags=0x%llx", conversationId, forumKnown, cachedForum, forceForumTopicPicker, conversation.flags);
                    
                    NSDictionary *pendingActions = forceForumTopicPicker ? performActions : nil;
                    TGIOS6ForumTopicsController *topicsController = [[TGIOS6ForumTopicsController alloc] initWithConversation:conversation pendingActions:pendingActions];
                    if (navigationController != nil)
                        [navigationController pushViewController:topicsController animated:animated];
                    else if (clearStack)
                        [TGAppDelegateInstance.rootController replaceContentController:topicsController];
                    else
                        [TGAppDelegateInstance.rootController pushContentController:topicsController];
                    return;
                }
            }
            
            TGChannelConversationCompanion *companion = nil;
            if (requestedForumTopicId != 0)
            {
                NSLog(@"FORUM thread.native.open peer=%lld topic=%d top=%d title=%@", conversationId, requestedForumTopicId, requestedForumTopicTopMessageId, requestedForumTopicTitle);
                TGIOS6ForumTopicConversationCompanion *topicCompanion = [[TGIOS6ForumTopicConversationCompanion alloc] initWithConversation:conversation userActivities:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId] topicId:requestedForumTopicId topMessageId:requestedForumTopicTopMessageId title:requestedForumTopicTitle];
                [topicCompanion setDiscussionThread:[performActions[@"ios6DiscussionThread"] boolValue]];
                if ([performActions[@"ios6DiscussionRootMessage"] isKindOfClass:[TGMessage class]])
                    [topicCompanion setDiscussionRootMessage:performActions[@"ios6DiscussionRootMessage"]];
                companion = topicCompanion;
            }
            else
            {
                NSLog(@"NAV channel.openNormal peer=%lld title=%@", conversationId, conversation.chatTitle);
                companion = [[TGChannelConversationCompanion alloc] initWithConversation:conversation userActivities:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId]];
                if (atMessage != nil)
                    [companion setPreferredInitialMessagePositioning:[atMessage[@"mid"] intValue] peerId:[atMessage[@"peerId"] longLongValue] groupedSingle:[atMessage[@"groupedSingle"] boolValue] pipLocation:atMessage[@"pipLocation"]];
            }
            [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
            [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
            conversationController.companion = companion;
        }
        else if (conversationId <= INT_MIN)
        {
            int64_t encryptedConversationId = [TGDatabaseInstance() encryptedConversationIdForPeerId:conversationId];
            int64_t accessHash = [TGDatabaseInstance() encryptedConversationAccessHash:conversationId];
            int32_t uid = [TGDatabaseInstance() encryptedParticipantIdForConversationId:conversationId];
            TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
            TGSecretModernConversationCompanion *companion = [[TGSecretModernConversationCompanion alloc] initWithConversation:conversation encryptedConversationId:encryptedConversationId accessHash:accessHash uid:uid activity:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId][@(uid)] mayHaveUnreadMessages:conversationUnreadCount != 0];
            if (atMessage != nil)
                [companion setPreferredInitialMessagePositioning:[atMessage[@"mid"] intValue] peerId:[atMessage[@"peerId"] longLongValue] groupedSingle:[atMessage[@"groupedSingle"] boolValue] pipLocation:atMessage[@"pipLocation"]];
            [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
            [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
            conversationController.companion = companion;
        }
        else if (conversationId < 0)
        {
            TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
            if (conversation == nil) {
                conversation = [[TGConversation alloc] initWithConversationId:conversationId unreadCount:0 serviceUnreadCount:0];
            }
            TGGroupModernConversationCompanion *companion = [[TGGroupModernConversationCompanion alloc] initWithConversation:conversation userActivities:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId] mayHaveUnreadMessages:conversationUnreadCount != 0];
            if (atMessage != nil)
                [companion setPreferredInitialMessagePositioning:[atMessage[@"mid"] intValue] peerId:[atMessage[@"peerId"] longLongValue] groupedSingle:[atMessage[@"groupedSingle"] boolValue] pipLocation:atMessage[@"pipLocation"]];
            [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
            [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
            conversationController.companion = companion;
        }
        else
        {
            TGUser *user = [TGDatabaseInstance() loadUser:(int32_t)conversationId];
            if (user.hasExplicitContent) {
                if (!navigationController)
                    [TGAppDelegateInstance.rootController.dialogListController selectConversationWithId:0];
                
                [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"ExplicitContent.AlertTitle") message:user.restrictionReason.length == 0 ? TGLocalized(@"ExplicitContent.AlertUser") : [self explicitContentReason:user.restrictionReason] cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
                
                return;
            }
            
            TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
            if (conversation == nil) {
                conversation = [[TGConversation alloc] initWithConversationId:conversationId unreadCount:0 serviceUnreadCount:0];
            }
            TGPrivateModernConversationCompanion *companion = [[TGPrivateModernConversationCompanion alloc] initWithConversation:conversation activity:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId][@((int)conversationId)] mayHaveUnreadMessages:conversationUnreadCount != 0];
            companion.botStartPayload = performActions[@"botStartPayload"];
            companion.botContextPeerId = performActions[@"contextPeerId"];
            companion.botAutostartPayload = performActions[@"botAutostartPayload"];
            if (atMessage != nil)
                [companion setPreferredInitialMessagePositioning:[atMessage[@"mid"] intValue] peerId:[atMessage[@"peerId"] longLongValue] groupedSingle:[atMessage[@"groupedSingle"] boolValue] pipLocation:atMessage[@"pipLocation"]];
            [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
            [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
            conversationController.companion = companion;
        }
        
        ((TGGenericModernConversationCompanion *)conversationController.companion).replaceInitialText = performActions[@"replaceInitialText"];
        
        [conversationController.companion bindController:conversationController];
        
        conversationController.shouldIgnoreAppearAnimationOnce = !animated;
        if (performActions[@"text"] != nil) {
            [conversationController setInputText:performActions[@"text"] replace:[performActions[@"textReplace"] boolValue] selectRange:NSMakeRange(0, 0)];
        }
        
        if (performActions[@"shareLink"] != nil && ((NSDictionary *)performActions[@"shareLink"])[@"url"] != nil) {
            NSString *url = performActions[@"shareLink"][@"url"];
            NSString *text = performActions[@"shareLink"][@"text"];
            NSString *result = @"";
            NSRange textRange = NSMakeRange(0, 0);
            if (text.length != 0) {
                result = [[url stringByAppendingString:@"\n"] stringByAppendingString:text];
                textRange = NSMakeRange(url.length + 1, result.length - url.length - 1);
            } else {
                result = url;
            }
            [conversationController setInputText:result replace:true selectRange:textRange];
            conversationController.shouldOpenKeyboardOnce = true;
        }
        
        if (navigationController)
        {
            [navigationController pushViewController:conversationController animated:true];
        }
        else
        {
            if (clearStack) {
                [TGAppDelegateInstance.rootController replaceContentController:conversationController];
            } else {
                [TGAppDelegateInstance.rootController pushContentController:conversationController];
            }
        }
    
        __weak TGModernConversationController *weakController = conversationController;
        _conversationControllerPipe.sink(weakController);
    }
    else
    {
        if ([(NSArray *)performActions[@"forwardMessages"] count] != 0)
            [(TGGenericModernConversationCompanion *)conversationController.companion standaloneForwardMessages:performActions[@"forwardMessages"] completeGroups:performActions[@"completeGroups"]];
        
        if ([(NSArray *)performActions[@"sendMessages"] count] != 0)
            [(TGGenericModernConversationCompanion *)conversationController.companion standaloneSendMessages:performActions[@"sendMessages"]];
        
        if ([(NSArray *)performActions[@"sendFiles"] count] != 0)
            [(TGGenericModernConversationCompanion *)conversationController.companion standaloneSendFiles:performActions[@"sendFiles"]];
        
        if (performActions[@"text"] != nil) {
            [conversationController setInputText:performActions[@"text"] replace:[performActions[@"textReplace"] boolValue] selectRange:NSMakeRange(0, 0)];
        }
        
        if (performActions[@"shareLink"] != nil && ((NSDictionary *)performActions[@"shareLink"])[@"url"] != nil) {
            NSString *url = performActions[@"shareLink"][@"url"];
            NSString *text = performActions[@"shareLink"][@"text"];
            NSString *result = @"";
            NSRange textRange = NSMakeRange(0, 0);
            if (text.length != 0) {
                result = [[url stringByAppendingString:@"\n"] stringByAppendingString:text];
                textRange = NSMakeRange(url.length + 1, result.length - url.length - 1);
            } else {
                result = url;
            }
            [conversationController setInputText:result replace:true selectRange:textRange];
            conversationController.shouldOpenKeyboardOnce = true;
        }
        
        if (performActions[@"replaceInitialText"] != nil) {
            [conversationController setInputText:performActions[@"replaceInitialText"] replace:true selectRange:NSMakeRange(0, 0)];
            conversationController.shouldOpenKeyboardOnce = true;
        }
        
        if (performActions[@"botStartPayload"] != nil)
        {
            if ([conversationController.companion isKindOfClass:[TGPrivateModernConversationCompanion class]])
            {
                [(TGPrivateModernConversationCompanion *)conversationController.companion standaloneSendBotStartPayload:performActions[@"botStartPayload"]];
            }
        }
        
        bool dontPop = false;
        if ([atMessage[@"mid"] intValue] != 0)
        {
            int mid = [atMessage[@"mid"] intValue];
            
            [conversationController.companion navigateToMessageId:mid scrollBackMessageId:0 forceUnseenMention:false animated:true];
        
            if ([atMessage[@"openMedia"] boolValue])
            {
                if (atMessage[@"pipLocation"])
                {
                    dontPop = [conversationController openPIPSourceLocation:atMessage[@"pipLocation"]];
                }
                else
                {
                    [conversationController openMediaFromMessage:mid peerId:0 cancelPIP:false];
                }
            }
        }
        
        if (!dontPop)
            [TGAppDelegateInstance.rootController popToContentController:conversationController];
        
        if (openKeyboard)
            [conversationController openKeyboard];
    }
}

- (void)navigateToChannelLogWithConversation:(TGConversation *)conversation animated:(bool)animated {
    TGModernConversationController *conversationController = [[TGModernConversationController alloc] init];
    conversationController.presentation = TGPresentation.current;
    
    TGAdminLogConversationCompanion *companion = [[TGAdminLogConversationCompanion alloc] initWithConversation:conversation];
    conversationController.companion = companion;
    
    [conversationController.companion bindController:conversationController];
    
    conversationController.shouldIgnoreAppearAnimationOnce = !animated;
    
    [TGAppDelegateInstance.rootController pushContentController:conversationController];
    
    __weak TGModernConversationController *weakController = conversationController;
    _conversationControllerPipe.sink(weakController);
}

- (void)navigateToChannelsFeed:(int32_t)feedId animated:(bool)animated
{
    TGModernConversationController *conversationController = [self configuredFeedControllerWithId:feedId preview:false];
    conversationController.shouldIgnoreAppearAnimationOnce = !animated;
    
    [TGAppDelegateInstance.rootController pushContentController:conversationController];
    
    __weak TGModernConversationController *weakController = conversationController;
    _conversationControllerPipe.sink(weakController);
}

- (NSString *)explicitContentReason:(NSString *)text {
    NSRange range = [text rangeOfString:@":"];
    if (range.location != NSNotFound) {
        return [text substringFromIndex:range.location + range.length];
    } else {
        return text;
    }
}

- (TGModernConversationController *)configuredPreviewConversationControlerWithId:(int64_t)conversationId {
    return [self configuredConversationControlerWithId:conversationId performActions:nil preview:true];
}

- (TGModernConversationController *)configuredPreviewFeedControllerWithId:(int32_t)feedId
{
    return [self configuredFeedControllerWithId:feedId preview:true];
}

- (TGModernConversationController *)configuredFeedControllerWithId:(int32_t)feedId preview:(bool)preview
{
    int conversationUnreadCount = 0; //[TGDatabaseInstance() unreadCountForConversation:conversationId];
    int globalUnreadCount = [TGDatabaseInstance() cachedUnreadCount];
    
    TGModernConversationController *conversationController = [[TGModernConversationController alloc] init];
    conversationController.presentation = TGPresentation.current;
    
    TGFeed *feed = [TGDatabaseInstance() loadFeed:feedId];
    TGFeedConversationCompanion *companion = [[TGFeedConversationCompanion alloc] initWithFeed:feed];
    companion.previewMode = preview;
    [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
    conversationController.companion = companion;
    [conversationController.companion bindController:conversationController];
    
    return conversationController;
}

- (TGModernConversationController *)configuredConversationControlerWithId:(int64_t)conversationId performActions:(NSDictionary *)performActions preview:(bool)preview {
    if (TGPeerIdIsAd(conversationId)) {
        conversationId = TGPeerIdFromChannelId(TGAdIdFromPeerId(conversationId));
    }
    
    NSDictionary *atMessage = nil;
    
    int conversationUnreadCount = [TGDatabaseInstance() unreadCountForConversation:conversationId];
    int globalUnreadCount = [TGDatabaseInstance() cachedUnreadCount];
    
    TGModernConversationController *conversationController = [[TGModernConversationController alloc] init];
    conversationController.presentation = TGPresentation.current;
    conversationController.shouldOpenKeyboardOnce = false;
    conversationController.willChangeDim = ^(bool dim, UIView *keyboardSnapshotView, bool restoringFocus)
    {
        if (TGAppDelegateInstance.rootController.currentSizeClass == UIUserInterfaceSizeClassRegular)
            [TGAppDelegateInstance.rootController.dialogListController setDimmed:dim animated:true keyboardSnapshot:keyboardSnapshotView restoringFocus:restoringFocus];
    };
    
    TGConversation *conversation = nil;
    if (TGPeerIdIsChannel(conversationId))
    {
        conversation = [TGDatabaseInstance() loadChannels:@[@(conversationId)]][@(conversationId)];
        if (conversation != nil) {
            if (conversation.hasExplicitContent) {
                [TGAppDelegateInstance.rootController.dialogListController selectConversationWithId:0];
                
                [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"ExplicitContent.AlertTitle") message:conversation.restrictionReason.length == 0 ? TGLocalized(@"ExplicitContent.AlertChannel") : [self explicitContentReason:conversation.restrictionReason] cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
                
                return nil;
            }
            
            TGChannelConversationCompanion *companion = [[TGChannelConversationCompanion alloc] initWithConversation:conversation userActivities:nil];
            companion.previewMode = preview;
            [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
            [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
            conversationController.companion = companion;
        }
    }
    else if (conversationId <= INT_MIN)
    {
        int64_t encryptedConversationId = [TGDatabaseInstance() encryptedConversationIdForPeerId:conversationId];
        int64_t accessHash = [TGDatabaseInstance() encryptedConversationAccessHash:conversationId];
        int32_t uid = [TGDatabaseInstance() encryptedParticipantIdForConversationId:conversationId];
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
        if (conversation == nil) {
            conversation = [[TGConversation alloc] initWithConversationId:conversationId unreadCount:0 serviceUnreadCount:0];
        }
        TGSecretModernConversationCompanion *companion = [[TGSecretModernConversationCompanion alloc] initWithConversation:conversation encryptedConversationId:encryptedConversationId accessHash:accessHash uid:uid activity:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId][@(uid)] mayHaveUnreadMessages:conversationUnreadCount != 0];
        companion.previewMode = preview;
        if (atMessage != nil)
            [companion setPreferredInitialMessagePositioning:[atMessage[@"mid"] intValue] peerId:[atMessage[@"peerId"] longLongValue] groupedSingle:[atMessage[@"groupedSingle"] boolValue] pipLocation:atMessage[@"pipLocation"]];
        [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
        [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
        conversationController.companion = companion;
    }
    else if (conversationId < 0)
    {
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
        if (conversation == nil) {
            conversation = [[TGConversation alloc] initWithConversationId:conversationId unreadCount:0 serviceUnreadCount:0];
        }
        TGGroupModernConversationCompanion *companion = [[TGGroupModernConversationCompanion alloc] initWithConversation:conversation userActivities:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId] mayHaveUnreadMessages:conversationUnreadCount != 0];
        companion.previewMode = preview;
        if (atMessage != nil)
            [companion setPreferredInitialMessagePositioning:[atMessage[@"mid"] intValue] peerId:[atMessage[@"peerId"] longLongValue] groupedSingle:[atMessage[@"groupedSingle"] boolValue] pipLocation:atMessage[@"pipLocation"]];
        [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
        [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
        conversationController.companion = companion;
    }
    else
    {
        TGUser *user = [TGDatabaseInstance() loadUser:(int32_t)conversationId];
        if (user.hasExplicitContent) {
            [TGAppDelegateInstance.rootController.dialogListController selectConversationWithId:0];
            
            [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"ExplicitContent.AlertTitle") message:user.restrictionReason.length == 0 ? TGLocalized(@"ExplicitContent.AlertUser") : [self explicitContentReason:user.restrictionReason] cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
            
            return nil;
        }
        
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
        if (conversation == nil) {
            conversation = [[TGConversation alloc] initWithConversationId:conversationId unreadCount:0 serviceUnreadCount:0];
        }
        TGPrivateModernConversationCompanion *companion = [[TGPrivateModernConversationCompanion alloc] initWithConversation:conversation activity:[TGTelegraphInstance typingUserActivitiesInConversationFromMainThread:conversationId][@((int)conversationId)] mayHaveUnreadMessages:conversationUnreadCount != 0];
        companion.previewMode = preview;
        companion.botStartPayload = performActions[@"botStartPayload"];
        companion.botAutostartPayload = performActions[@"botAutostartPayload"];
        companion.botContextPeerId = performActions[@"contextPeerId"];
        if (atMessage != nil)
            [companion setPreferredInitialMessagePositioning:[atMessage[@"mid"] intValue] peerId:[atMessage[@"peerId"] longLongValue] groupedSingle:[atMessage[@"groupedSingle"] boolValue] pipLocation:atMessage[@"pipLocation"]];
        [companion setInitialMessagePayloadWithForwardMessages:performActions[@"forwardMessages"] initialCompleteGroups:performActions[@"completeGroups"] sendMessages:performActions[@"sendMessages"] sendFiles:performActions[@"sendFiles"]];
        [companion setOthersUnreadCount:MAX(globalUnreadCount - conversationUnreadCount, 0)];
        conversationController.companion = companion;
    }
    
    [conversationController.companion bindController:conversationController];
    
    conversationController.shouldIgnoreAppearAnimationOnce = true;
    
    return conversationController;
}

- (TGModernConversationController *)currentControllerWithPeerId:(int64_t)peerId
{
    for (UIViewController *viewController in TGAppDelegateInstance.rootController.viewControllers)
    {
        if ([viewController isKindOfClass:[TGModernConversationController class]])
        {
            TGModernConversationController *existingConversationController = (TGModernConversationController *)viewController;
            id companion = existingConversationController.companion;
            if ([companion isKindOfClass:[TGGenericModernConversationCompanion class]])
            {
                if (((TGGenericModernConversationCompanion *)companion).conversationId == peerId)
                    return existingConversationController;
            }
        }
    }
    
    return nil;
}

- (void)dismissConversation
{
    [TGAppDelegateInstance.rootController clearContentControllers];
    [TGAppDelegateInstance.rootController.dialogListController selectConversationWithId:0];
}

- (void)navigateToProfileOfUser:(int)uid
{
    [self navigateToProfileOfUser:uid preferNativeContactId:0];
}

- (void)navigateToProfileOfUser:(int)uid shareVCard:(void (^)())shareVCard
{
    TGUser *user = [TGDatabaseInstance() loadUser:uid];
    if (user.kind == TGUserKindBot || user.kind == TGUserKindSmartBot)
    {
        TGBotUserInfoController *userInfoController = [[TGBotUserInfoController alloc] initWithUid:uid sendCommand:nil];
        [TGAppDelegateInstance.rootController pushContentController:userInfoController];
    }
    else
    {
        TGTelegraphUserInfoController *userInfoController = [[TGTelegraphUserInfoController alloc] initWithUid:uid];
        userInfoController.shareVCard = shareVCard;
        [TGAppDelegateInstance.rootController pushContentController:userInfoController];
    }
}

- (void)navigateToProfileOfUser:(int)uid encryptedConversationId:(int64_t)encryptedConversationId
{
    [self navigateToProfileOfUser:uid preferNativeContactId:0 encryptedConversationId:encryptedConversationId callMessages:nil];
}

- (void)navigateToProfileOfUser:(int)uid callMessages:(NSArray *)callMessages
{
    [self navigateToProfileOfUser:uid preferNativeContactId:0 encryptedConversationId:0 callMessages:callMessages];
}

- (void)navigateToProfileOfUser:(int)uid preferNativeContactId:(int)preferNativeContactId
{
    [self navigateToProfileOfUser:uid preferNativeContactId:preferNativeContactId encryptedConversationId:0 callMessages:nil];
}

- (void)navigateToProfileOfUser:(int)uid preferNativeContactId:(int)__unused preferNativeContactId encryptedConversationId:(int64_t)encryptedConversationId callMessages:(NSArray *)callMessages
{
    void (^pushController)(TGViewController *) = ^(TGViewController *controller)
    {
        if ([TGAppDelegateInstance.rootController.presentedViewController isKindOfClass:[TGHashtagOverviewController class]])
        {
            [(TGHashtagOverviewController *)TGAppDelegateInstance.rootController.presentedViewController pushViewController:controller animated:true];
        }
        else
        {
            [TGAppDelegateInstance.rootController pushContentController:controller];
        }
    };
    
    if (encryptedConversationId == 0)
    {
        TGUser *user = [TGDatabaseInstance() loadUser:uid];
        
        if (user.kind == TGUserKindBot || user.kind == TGUserKindSmartBot)
        {
            TGBotUserInfoController *userInfoController = [[TGBotUserInfoController alloc] initWithUid:uid sendCommand:nil];
            pushController(userInfoController);
        }
        else
        {
            TGTelegraphUserInfoController *userInfoController = [[TGTelegraphUserInfoController alloc] initWithUid:uid callMessages:callMessages];
            pushController(userInfoController);
        }
    }
    else
    {
        TGSecretChatUserInfoController *secretChatInfoController = [[TGSecretChatUserInfoController alloc] initWithUid:uid encryptedConversationId:encryptedConversationId];
        pushController(secretChatInfoController);
    }
}

- (void)navigateToSharedMediaOfConversationWithId:(int64_t)conversationId mode:(int)mode atMessage:(NSDictionary *)__unused atMessage
{
    void (^pushController)(TGViewController *) = ^(TGViewController *controller)
    {
        if ([TGAppDelegateInstance.rootController.presentedViewController isKindOfClass:[TGHashtagOverviewController class]])
        {
            [(TGHashtagOverviewController *)TGAppDelegateInstance.rootController.presentedViewController pushViewController:controller animated:true];
        }
        else
        {
            [TGAppDelegateInstance.rootController pushContentController:controller];
        }
    };
    
    TGSharedMediaController *controller = nil;
    for (UIViewController *viewController in TGAppDelegateInstance.rootController.viewControllers)
    {
        if ([viewController isKindOfClass:[TGSharedMediaController class]])
        {
            TGSharedMediaController *existingController = (TGSharedMediaController *)viewController;
            if (existingController.peerId == conversationId)
            {
                controller = existingController;
                break;
            }
        }
    }

    if (controller != nil)
    {
        if (controller.mode != mode)
            [controller setMode:(TGSharedMediaControllerMode)mode];
    }
    else
    {
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
        controller = [[TGSharedMediaController alloc] initWithPeerId:conversation.conversationId accessHash:conversation.accessHash mode:(TGSharedMediaControllerMode)mode important:!conversation.isChannelGroup];
        pushController(controller);
    }
}

- (void)_initializeNotificationControllerIfNeeded
{
    if (_notificationController == nil)
    {
        _notificationController = [[TGNotificationController alloc] init];
        
        __weak TGInterfaceManager *weakSelf = self;
        void (^navigateBlock)(int64_t) = ^(int64_t conversationId)
        {
            __strong TGInterfaceManager *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            
            bool animated = true;
            if (TGAppDelegateInstance.rootController.presentedViewController != nil)
            {
                [TGAppDelegateInstance.rootController dismissViewControllerAnimated:true completion:nil];
                animated = false;
            }
            
            [self dismissMusicPlayer];
            
            for (UIWindow *window in [UIApplication sharedApplication].windows)
            {
                if ([window isKindOfClass:[TGOverlayControllerWindow class]] && window != _notificationController.window)
                {
                    TGOverlayController *controller = (TGOverlayController *)window.rootViewController;
                    if ([controller isKindOfClass:[TGCallController class]])
                    {
                        [(TGCallController *)controller minimize];
                    }
                    else
                    {
                        [controller dismiss];
                        animated = false;
                    }
                }
            }
            
            [strongSelf navigateToConversationWithId:conversationId conversation:nil animated:animated];
        };
        
        _notificationController.navigateToConversation = ^(int64_t conversationId)
        {
            __strong TGInterfaceManager *strongSelf = weakSelf;
            if (strongSelf == nil)
                return;
            
            if (TGAppDelegateInstance.contentWindow != nil)
                return;
            
            if (conversationId == 0)
                return;
            
            if (conversationId < 0)
            {
                if ([TGDatabaseInstance() loadConversationWithId:conversationId] == nil)
                    return;
            }
            
            UIView<TGPIPAblePlayerView> *playerView = [TGEmbedPIPController activeNonPIPPlayerView];
            if (playerView != nil)
            {
                [playerView switchToPictureInPicture];
                TGDispatchAfter(0.3, dispatch_get_main_queue(), ^
                {
                    navigateBlock(conversationId);
                });
            }
            else
            {
                navigateBlock(conversationId);
            }
        };
        
        _notificationController.willPlayAudioAttachment = ^
        {
            __strong TGInterfaceManager *strongSelf = weakSelf;
            if (strongSelf != nil)
                [strongSelf dismissMusicPlayer];
        };
    }
}

- (void)displayBannerIfNeeded:(TGMessage *)message conversationId:(int64_t)conversationId
{
    if (TGAppDelegateInstance.isDisplayingPasscodeWindow || !TGAppDelegateInstance.bannerEnabled || TGAppDelegateInstance.rootController.isSplitView)
        return;
    
    TGBotReplyMarkup *replyMarkup = message.replyMarkup;
    if (replyMarkup.isInline)
    {
        for (TGBotReplyMarkupRow *row in replyMarkup.rows)
        {
            for (TGBotReplyMarkupButton *button in row.buttons)
            {
                if ([button.action isKindOfClass:[TGBotReplyMarkupButtonActionSwitchInline class]])
                    return;
            }
        }
    }
    
    [ActionStageInstance() dispatchOnStageQueue:^
    {
        TGUser *user = nil;
        TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:conversationId];
        
        if (!conversation.isChannel || conversation.isChannelGroup)
            user = [TGDatabaseInstance() loadUser:(int)message.fromUid];
        
        if (conversationId > 0 || conversation != nil)
        {
            TGDispatchOnMainThread(^
            {
                if ([UIApplication sharedApplication] == nil || [UIApplication sharedApplication].applicationState != UIApplicationStateActive)
                    return;
                
                [self _initializeNotificationControllerIfNeeded];

                if ([_notificationController shouldDisplayNotificationForConversation:conversation])
                {
                    NSMutableDictionary *peers = [[NSMutableDictionary alloc] init];
                    if (user != nil)
                        peers[@"author"] = user;
                    
                    if (message.mediaAttachments.count != 0)
                    {
                        NSMutableArray *peerIds = [[NSMutableArray alloc] init];
                        for (TGMediaAttachment *attachment in message.mediaAttachments)
                        {
                            if (attachment.type == TGActionMediaAttachmentType)
                            {
                                TGActionMediaAttachment *actionAttachment = (TGActionMediaAttachment *)attachment;
                                switch (actionAttachment.actionType)
                                {
                                    case TGMessageActionChatAddMember:
                                    case TGMessageActionChatDeleteMember:
                                    {
                                        if (actionAttachment.actionData[@"uids"] != nil) {
                                            [peerIds addObjectsFromArray:actionAttachment.actionData[@"uids"]];
                                        } else if (actionAttachment.actionData[@"uid"] != nil) {
                                            NSNumber *nUid = [actionAttachment.actionData objectForKey:@"uid"];
                                            [peerIds addObject:nUid];
                                        }
                                        break;
                                    }
                                    default:
                                        break;
                                }
                            }
                            else if (attachment.type == TGReplyMessageMediaAttachmentType)
                            {
                                TGReplyMessageMediaAttachment *replyAttachment = (TGReplyMessageMediaAttachment *)attachment;
                                if (replyAttachment.replyMessage.fromUid != 0)
                                    [peerIds addObject:@(replyAttachment.replyMessage.fromUid)];
                            }
                            else if (attachment.type == TGForwardedMessageMediaAttachmentType)
                            {
                                TGForwardedMessageMediaAttachment *forwardAttachment = (TGForwardedMessageMediaAttachment *)attachment;
                                if (forwardAttachment.forwardPeerId != 0)
                                    [peerIds addObject:@(forwardAttachment.forwardPeerId)];
                            }
                            else if (attachment.type == TGContactMediaAttachmentType)
                            {
                                TGContactMediaAttachment *contactAttachment = (TGContactMediaAttachment *)attachment;
                                if (contactAttachment.uid != 0)
                                    [peerIds addObject:@(contactAttachment.uid)];
                            }
                        }
                        
                        for (NSNumber *peerIdValue in peerIds)
                        {
                            int64_t peerId = peerIdValue.longLongValue;
                            if (TGPeerIdIsChannel(peerId))
                            {
                                TGConversation *channel = [TGDatabaseInstance() loadConversationWithId:peerId];
                                if (channel != nil)
                                    peers[@(channel.conversationId)] = channel;
                            }
                            else
                            {
                                TGUser *user = [TGDatabaseInstance() loadUser:(int32_t)peerId];
                                if (user != nil)
                                    peers[@(user.uid)] = user;
                            }
                        }
                    }
                    
                    int32_t replyToMid = (TGPeerIdIsGroup(message.cid) || TGPeerIdIsChannel(message.cid)) ? message.mid : 0;
                    [_notificationController displayNotificationForConversation:conversation identifier:message.mid replyToMid:replyToMid duration:5.0 configure:^(TGNotificationContentView *view, bool *isRepliable, TGBotReplyMarkup **replyMarkup)
                    {
                       *isRepliable = (!conversation.isChannel || conversation.isChannelGroup) && (conversation.encryptedData == nil);
                       *replyMarkup = conversation.conversationId == 777000 && message.replyMarkup.isInline ? message.replyMarkup : nil;
                        [view configureWithMessage:message conversation:conversation peers:peers];
                    }];
                }
            });
        }
    }];
}

- (void)dismissBannerForConversationId:(int64_t)conversationId
{
    [_notificationController dismissNotificationsForConversationId:conversationId];
}

- (void)dismissAllBanners
{
    [_notificationController dismissAllNotifications];
}

- (void)displayHashtagOverview:(NSString *)hashtag conversationId:(int64_t)conversationId
{
    if (hashtag == nil || hashtag.length < 2)
        return;
    
    TGRootController *rootController = TGAppDelegateInstance.rootController;
    if ([rootController.presentedViewController isKindOfClass:[TGHashtagOverviewController class]])
    {
        if ([((TGHashtagOverviewController *)rootController.presentedViewController).query isEqualToString:hashtag])
        {
            return;
        }
        else
        {
            [(TGHashtagOverviewController *)rootController.presentedViewController setQuery:hashtag peerId:conversationId];
            return;
        }
    }
    
    TGHashtagOverviewController *hashtagController = [[TGHashtagOverviewController alloc] initWithQuery:hashtag peerId:conversationId];
    [TGAppDelegateInstance.rootController presentViewController:hashtagController animated:true completion:nil];
}

- (void)localizationUpdated
{
    [_notificationController localizationUpdated];
}

- (void)setupCallManager:(TGCallManager *)callManager
{
    if (_incomingCallsDisposable != nil)
        return;
    
    __weak TGInterfaceManager *weakSelf = self;
    _incomingCallsDisposable = [[SMetaDisposable alloc] init];
    [_incomingCallsDisposable setDisposable:[[[callManager incomingCallInternalIds] deliverOn:[SQueue mainQueue]] startWithNext:^(id next)
    {
        __strong TGInterfaceManager *strongSelf = weakSelf;
        if (strongSelf == nil || ![next respondsToSelector:@selector(intValue)])
            return;
        
        [strongSelf presentCallWithSessionInitializer:^TGCallSession *{
            return [TGTelegraphInstance.callManager sessionForIncomingCallWithInternalId:next];
        } completion:nil];
    }]];
}

- (void)callPeerWithId:(int64_t)peerId
{
    [self callPeerWithId:peerId completion:nil];
}

- (void)callPeerWithId:(int64_t)peerId completion:(void (^)(void))completion
{
    if (peerId == 0)
        return;
    
    if (![[[LegacyComponentsGlobals provider] accessChecker] checkMicrophoneAuthorizationStatusForIntent:TGMicrophoneAccessIntentCall alertDismissCompletion:nil])
        return;
    
    [TGCallController requestMicrophoneAccess:^(bool granted)
    {
        if (!granted)
            return;
        
        TGCallController *currentCallController = nil;
        for (TGOverlayControllerWindow *window in TGAppDelegateInstance.rootController.associatedWindowStack)
        {
            if ([window.rootViewController isKindOfClass:[TGCallController class]])
            {
                TGCallController *callController = (TGCallController *)window.rootViewController;
                if (callController.peerId == peerId)
                {
                    [callController presentController];
                    return;
                }
                
                currentCallController = callController;
            }
        }
        
        void (^actionBlock)(void) = ^
        {
            [self presentCallWithSessionInitializer:^TGCallSession *{
                return [TGTelegraphInstance.callManager sessionForOutgoingCallWithPeerId:peerId];
            } completion:completion];
        };
        
        if (currentCallController != nil)
        {
            TGUser *newUser = [TGDatabaseInstance() loadUser:(int)peerId];
            NSString *message = [NSString stringWithFormat:TGLocalized(@"Call.CallInProgressMessage"), currentCallController.peer.displayName, newUser.displayName];
           
            [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"Call.CallInProgressTitle") message:message cancelButtonTitle:TGLocalized(@"Common.No") okButtonTitle:TGLocalized(@"Common.Yes") completionBlock:^(bool okButtonPressed)
            {
                if (okButtonPressed)
                {
                    [[UIApplication sharedApplication] beginIgnoringInteractionEvents];
                    [currentCallController hangUpCallWithCompletion:^
                    {
                        actionBlock();
                        TGDispatchOnMainThread(^
                        {
                            [[UIApplication sharedApplication] endIgnoringInteractionEvents];
                        });
                    }];
                }
            }];
        }
        else
        {
            if ([TGCallUtils isOnPhoneCall])
            {
                [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"Call.ConnectionErrorTitle") message:TGLocalized(@"Call.PhoneCallInProgressMessage") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
            }
            else
            {
                actionBlock();
            }
        }
    }];
}

- (void)dismissAllCalls
{
    for (TGOverlayControllerWindow *window in TGAppDelegateInstance.rootController.associatedWindowStack)
    {
        if ([window.rootViewController isKindOfClass:[TGCallController class]])
        {
            TGCallController *callController = (TGCallController *)window.rootViewController;
            [callController hangUpCall];
        }
    }
}

- (bool)hasCallControllerInForeground
{
    for (TGOverlayControllerWindow *window in TGAppDelegateInstance.rootController.associatedWindowStack)
    {
        if ([window.rootViewController isKindOfClass:[TGCallController class]])
            return !window.hidden;
    }
    
    return false;
}

- (void)presentCallWithSessionInitializer:(TGCallSession *(^)(void))sessionInitializer completion:(void (^)(void))completion
{
    if (TGTelegraphInstance.musicPlayer != nil)
        [TGTelegraphInstance.musicPlayer controlPause];
    
    
    TGNetworkType networkType = TGTelegraphInstance.networkTypeManager.networkType;
    
    for (UIWindow *window in [UIApplication sharedApplication].windows)
    {
        if ([window.rootViewController isKindOfClass:[TGCallAlertViewController class]])
        {
            if ([window isKindOfClass:[TGOverlayControllerWindow class]])
                [(TGOverlayControllerWindow *)window dismiss];
        }
    }
    
    if (networkType == TGNetworkTypeNone)
    {
        [TGCustomAlertView presentAlertWithTitle:TGLocalized(@"Call.ConnectionErrorTitle") message:TGLocalized(@"Call.ConnectionErrorMessage") cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:nil completionBlock:nil];
    }
    else
    {
        TGCallSession *session = sessionInitializer();
        if (session == nil)
            return;
        
        TGCallController *controller = [[TGCallController alloc] initWithSession:session];
        if (completion != nil)
        {
            controller.onTransitionIn = ^
            {
                completion();
            };
        }
        
        TGCallControllerWindow *controllerWindow = [[TGCallControllerWindow alloc] initWithManager:[[TGLegacyComponentsContext shared] makeOverlayWindowManager] parentController:TGAppDelegateInstance.rootController contentController:controller];
        controllerWindow.hidden = false;
        
        if (!TGIsPad())
        {
            CGSize screenSize = TGScreenSize();
            controllerWindow.frame = CGRectMake(0, 0, screenSize.width, screenSize.height);
        }
        
        TGCallStatusBarView *statusBarView = TGAppDelegateInstance.rootController.callStatusBarView;
        [statusBarView setSignal:controller.callDuration];
        
        __weak TGCallController *weakController = controller;
        statusBarView.statusBarPressed = ^
        {
            __strong TGCallController *strongController = weakController;
            if (strongController != nil)
                [strongController presentController];
        };
        
        _callControllerPipe.sink(@true);
    }
}

- (void)maybeDisplayCallsTabAlert
{
    UIImageView *imageView = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"CallsTabBarInfo"]];
    [TGCallAlertView presentAlertWithTitle:TGLocalized(@"Calls.CallTabTitle") message:TGLocalized(@"Calls.CallTabDescription") customView:imageView cancelButtonTitle:TGLocalized(@"Calls.NotNow") doneButtonTitle:TGLocalized(@"Calls.AddTab") completionBlock:^(bool done)
    {
        TGAppDelegateInstance.showCallsTab = done;
        if (done)
            [TGAppDelegateInstance.rootController.mainTabsController setCallsHidden:false animated:true];
    }];
}

- (SSignal *)callControllerInForeground
{
    return _callControllerPipe.signalProducer();
}

- (void)dismissMusicPlayer
{
    for (UIViewController *controller in TGAppDelegateInstance.rootController.childViewControllers)
    {
        if ([controller isKindOfClass:[TGMusicPlayerController class]])
        {
            [(TGMusicPlayerController *)controller dismissAnimated:true];
            break;
        }
    }
}

- (SSignal *)messageVisibilitySignalWithConversationId:(int64_t)conversationId messageId:(int32_t)messageId peerId:(int64_t)peerId
{
    SSignal *initialConversationSignal = [[SSignal alloc] initWithGenerator:^id<SDisposable>(SSubscriber *subscriber)
    {
        TGModernConversationController *conversationController = nil;
        for (UIViewController *viewController in TGAppDelegateInstance.rootController.viewControllers)
        {
            if ([viewController isKindOfClass:[TGModernConversationController class]])
            {
                TGModernConversationController *existingConversationController = (TGModernConversationController *)viewController;
                id companion = existingConversationController.companion;
                if ([companion isKindOfClass:[TGGenericModernConversationCompanion class]])
                {
                    if (((TGGenericModernConversationCompanion *)companion).conversationId == conversationId)
                    {
                        conversationController = existingConversationController;
                        break;
                    }
                }
            }
        }
        if (conversationController.navigationController.viewControllers.lastObject != conversationController)
            conversationController = nil;
    
        [subscriber putNext:conversationController];
        [subscriber putCompletion];
        
        return nil;
    }];
    
    return [[[initialConversationSignal then:_conversationControllerPipe.signalProducer()] mapToSignal:^SSignal *(TGModernConversationController *controller)
    {
        if (controller != nil)
        {
            id companion = controller.companion;
            if ([companion isKindOfClass:[TGGenericModernConversationCompanion class]])
            {
                if (((TGGenericModernConversationCompanion *)companion).conversationId == conversationId)
                    return [controller messageVisiblitySignalForMessageId:messageId peerId:peerId];
            }
            return [SSignal single:@false];
        }
        else
        {
            return [SSignal single:@false];
        }
    }] deliverOn:[SQueue concurrentDefaultQueue]];
}

- (bool)isConversationVisible:(int64_t)conversationId
{
    NSArray *viewControllers = TGAppDelegateInstance.rootController.viewControllers;
    
    if (TGAppDelegateInstance.rootController.isSplitView)
    {
        for (UIViewController *viewController in viewControllers)
        {
            if (![viewController isKindOfClass:[TGModernConversationController class]])
                continue;
            
            id companion = ((TGModernConversationController *)viewController).companion;
            if (![companion isKindOfClass:[TGGenericModernConversationCompanion class]])
                continue;
            
            TGGenericModernConversationCompanion *genericCompanion = companion;
            if (([genericCompanion isKindOfClass:[TGFeedConversationCompanion class]] && TGPeerIdIsChannel(conversationId)) || genericCompanion.conversationId == conversationId)
                return true;
        }
        
        return false;
    }
    
    UIViewController *topController = viewControllers.lastObject;
    if ([topController isKindOfClass:[TGMenuSheetController class]] && viewControllers.count >= 3)
        topController = viewControllers[viewControllers.count - 2];
    
    if (![topController isKindOfClass:[TGModernConversationController class]])
        return false;
    
    id companion = ((TGModernConversationController *)topController).companion;
    if (![companion isKindOfClass:[TGGenericModernConversationCompanion class]])
        return false;
    
    TGGenericModernConversationCompanion *genericCompanion = companion;
    if ([genericCompanion isKindOfClass:[TGFeedConversationCompanion class]] && TGPeerIdIsChannel(conversationId))
        return true;
    
    return genericCompanion.conversationId == conversationId;
}

@end

@implementation TGInterfaceManager (ForumTopics)

- (void)navigateToForumTopic:(int32_t)topicId topMessage:(int32_t)topMessageId inChannelId:(int64_t)channelId
{
    if (channelId == 0 || topicId == 0)
    {
        NSLog(@"IOS6TOPIC navigate: invalid channel=%lld topicId=%d", channelId, topicId);
        return;
    }
    
    TGConversation *conversation = [TGDatabaseInstance() loadChannels:@[@(channelId)]][@(channelId)];
    if (conversation == nil)
        conversation = [TGDatabaseInstance() loadConversationWithId:channelId];
    if (conversation == nil)
    {
        NSLog(@"IOS6TOPIC navigate: no conversation for channel=%lld", channelId);
        return;
    }
    
    TGChannelConversationCompanion *companion = [[TGChannelConversationCompanion alloc] initWithConversation:conversation userActivities:nil];
    [companion setTopicId:topicId];
    
    TGModernConversationController *conversationController = [[TGModernConversationController alloc] init];
    conversationController.presentation = [TGPresentation current];
    conversationController.companion = companion;
    [companion bindController:conversationController];
    
    if (topMessageId != 0)
        [companion setPreferredInitialMessagePositioning:topMessageId peerId:channelId groupedSingle:false pipLocation:nil];
    
    if (TGAppDelegateInstance.rootController.navigationController != nil)
        [TGAppDelegateInstance.rootController.navigationController pushViewController:conversationController animated:true];
    else
        [TGAppDelegateInstance.rootController pushContentController:conversationController];
    
    NSLog(@"IOS6TOPIC navigate: channel=%lld topicId=%d topMsg=%d", channelId, topicId, topMessageId);
}

- (void)navigateToCommentsForChannelConversation:(TGConversation *)conversation messageId:(int32_t)messageId discussionChannelId:(int64_t)discussionChannelId navigationController:(TGNavigationController *)navigationController
{
    if (conversation == nil || messageId < 1 || !TGPeerIdIsChannel(conversation.conversationId))
        return;
    
    TLInputPeer *peer = [TGTelegraphInstance createInputPeerForConversation:conversation.conversationId accessHash:conversation.accessHash];
    if (peer == nil)
    {
        NSLog(@"COMMENTS open.invalidPeer source=%lld mid=%d", conversation.conversationId, messageId);
        return;
    }
    
    TGIOS6GetDiscussionMessageRpc *rpc = [[TGIOS6GetDiscussionMessageRpc alloc] init];
    rpc.peer = peer;
    rpc.messageId = messageId;
    
    NSLog(@"COMMENTS open.request source=%lld mid=%d expectedGroup=%lld", conversation.conversationId, messageId, discussionChannelId);
    
    __weak TGInterfaceManager *weakSelf = self;
    [[[[TGTelegramNetworking instance] requestSignal:rpc] deliverOn:[SQueue mainQueue]] startWithNext:^(NSDictionary *result)
    {
        __strong TGInterfaceManager *strongSelf = weakSelf;
        if (strongSelf == nil || ![result isKindOfClass:[NSDictionary class]])
            return;
        
        NSArray *users = [result[@"users"] isKindOfClass:[NSArray class]] ? result[@"users"] : @[];
        if (users.count != 0)
            [TGUserDataRequestBuilder executeUserDataUpdate:users];
        
        NSMutableArray *conversations = [[NSMutableArray alloc] init];
        TGConversation *discussionConversation = nil;
        int32_t expectedChannelId = discussionChannelId != 0 ? (int32_t)discussionChannelId : 0;
        
        NSArray *chats = [result[@"chats"] isKindOfClass:[NSArray class]] ? result[@"chats"] : @[];
        for (TLChat *chatDesc in chats)
        {
            TGConversation *candidate = [[TGConversation alloc] initWithTelegraphChatDesc:chatDesc];
            if (candidate == nil)
                continue;
            [conversations addObject:candidate];
            
            if (expectedChannelId != 0 && candidate.conversationId == TGPeerIdFromChannelId(expectedChannelId))
                discussionConversation = candidate;
            else if (discussionConversation == nil && candidate.isChannelGroup)
                discussionConversation = candidate;
        }
        
        if (conversations.count != 0)
            [TGDatabaseInstance() updateChannels:conversations];
        
        NSArray *messageDescs = [result[@"messages"] isKindOfClass:[NSArray class]] ? result[@"messages"] : @[];
        TGMessage *rootMessage = nil;
        for (TLMessage *messageDesc in messageDescs)
        {
            TGMessage *candidateMessage = [[TGMessage alloc] initWithTelegraphMessageDesc:messageDesc];
            if (candidateMessage == nil)
                continue;
            
            if (rootMessage == nil)
                rootMessage = candidateMessage;
            
            if (discussionConversation != nil && candidateMessage.cid == discussionConversation.conversationId)
            {
                rootMessage = candidateMessage;
                break;
            }
        }
        
        int32_t rootMessageId = rootMessage.mid;
        if (discussionConversation == nil || rootMessageId <= 0)
        {
            NSLog(@"COMMENTS open.invalidResult source=%lld mid=%d group=%@ root=%d chats=%d messages=%d", conversation.conversationId, messageId, discussionConversation, rootMessageId, (int)chats.count, (int)messageDescs.count);
            return;
        }
        
        int32_t maxId = [result[@"maxId"] intValue];
        if (maxId <= 0)
            maxId = rootMessageId;
        
        NSLog(@"COMMENTS open.resolved source=%lld post=%d group=%lld root=%d max=%d", conversation.conversationId, messageId, discussionConversation.conversationId, rootMessageId, maxId);
        
        NSDictionary *actions = @{
            @"ios6SkipForumTopics": @(YES),
            @"ios6ForumResolved": @(YES),
            @"ios6ForumResolvedIsForum": @((discussionConversation.flags & TGConversationFlagIsForum) != 0),
            @"ios6ForumTopicId": @(rootMessageId),
            @"ios6ForumTopicTopMessageId": @(maxId),
            @"ios6DiscussionThread": @(YES),
            @"ios6DiscussionRootMessage": rootMessage
        };
        
        [strongSelf navigateToConversationWithId:discussionConversation.conversationId
                                    conversation:discussionConversation
                                 performActions:actions
                                       atMessage:nil
                                      clearStack:false
                                    openKeyboard:false
                   canOpenKeyboardWhileInTransition:false
                           navigationController:navigationController
                                      selectChat:false
                                        animated:true];
    } error:^(id error)
    {
        NSString *errorType = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        NSLog(@"COMMENTS open.error source=%lld mid=%d error=%@", conversation.conversationId, messageId, errorType);
    } completed:nil];
}

@end
