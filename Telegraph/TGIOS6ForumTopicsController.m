#import "TGIOS6ForumTopicsController.h"

#import <objc/runtime.h>

#import "../submodules/LegacyComponents/LegacyComponents/ActionStage.h"
#import "../submodules/LegacyComponents/LegacyComponents/SGraphObjectNode.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGConversation.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDocumentMediaAttachment.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGImageMediaAttachment.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMessage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGStringUtils.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGUser.h"

#import "../legacy/TelegraphKit/TGDatabase.h"
#import "TGDocumentMediaAttachment+Telegraph.h"
#import "TGMessage+Telegraph.h"

#import "../thirdparty/SSignalKit/SSignalKit/SSignalKit.h"

#import "../submodules/LegacyComponents/LegacyComponents/ASHandle.h"
#import "TGInterfaceManager.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGNavigationController.h"
#import "TGPresentation.h"
#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"

#import "TGIOS6ForumTopicCell.h"
#import "TGIOS6ForumTopicsControllerReference.h"
#import "TGIOS6GetCustomEmojiDocumentsRpc.h"
#import "TGIOS6GetForumTopicsRpc.h"
#import "TGTopicsSignals.h"

#import "../legacy/TL/TL/TLDocument.h"
#import "TGMessageForumTopicContentProperty.h"
#import "../legacy/TL/TL/TLInputChannel.h"
#import "../legacy/TL/TL/TLInputPeer.h"
#import "../legacy/TL/TL/TLMessage.h"
#import "../legacy/TL/TL/TLmessages_Messages.h"

static int32_t TGIOS6ForumTopicInt(id topic, NSString *key)
{
    id value = nil;
    @try
    {
        value = [topic valueForKey:key];
    }
    @catch (__unused NSException *exception)
    {
    }
    return [value intValue];
}

static int64_t TGIOS6ForumTopicLong(id topic, NSString *key)
{
    id value = nil;
    @try
    {
        value = [topic valueForKey:key];
    }
    @catch (__unused NSException *exception)
    {
    }
    return [value longLongValue];
}

static NSString *TGIOS6ForumTopicString(id topic, NSString *key)
{
    id value = nil;
    @try
    {
        value = [topic valueForKey:key];
    }
    @catch (__unused NSException *exception)
    {
    }
    return [value isKindOfClass:[NSString class]] ? value : @"";
}

static int32_t TGIOS6ForumTopicIdForMessage(TGMessage *message)
{
    if (message == nil)
        return 0;
    
    id topicProperty = message.contentProperties[@"ios6ForumTopicId"];
    int32_t topicId = 0;
    if ([topicProperty isKindOfClass:[TGMessageForumTopicContentProperty class]])
        topicId = ((TGMessageForumTopicContentProperty *)topicProperty).topicId;
    else if ([topicProperty respondsToSelector:@selector(intValue)])
        topicId = [topicProperty intValue];
    
    if (topicId == 0)
        topicId = 1;
    return topicId;
}

static NSString *TGIOS6ForumCleanPreviewText(NSString *text)
{
    if (text.length == 0)
        return @"";
    
    NSString *clean = [text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
    clean = [clean stringByReplacingOccurrencesOfString:@"\r" withString:@" "];
    while ([clean rangeOfString:@"  "].location != NSNotFound)
        clean = [clean stringByReplacingOccurrencesOfString:@"  " withString:@" "];
    return [clean stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

static NSString *TGIOS6ForumMessagePreview(TGMessage *message)
{
    if (message == nil)
        return @"";
    
    NSString *body = TGIOS6ForumCleanPreviewText(message.text);
    if (body.length == 0)
    {
        for (id attachment in message.mediaAttachments)
        {
            if ([attachment isKindOfClass:[TGImageMediaAttachment class]])
            {
                body = @"Фотография";
                break;
            }
            else if ([attachment isKindOfClass:[TGVideoMediaAttachment class]])
            {
                body = @"Видео";
                break;
            }
            else if ([attachment isKindOfClass:[TGAudioMediaAttachment class]])
            {
                body = @"Аудио";
                break;
            }
            else if ([attachment isKindOfClass:[TGDocumentMediaAttachment class]])
            {
                TGDocumentMediaAttachment *document = (TGDocumentMediaAttachment *)attachment;
                if ([document isSticker])
                    body = @"Стикер";
                else if ([document isVoice])
                    body = @"Голосовое сообщение";
                else if ([document isRoundVideo])
                    body = @"Видеосообщение";
                else
                    body = @"Файл";
                break;
            }
            else if ([attachment isKindOfClass:[TGLocationMediaAttachment class]])
            {
                body = @"Геопозиция";
                break;
            }
            else if ([attachment isKindOfClass:[TGContactMediaAttachment class]])
            {
                body = @"Контакт";
                break;
            }
        }
    }
    
    if (body.length == 0)
        body = @"Сообщение";
    
    NSString *authorName = nil;
    if (message.outgoing)
    {
        authorName = @"Вы";
    }
    else if (message.fromUid > 0)
    {
        TGUser *user = [TGDatabaseInstance() loadUser:message.fromUid];
        if (user != nil)
            authorName = user.displayName;
    }
    
    if (authorName.length != 0)
        return [NSString stringWithFormat:@"%@: %@", authorName, body];
    return body;
}

static TGIOS6ForumTopicsController *TGIOS6ResolveForumTopicsController(TGIOS6ForumTopicsControllerReference *reference)
{
    if (reference == nil)
        return nil;
    TGIOS6ForumTopicsController *result = nil;
    @synchronized (reference)
    {
        result = reference.value;
    }
    return result;
}

@implementation TGIOS6ForumTopicsController
{
    TGConversation *_conversation;
    ASHandle *_actionHandle;
    UITableView *_tableView;
    NSArray *_topics;
    UILabel *_placeholderLabel;
    id<SDisposable> _requestDisposable;
    id<SDisposable> _iconRequestDisposable;
    NSMutableDictionary *_iconDocumentsById;
    NSMutableDictionary *_topMessagesById;
    NSMutableDictionary *_optimisticallyReadTopicMaxIds;
    id<SDisposable> _presentationDisposable;
    NSDictionary *_pendingActions;
    TGIOS6ForumTopicsControllerReference *_ios4LifetimeReference;
    int _ios4TopicsRequestGeneration;
    int _ios4IconRequestGeneration;
    bool _liveTopicsRefreshScheduled;
}

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    return [self initWithConversation:conversation pendingActions:nil];
}

- (instancetype)initWithConversation:(TGConversation *)conversation pendingActions:(NSDictionary *)pendingActions
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _actionHandle = [[ASHandle alloc] initWithDelegate:self releaseOnMainThread:true];
        _pendingActions = [pendingActions copy];
        _topics = @[];
        _iconDocumentsById = [[NSMutableDictionary alloc] init];
        _topMessagesById = [[NSMutableDictionary alloc] init];
        _optimisticallyReadTopicMaxIds = [[NSMutableDictionary alloc] init];
        _ios4LifetimeReference = [[TGIOS6ForumTopicsControllerReference alloc] init];
        _ios4LifetimeReference.value = self;
        self.title = conversation.chatTitle.length == 0 ? @"Топики" : conversation.chatTitle;
        
        self.navigationItem.backBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Назад" style:UIBarButtonItemStylePlain target:nil action:nil];
        
        TGIOS6ForumTopicsControllerReference *reference = _ios4LifetimeReference;
        _presentationDisposable = [[[TGPresentation signal] deliverOn:[SQueue mainQueue]] startWithNext:^(TGPresentation *presentation)
        {
            TGIOS6ForumTopicsController *strongSelf = TGIOS6ResolveForumTopicsController(reference);
            if (strongSelf != nil)
                [strongSelf _applyPresentation:presentation];
        }];
    }
    return self;
}

- (ASHandle *)actionHandle
{
    return _actionHandle;
}

- (void)dealloc
{
    [_actionHandle reset];
    [ActionStageInstance() removeWatcher:self];
    @synchronized (_ios4LifetimeReference)
    {
        _ios4LifetimeReference.value = nil;
    }
    _ios4TopicsRequestGeneration++;
    _ios4IconRequestGeneration++;
    [_requestDisposable dispose];
    [_iconRequestDisposable dispose];
    [_presentationDisposable dispose];
}

- (void)viewWillDisappear:(BOOL)animated
{
    [ActionStageInstance() removeWatcher:self];
    if (iosMajorVersion() <= 4 && self.navigationController != nil && ![self.navigationController.viewControllers containsObject:self])
    {
        @synchronized (_ios4LifetimeReference)
        {
            _ios4LifetimeReference.value = nil;
        }
        _ios4TopicsRequestGeneration++;
        _ios4IconRequestGeneration++;
        [_requestDisposable dispose];
        [_iconRequestDisposable dispose];
        [_presentationDisposable dispose];
    }
    [super viewWillDisappear:animated];
}

- (void)loadView
{
    [super loadView];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    if (iosMajorVersion() >= 11)
        _tableView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.delegate = self;
    _tableView.dataSource = self;
    _tableView.tableFooterView = [[UIView alloc] init];
    [self.view addSubview:_tableView];
    
    _placeholderLabel = [[UILabel alloc] initWithFrame:CGRectMake(20.0f, 90.0f, self.view.bounds.size.width - 40.0f, 60.0f)];
    _placeholderLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    _placeholderLabel.backgroundColor = [UIColor clearColor];
    _placeholderLabel.textAlignment = NSTextAlignmentCenter;
    _placeholderLabel.textColor = [UIColor grayColor];
    _placeholderLabel.font = [UIFont systemFontOfSize:14.0f];
    _placeholderLabel.numberOfLines = 2;
    _placeholderLabel.text = @"Загрузка топиков…";
    [self.view addSubview:_placeholderLabel];
    
    [self _applyPresentation:[TGPresentation current]];
    
    if (![self _updateControllerInset:false])
        [self controllerInsetUpdated:UIEdgeInsetsZero];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    
    NSString *messagesPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/messages", _conversation.conversationId];
    NSString *importantMessagesPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/importantMessages", _conversation.conversationId];
    NSString *unimportantMessagesPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/unimportantMessages", _conversation.conversationId];
    NSString *editedPath = [NSString stringWithFormat:@"/messagesEditedInConversation/(%lld)", _conversation.conversationId];
    NSString *deletedPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/messagesDeleted", _conversation.conversationId];
    [ActionStageInstance() dispatchOnStageQueue:^
    {
        [ActionStageInstance() removeWatcher:self];
        [ActionStageInstance() watchForPath:messagesPath watcher:self];
        [ActionStageInstance() watchForPath:importantMessagesPath watcher:self];
        [ActionStageInstance() watchForPath:unimportantMessagesPath watcher:self];
        [ActionStageInstance() watchForPath:editedPath watcher:self];
        [ActionStageInstance() watchForPath:deletedPath watcher:self];
    }];
    
    [self _loadTopics];
}

- (void)controllerInsetUpdated:(UIEdgeInsets)previousInset
{
    [super controllerInsetUpdated:previousInset];
    
    if (_tableView == nil)
        return;
    
    CGPoint contentOffset = _tableView.contentOffset;
    UIEdgeInsets inset = self.controllerInset;
    _tableView.contentInset = inset;
    _tableView.scrollIndicatorInsets = self.controllerScrollInset;
    
    if (!UIEdgeInsetsEqualToEdgeInsets(previousInset, UIEdgeInsetsZero))
    {
        contentOffset.y += previousInset.top - inset.top;
        if (contentOffset.y < -inset.top)
            contentOffset.y = -inset.top;
    }
    else
    {
        contentOffset.y = -inset.top;
    }
    
    [_tableView setContentOffset:contentOffset animated:false];
}

- (void)_applyPresentation:(TGPresentation *)presentation
{
    if (presentation == nil || _tableView == nil)
        return;
    
    TGPresentationPallete *pallete = presentation.pallete;
    self.view.backgroundColor = pallete.backgroundColor;
    _tableView.backgroundColor = pallete.backgroundColor;
    _tableView.separatorColor = pallete.separatorColor;
    _placeholderLabel.textColor = pallete.secondaryTextColor;
    
    [_tableView reloadData];
}

- (void)_scheduleLiveTopicsRefresh
{
    if (_liveTopicsRefreshScheduled)
        return;
    
    _liveTopicsRefreshScheduled = true;
    TGIOS6ForumTopicsControllerReference *reference = _ios4LifetimeReference;
    TGDispatchAfter(0.35, dispatch_get_main_queue(), ^
    {
        TGIOS6ForumTopicsController *strongSelf = TGIOS6ResolveForumTopicsController(reference);
        if (strongSelf == nil)
            return;
        strongSelf->_liveTopicsRefreshScheduled = false;
        if (strongSelf.view.window != nil)
            [strongSelf _loadTopics];
    });
}

- (void)_applyLiveTopicMessages:(NSArray *)messages
{
    if (![messages isKindOfClass:[NSArray class]] || messages.count == 0)
        return;
    
    NSMutableIndexSet *updatedRows = [[NSMutableIndexSet alloc] init];
    bool needsServerRefresh = false;
    
    for (id object in messages)
    {
        if (![object isKindOfClass:[TGMessage class]])
            continue;
        
        TGMessage *message = (TGMessage *)object;
        if (message.cid != 0 && message.cid != _conversation.conversationId)
            continue;
        
        int32_t topicId = TGIOS6ForumTopicIdForMessage(message);
        NSUInteger topicIndex = NSNotFound;
        for (NSUInteger i = 0; i < _topics.count; i++)
        {
            if (TGIOS6ForumTopicInt(_topics[i], @"topicId") == topicId)
            {
                topicIndex = i;
                break;
            }
        }
        
        if (topicIndex == NSNotFound)
        {
            needsServerRefresh = true;
            continue;
        }
        
        id topic = _topics[topicIndex];
        int32_t currentTopMessageId = TGIOS6ForumTopicInt(topic, @"topMessage");
        TGMessage *currentTopMessage = [_topMessagesById objectForKey:@(currentTopMessageId)];
        if (currentTopMessage != nil && message.mid < currentTopMessageId && message.date <= currentTopMessage.date)
            continue;
        
        [_topMessagesById setObject:message forKey:@(message.mid)];
        @try
        {
            [topic setValue:@(message.mid) forKey:@"topMessage"];
            if (!message.outgoing && message.mid > currentTopMessageId && message.mid > TGIOS6ForumTopicInt(topic, @"readInboxMaxId"))
                [topic setValue:@(TGIOS6ForumTopicInt(topic, @"unreadCount") + 1) forKey:@"unreadCount"];
        }
        @catch (__unused NSException *exception)
        {
        }
        [updatedRows addIndex:topicIndex];
        needsServerRefresh = true;
    }
    
    if (updatedRows.count != 0)
    {
        NSMutableArray *indexPaths = [[NSMutableArray alloc] init];
        [updatedRows enumerateIndexesUsingBlock:^(NSUInteger idx, __unused BOOL *stop)
        {
            if (idx < _topics.count)
                [indexPaths addObject:[NSIndexPath indexPathForRow:(NSInteger)idx inSection:0]];
        }];
        if (indexPaths.count != 0)
            [_tableView reloadRowsAtIndexPaths:indexPaths withRowAnimation:UITableViewRowAnimationNone];
    }
    
    if (needsServerRefresh)
        [self _scheduleLiveTopicsRefresh];
}

- (void)actionStageResourceDispatched:(NSString *)path resource:(id)resource arguments:(id)arguments
{
    NSString *messagesPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/messages", _conversation.conversationId];
    NSString *importantMessagesPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/importantMessages", _conversation.conversationId];
    NSString *unimportantMessagesPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/unimportantMessages", _conversation.conversationId];
    NSString *editedPath = [NSString stringWithFormat:@"/messagesEditedInConversation/(%lld)", _conversation.conversationId];
    NSString *deletedPath = [NSString stringWithFormat:@"/tg/conversation/(%lld)/messagesDeleted", _conversation.conversationId];
    
    if ([path isEqualToString:messagesPath] || [path isEqualToString:editedPath])
    {
        id value = resource;
        if ([resource isKindOfClass:[SGraphObjectNode class]])
            value = ((SGraphObjectNode *)resource).object;
        NSArray *messages = [value isKindOfClass:[NSArray class]] ? value : @[];
        TGDispatchOnMainThread(^
        {
            [self _applyLiveTopicMessages:messages];
        });
    }
    else if ([path isEqualToString:importantMessagesPath] || [path isEqualToString:unimportantMessagesPath])
    {
        NSDictionary *value = [resource isKindOfClass:[NSDictionary class]] ? resource : nil;
        NSMutableArray *messages = [[NSMutableArray alloc] init];
        NSArray *added = [value[@"added"] isKindOfClass:[NSArray class]] ? value[@"added"] : @[];
        [messages addObjectsFromArray:added];
        
        id updated = value[@"updated"];
        if ([updated isKindOfClass:[NSDictionary class]])
        {
            for (id object in [(NSDictionary *)updated allValues])
            {
                if ([object isKindOfClass:[TGMessage class]])
                    [messages addObject:object];
                else if ([object isKindOfClass:[NSArray class]])
                {
                    for (id nestedObject in (NSArray *)object)
                    {
                        if ([nestedObject isKindOfClass:[TGMessage class]])
                            [messages addObject:nestedObject];
                    }
                }
            }
        }
        else if ([updated isKindOfClass:[NSArray class]])
        {
            for (id object in (NSArray *)updated)
            {
                if ([object isKindOfClass:[TGMessage class]])
                    [messages addObject:object];
            }
        }
        
        bool hasRemoved = [value[@"removed"] isKindOfClass:[NSArray class]] && [(NSArray *)value[@"removed"] count] != 0;
        TGDispatchOnMainThread(^
        {
            [self _applyLiveTopicMessages:messages];
            if (hasRemoved)
                [self _scheduleLiveTopicsRefresh];
        });
    }
    else if ([path isEqualToString:deletedPath])
    {
        TGDispatchOnMainThread(^
        {
            [self _scheduleLiveTopicsRefresh];
        });
    }
}

- (void)_loadTopics
{
    [_requestDisposable dispose];
    int requestGeneration = ++_ios4TopicsRequestGeneration;
    
    int64_t conversationId = _conversation.conversationId;
    int32_t rawChannelId = (int32_t)conversationId;
    int32_t highChannelId = (int32_t)(conversationId >> 32);
    int32_t channelId = 0;
    if ((rawChannelId != 0) + highChannelId == -1)
        channelId = -rawChannelId;
    
    BOOL isForum = [TGTopicsSignals isForumChannelId:channelId];
    int64_t flags = _conversation.flags;
    if (!isForum && (flags & 0x20000000) == 0 && (flags & 0x1000000000000000LL) == 0)
    {
        NSLog(@"FORUM topics.skipNonForum peer=%lld rawChannel=%d registry=%d flags=0x%llx",
              conversationId, rawChannelId, (int)isForum, flags);
        [[TGInterfaceManager instance]
            navigateToConversationWithId:conversationId
            conversation:_conversation
            performActions:@{ @"ios6SkipForumTopics": @(YES) }
            animated:false];
        return;
    }
    
    TLInputPeer *peer = [TGTelegraphInstance createInputPeerForConversation:_conversation.conversationId accessHash:_conversation.accessHash];
    if (![peer isKindOfClass:[TLInputPeer$inputPeerChannel class]])
    {
        NSLog(@"FORUM topics.invalidPeer peer=%lld class=%@", _conversation.conversationId, NSStringFromClass([peer class]));
        _placeholderLabel.text = @"Не удалось определить канал";
        return;
    }
    
    TGIOS6GetForumTopicsRpc *rpc = [[TGIOS6GetForumTopicsRpc alloc] init];
    rpc.flags = 0;
    rpc.peer = peer;
    rpc.offsetDate = 0;
    rpc.offsetId = 0;
    rpc.offsetTopic = 0;
    rpc.limit = 100;
    
    NSLog(@"FORUM topics.request peer=%lld channel=%lld hash=%lld",
          _conversation.conversationId, ((TLInputPeer$inputPeerChannel *)peer).channel_id, ((TLInputPeer$inputPeerChannel *)peer).access_hash);
    
    TGIOS6ForumTopicsControllerReference *reference = _ios4LifetimeReference;
    _requestDisposable = [[[TGTelegramNetworking instance] requestSignal:rpc] startWithNext:^(id result)
    {
        TGDispatchOnMainThread(^
        {
            TGIOS6ForumTopicsController *strongSelf = TGIOS6ResolveForumTopicsController(reference);
            if (strongSelf == nil || strongSelf->_ios4TopicsRequestGeneration != requestGeneration)
                return;
            
            NSLog(@"FORUM topics.response peer=%lld class=%@",
                  strongSelf->_conversation.conversationId, NSStringFromClass([result class]));
            
            NSArray *topics = nil;
            @try { topics = [result valueForKey:@"topics"]; } @catch (__unused NSException *exception) { }
            if (![topics isKindOfClass:[NSArray class]])
                topics = @[];
            
            NSMutableArray *visibleTopics = [[NSMutableArray alloc] init];
            for (id topic in topics)
            {
                bool deleted = TGIOS6ForumTopicInt(topic, @"deleted") != 0;
                int32_t topicFlags = TGIOS6ForumTopicInt(topic, @"flags");
                bool hidden = (topicFlags & (1 << 6)) != 0;
                if (!deleted && !hidden)
                    [visibleTopics addObject:topic];
            }
            
            for (id topic in visibleTopics)
            {
                int32_t topicId = TGIOS6ForumTopicInt(topic, @"topicId");
                NSNumber *localReadMax = [strongSelf->_optimisticallyReadTopicMaxIds objectForKey:@(topicId)];
                if (localReadMax == nil)
                    continue;
                
                int32_t localMax = [localReadMax intValue];
                int32_t serverReadMax = TGIOS6ForumTopicInt(topic, @"readInboxMaxId");
                int32_t topMessage = TGIOS6ForumTopicInt(topic, @"topMessage");
                if (serverReadMax >= localMax)
                {
                    [strongSelf->_optimisticallyReadTopicMaxIds removeObjectForKey:@(topicId)];
                }
                else if (topMessage <= localMax)
                {
                    @try
                    {
                        [topic setValue:@0 forKey:@"unreadCount"];
                        [topic setValue:@0 forKey:@"unreadMentionsCount"];
                        [topic setValue:@(localMax) forKey:@"readInboxMaxId"];
                    }
                    @catch (__unused NSException *exception)
                    {
                    }
                }
            }
            
            NSMutableDictionary *topMessagesById = [[NSMutableDictionary alloc] init];
            NSArray *messageDescriptions = nil;
            @try { messageDescriptions = [result valueForKey:@"messages"]; } @catch (__unused NSException *exception) { }
            if ([messageDescriptions isKindOfClass:[NSArray class]])
            {
                for (TLMessage *desc in messageDescriptions)
                {
                    TGMessage *message = [[TGMessage alloc] initWithTelegraphMessageDesc:desc];
                    if (message != nil && message.mid != 0)
                        [topMessagesById setObject:message forKey:@(message.mid)];
                }
            }
            
            strongSelf->_topMessagesById = topMessagesById;
            strongSelf->_topics = visibleTopics;
            strongSelf->_placeholderLabel.hidden = visibleTopics.count != 0;
            if (visibleTopics.count == 0)
                strongSelf->_placeholderLabel.text = @"В этой группе нет доступных топиков";
            [strongSelf->_tableView reloadData];
            [strongSelf->_tableView layoutIfNeeded];
            [strongSelf _loadCustomEmojiIconsForTopics:visibleTopics];
        });
    } error:^(id error)
    {
        TGDispatchOnMainThread(^
        {
            TGIOS6ForumTopicsController *strongSelf = TGIOS6ResolveForumTopicsController(reference);
            if (strongSelf == nil || strongSelf->_ios4TopicsRequestGeneration != requestGeneration)
                return;
            
            NSString *errorType = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
            NSLog(@"FORUM topics.error peer=%lld type=%@", strongSelf->_conversation.conversationId, errorType);
            
            if ([errorType isEqualToString:@"CHANNEL_FORUM_MISSING"])
            {
                [[TGInterfaceManager instance]
                    navigateToConversationWithId:strongSelf->_conversation.conversationId
                    conversation:strongSelf->_conversation
                    performActions:@{ @"ios6SkipForumTopics": @(YES) }
                    animated:false];
                return;
            }
            
            strongSelf->_placeholderLabel.text = @"Не удалось загрузить топики";
        });
    } completed:nil];
}

- (void)_loadCustomEmojiIconsForTopics:(NSArray *)topics
{
    NSMutableArray *documentIds = [[NSMutableArray alloc] init];
    NSMutableSet *seenIds = [[NSMutableSet alloc] init];
    
    for (id topic in topics)
    {
        int64_t iconEmojiId = TGIOS6ForumTopicLong(topic, @"iconEmojiId");
        if (iconEmojiId == 0)
            continue;
        
        NSNumber *key = @(iconEmojiId);
        if ([_iconDocumentsById objectForKey:key] != nil || [seenIds containsObject:key])
            continue;
        
        [seenIds addObject:key];
        [documentIds addObject:key];
    }
    
    [_iconRequestDisposable dispose];
    int requestGeneration = ++_ios4IconRequestGeneration;
    if (documentIds.count == 0)
        return;
    
    TGIOS6GetCustomEmojiDocumentsRpc *rpc = [[TGIOS6GetCustomEmojiDocumentsRpc alloc] init];
    rpc.documentIds = documentIds;
    
    TGIOS6ForumTopicsControllerReference *reference = _ios4LifetimeReference;
    _iconRequestDisposable = [[[[TGTelegramNetworking instance] requestSignal:rpc] deliverOn:[SQueue mainQueue]] startWithNext:^(id result)
    {
        TGIOS6ForumTopicsController *strongSelf = TGIOS6ResolveForumTopicsController(reference);
        if (strongSelf == nil || strongSelf->_ios4IconRequestGeneration != requestGeneration)
            return;
        
        NSArray *documents = [result isKindOfClass:[NSArray class]] ? result : @[];
        for (id object in documents)
        {
            if (![object isKindOfClass:[TLDocument class]])
                continue;
            
            TLDocument *document = (TLDocument *)object;
            if (document.n_id == 0)
                continue;
            
            TGDocumentMediaAttachment *attachment = [[TGDocumentMediaAttachment alloc] initWithTelegraphDocumentDesc:document];
            if (attachment != nil)
                [strongSelf->_iconDocumentsById setObject:attachment forKey:@(document.n_id)];
        }
        [strongSelf->_tableView reloadData];
    } error:^(id error)
    {
        TGIOS6ForumTopicsController *strongSelf = TGIOS6ResolveForumTopicsController(reference);
        if (strongSelf == nil || strongSelf->_ios4IconRequestGeneration != requestGeneration)
            return;
        NSString *errorType = [[TGTelegramNetworking instance] extractNetworkErrorType:error];
        NSLog(@"FORUM icons.error type=%@", errorType);
    } completed:nil];
}

- (NSInteger)tableView:(UITableView *)__unused tableView numberOfRowsInSection:(NSInteger)__unused section
{
    return _topics.count;
}

- (CGFloat)tableView:(UITableView *)__unused tableView heightForRowAtIndexPath:(NSIndexPath *)__unused indexPath
{
    return 62.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *identifier = @"TGIOS6ForumTopicCell";
    TGIOS6ForumTopicCell *cell = (TGIOS6ForumTopicCell *)[tableView dequeueReusableCellWithIdentifier:identifier];
    if (cell == nil)
        cell = [[TGIOS6ForumTopicCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    
    id topic = _topics[indexPath.row];
    int32_t iconColor = TGIOS6ForumTopicInt(topic, @"iconColor");
    int64_t iconEmojiId = TGIOS6ForumTopicLong(topic, @"iconEmojiId");
    
    NSString *title = TGIOS6ForumTopicString(topic, @"title");
    if (title.length == 0)
        title = @"Топик";
    TGPresentationPallete *pallete = [TGPresentation current].pallete;
    cell.backgroundColor = pallete.backgroundColor;
    cell.textLabel.text = title;
    cell.textLabel.textColor = pallete.textColor;
    cell.textLabel.font = [UIFont boldSystemFontOfSize:16.0f];
    
    if (cell.selectedBackgroundView == nil)
        cell.selectedBackgroundView = [[UIView alloc] init];
    cell.selectedBackgroundView.backgroundColor = pallete.selectionColor;
    
    TGDocumentMediaAttachment *iconDocument = iconEmojiId == 0 ? nil : [_iconDocumentsById objectForKey:@(iconEmojiId)];
    [cell setTopicIconDocument:iconDocument fallbackColor:iconColor];
    
    int32_t topMessageId = TGIOS6ForumTopicInt(topic, @"topMessage");
    TGMessage *topMessage = [_topMessagesById objectForKey:@(topMessageId)];
    NSString *preview = TGIOS6ForumMessagePreview(topMessage);
    if (preview.length == 0)
        preview = @"Нет сообщений";
    
    cell.detailTextLabel.text = preview;
    cell.detailTextLabel.textColor = pallete.secondaryTextColor;
    cell.detailTextLabel.numberOfLines = 1;
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    cell.accessoryType = UITableViewCellAccessoryNone;
    
    [cell setDate:topMessage == nil ? 0.0 : topMessage.date presentation:[TGPresentation current]];
    
    int32_t unreadCount = TGIOS6ForumTopicInt(topic, @"unreadCount");
    int32_t unreadMentionCount = TGIOS6ForumTopicInt(topic, @"unreadMentionsCount");
    [cell setUnreadCount:unreadCount unreadMentionCount:unreadMentionCount presentation:[TGPresentation current]];
    
    [cell setNeedsLayout];
    return cell;
}

- (void)tableView:(UITableView *)__unused tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [_tableView deselectRowAtIndexPath:indexPath animated:true];
    if (indexPath.row < (NSInteger)_topics.count)
    {
        id topic = _topics[indexPath.row];
        int32_t topicId = TGIOS6ForumTopicInt(topic, @"topicId");
        int32_t topMessageId = TGIOS6ForumTopicInt(topic, @"topMessage");
        NSString *topicTitle = TGIOS6ForumTopicString(topic, @"title");
        
        if (topicId != 0 && topMessageId >= 1)
        {
            [_optimisticallyReadTopicMaxIds setObject:@(topMessageId) forKey:@(topicId)];
            @try
            {
                [topic setValue:@0 forKey:@"unreadCount"];
                [topic setValue:@0 forKey:@"unreadMentionsCount"];
                [topic setValue:@(topMessageId) forKey:@"readInboxMaxId"];
            }
            @catch (__unused NSException *exception)
            {
            }
            [_tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        }
        
        if (topicId != 0)
        {
            NSLog(@"FORUM topic.openNative peer=%lld topic=%d top=%d title=%@",
                  _conversation.conversationId, topicId, topMessageId, topicTitle);
            
            NSMutableDictionary *actions = _pendingActions != nil ? [_pendingActions mutableCopy] : [[NSMutableDictionary alloc] init];
            [actions removeObjectForKey:@"ios6ForceForumTopicPicker"];
            actions[@"ios6SkipForumTopics"] = @(YES);
            actions[@"ios6ForumTopicId"] = @(topicId);
            actions[@"ios6ForumTopicTopMessageId"] = @(topMessageId);
            actions[@"ios6ForumTopicTitle"] = topicTitle != nil ? topicTitle : @"";
            
            if (_pendingActions.count != 0)
                NSLog(@"FORUM forward.topicSelected peer=%lld topic=%d actions=%@",
                      _conversation.conversationId, topicId, [actions allKeys]);
            
            TGNavigationController *navigationController = nil;
            if ([self.navigationController isKindOfClass:[TGNavigationController class]])
                navigationController = (TGNavigationController *)self.navigationController;
            
            [[TGInterfaceManager instance]
                navigateToConversationWithId:_conversation.conversationId
                conversation:_conversation
                performActions:actions
                atMessage:0
                clearStack:false
                openKeyboard:false
                canOpenKeyboardWhileInTransition:false
                navigationController:navigationController
                selectChat:true
                animated:true];
        }
        else
        {
            NSLog(@"FORUM topic.openNative.invalid peer=%lld row=%ld title=%@",
                  _conversation.conversationId, (long)indexPath.row, topicTitle);
        }
    }
}

@end
