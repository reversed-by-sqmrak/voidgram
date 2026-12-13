#import "TGIOS6ForumTopicThreadController.h"

#import <objc/runtime.h>

#import "../submodules/LegacyComponents/LegacyComponents/TGConversation.h"
#import "../legacy/TelegraphKit/TGDatabase.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMessage.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGUser.h"

#import "TGMessage+Telegraph.h"

#import "../thirdparty/SSignalKit/SSignalKit/SSignalKit.h"

#import "TGTelegraph.h"
#import "TGTelegramNetworking.h"

#import "TGIOS6GetRepliesRpc.h"
#import "TGIOS6ForumTopicThreadControllerReference.h"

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

@implementation TGIOS6ForumTopicThreadController
{
    TGConversation *_conversation;
    id _topic;
    UITableView *_tableView;
    NSArray *_messages;
    UILabel *_placeholderLabel;
    id<SDisposable> _requestDisposable;
    TGIOS6ForumTopicThreadControllerReference *_lifetimeReference;
}

- (instancetype)initWithConversation:(TGConversation *)conversation topic:(id)topic
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _topic = topic;
        _messages = @[];
        _lifetimeReference = [[TGIOS6ForumTopicThreadControllerReference alloc] init];
        _lifetimeReference.value = self;
        self.title = TGIOS6ForumTopicString(topic, @"title");
    }
    return self;
}

- (void)dealloc
{
    @synchronized (_lifetimeReference)
    {
        _lifetimeReference.value = nil;
    }
    [_requestDisposable dispose];
}

- (void)viewWillDisappear:(BOOL)animated
{
    if (iosMajorVersion() < 5 && self.navigationController != nil && ![self.navigationController.viewControllers containsObject:self])
    {
        @synchronized (_lifetimeReference)
        {
            _lifetimeReference.value = nil;
        }
        [_requestDisposable dispose];
    }
    [super viewWillDisappear:animated];
}

- (void)loadView
{
    [super loadView];
    self.view.backgroundColor = [UIColor whiteColor];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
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
    _placeholderLabel.text = @"Загрузка сообщений…";
    [self.view addSubview:_placeholderLabel];
    
    [self _loadMessages];
}

- (void)_loadMessages
{
    TGIOS6GetRepliesRpc *rpc = [[TGIOS6GetRepliesRpc alloc] init];
    rpc.peer = [TGTelegraphInstance createInputPeerForConversation:_conversation.conversationId accessHash:_conversation.accessHash];
    rpc.messageId = TGIOS6ForumTopicInt(_topic, @"topicId");
    rpc.offsetId = 0;
    rpc.offsetDate = 0;
    rpc.addOffset = 0;
    rpc.limit = 100;
    rpc.maxId = 0;
    rpc.minId = 0;
    rpc.hashValue = 0;
    
    TGIOS6ForumTopicThreadControllerReference *lifetimeReference = _lifetimeReference;
    _requestDisposable = [[[[TGTelegramNetworking instance] requestSignal:rpc] deliverOn:[SQueue mainQueue]] startWithNext:^(TLmessages_Messages *result)
    {
        TGIOS6ForumTopicThreadController *strongSelf = nil;
        @synchronized (lifetimeReference)
        {
            strongSelf = lifetimeReference.value;
        }
        if (strongSelf == nil)
            return;
        
        NSMutableArray *messages = [[NSMutableArray alloc] init];
        for (TLMessage *desc in result.messages)
        {
            TGMessage *message = [[TGMessage alloc] initWithTelegraphMessageDesc:desc];
            if (message != nil)
                [messages addObject:message];
        }
        [messages sortUsingComparator:^NSComparisonResult(TGMessage *a, TGMessage *b)
        {
            if (a.date < b.date)
                return NSOrderedAscending;
            if (a.date > b.date)
                return NSOrderedDescending;
            if (a.mid < b.mid)
                return NSOrderedAscending;
            if (a.mid > b.mid)
                return NSOrderedDescending;
            return NSOrderedSame;
        }];
        strongSelf->_messages = messages;
        strongSelf->_placeholderLabel.hidden = messages.count != 0;
        if (messages.count == 0)
            strongSelf->_placeholderLabel.text = @"В этом топике пока нет сообщений";
        [strongSelf->_tableView reloadData];
    } error:^(__unused id error)
    {
        TGIOS6ForumTopicThreadController *strongSelf = nil;
        @synchronized (lifetimeReference)
        {
            strongSelf = lifetimeReference.value;
        }
        if (strongSelf != nil)
            strongSelf->_placeholderLabel.text = @"Не удалось загрузить топик";
    } completed:nil];
}

- (NSInteger)tableView:(UITableView *)__unused tableView numberOfRowsInSection:(NSInteger)__unused section
{
    return _messages.count;
}

- (CGFloat)tableView:(UITableView *)__unused tableView heightForRowAtIndexPath:(NSIndexPath *)__unused indexPath
{
    return 64.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    static NSString *identifier = @"TGIOS6ForumMessageCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    if (cell == nil)
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
    
    TGMessage *message = _messages[indexPath.row];
    NSString *text = message.text;
    if (text.length == 0)
        text = @"Служебное сообщение";
    cell.textLabel.text = text;
    cell.textLabel.font = [UIFont systemFontOfSize:15.0f];
    cell.textLabel.numberOfLines = 2;
    
    TGUser *user = message.fromUid > 0 ? [TGDatabaseInstance() loadUser:message.fromUid] : nil;
    NSString *name = nil;
    if (user != nil)
        name = user.displayName;
    if (name.length == 0)
        name = message.outgoing ? @"Вы" : @"";
    
    NSDate *date = [NSDate dateWithTimeIntervalSince1970:message.date];
    NSDateFormatter *formatter = [[NSDateFormatter alloc] init];
    formatter.dateFormat = @"HH:mm";
    NSString *time = [formatter stringFromDate:date];
    cell.detailTextLabel.text = name.length == 0 ? time : [NSString stringWithFormat:@"%@ · %@", name, time];
    cell.detailTextLabel.textColor = [UIColor grayColor];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    return cell;
}

@end
