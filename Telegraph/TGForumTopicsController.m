#import "TGForumTopicsController.h"

#import <QuartzCore/QuartzCore.h>

#import "../submodules/LegacyComponents/LegacyComponents/TGConversation.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGStringUtils.h"

#import "../thirdparty/SSignalKit/SSignalKit/SSignalKit.h"

#import "TGInterfaceManager.h"
#import "TGTopicsSignals.h"

#import "../legacy/TL/TL/TLForumTopic.h"
#import "../legacy/TL/TL/TLmessages_ForumTopics.h"

@interface TGInterfaceManager (ForumTopics)

- (void)navigateToForumTopic:(int32_t)topicId topMessage:(int32_t)topMessageId inChannelId:(int64_t)channelId;

@end

static NSString *TGStringByStrippingUnsupportedEmoji(NSString *string)
{
    if (string.length == 0)
        return string;
    
    NSMutableString *result = [[NSMutableString alloc] initWithCapacity:string.length];
    NSUInteger index = 0;
    while (index < string.length)
    {
        unichar character = [string characterAtIndex:index];
        uint32_t codepoint = character;
        NSUInteger length = 1;
        if ((character & 0xFC00) == 0xD800 && index + 1 < string.length)
        {
            unichar nextCharacter = [string characterAtIndex:index + 1];
            if ((nextCharacter & 0xFC00) == 0xDC00)
            {
                codepoint = (uint32_t)character * 1024 + (uint32_t)nextCharacter - 56613888;
                length = 2;
            }
        }
        if (codepoint <= 0x1F6C4)
            [result appendString:[string substringWithRange:NSMakeRange(index, length)]];
        index += length;
    }
    
    while ([result rangeOfString:@"  "].location != NSNotFound)
        [result replaceOccurrencesOfString:@"  " withString:@" " options:0 range:NSMakeRange(0, result.length)];
    
    return [result stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

@implementation TGForumTopicsController
{
    TGConversation *_conversation;
    UITableView *_tableView;
    NSArray *_topics;
    id<SDisposable> _topicsDisposable;
    UIActivityIndicatorView *_spinner;
    UILabel *_emptyLabel;
    UILabel *_errorLabel;
}

- (instancetype)initWithConversation:(TGConversation *)conversation
{
    self = [super init];
    if (self != nil)
    {
        _conversation = conversation;
        _topics = @[];
        self.title = conversation.chatTitle.length != 0 ? conversation.chatTitle : @"Topics";
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    
    self.view.backgroundColor = [UIColor whiteColor];
    
    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    _tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.dataSource = self;
    _tableView.delegate = self;
    _tableView.rowHeight = 62.0f;
    _tableView.separatorColor = [UIColor colorWithWhite:0.87f alpha:1.0f];
    _tableView.backgroundColor = [UIColor whiteColor];
    [self.view addSubview:_tableView];
    
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    _spinner.center = CGPointMake(self.view.bounds.size.width * 0.5f, self.view.bounds.size.height * 0.5f);
    _spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    [self.view addSubview:_spinner];
    [_spinner startAnimating];
    
    _emptyLabel = [[UILabel alloc] initWithFrame:CGRectInset(self.view.bounds, 24.0f, 0.0f)];
    _emptyLabel.text = @"No topics yet";
    _emptyLabel.textAlignment = NSTextAlignmentCenter;
    _emptyLabel.textColor = [UIColor grayColor];
    _emptyLabel.font = [UIFont systemFontOfSize:15.0f];
    _emptyLabel.hidden = true;
    _emptyLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_emptyLabel];
    
    _errorLabel = [[UILabel alloc] initWithFrame:CGRectInset(self.view.bounds, 24.0f, 0.0f)];
    _errorLabel.text = @"Failed to load topics";
    _errorLabel.textAlignment = NSTextAlignmentCenter;
    _errorLabel.numberOfLines = 0;
    _errorLabel.textColor = [UIColor grayColor];
    _errorLabel.font = [UIFont systemFontOfSize:15.0f];
    _errorLabel.hidden = true;
    _errorLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:_errorLabel];
    
    int64_t conversationId = _conversation.conversationId;
    int32_t rawChannelId = (int32_t)conversationId;
    int32_t highChannelId = (int32_t)(conversationId >> 32);
    if (((rawChannelId != 0) + highChannelId == -1) && rawChannelId != 0)
        [TGTopicsSignals registerForumChannelId:-rawChannelId];
    
    [self reloadTopics];
}

- (void)viewWillLayoutSubviews
{
    [super viewWillLayoutSubviews];
    
    _tableView.frame = self.view.bounds;
    
    CGFloat contentInsetTop = 0.0f;
    UINavigationBar *navigationBar = self.navigationController.navigationBar;
    if (navigationBar != nil && navigationBar.isTranslucent)
        contentInsetTop = navigationBar.frame.size.height;
    
    if (_tableView.contentInset.top != contentInsetTop || _tableView.contentInset.left != 0.0f || _tableView.contentInset.bottom != 0.0f || _tableView.contentInset.right != 0.0f)
    {
        _tableView.contentInset = UIEdgeInsetsMake(contentInsetTop, 0.0f, 0.0f, 0.0f);
        _tableView.scrollIndicatorInsets = UIEdgeInsetsMake(contentInsetTop, 0.0f, 0.0f, 0.0f);
    }
}

- (void)dealloc
{
    [_topicsDisposable dispose];
}

- (void)reloadTopics
{
    [_topicsDisposable dispose];
    _spinner.hidden = false;
    [_spinner startAnimating];
    _emptyLabel.hidden = true;
    _errorLabel.hidden = true;
    
    int64_t conversationId = _conversation.conversationId;
    int32_t rawChannelId = (int32_t)conversationId;
    int32_t highChannelId = (int32_t)(conversationId >> 32);
    int32_t channelId = 0;
    if ((rawChannelId != 0) + highChannelId == -1)
        channelId = -rawChannelId;
    int64_t accessHash = _conversation.accessHash;
    
    __weak TGForumTopicsController *weakSelf = self;
    _topicsDisposable = [[[TGTopicsSignals topicsForChannelId:channelId accessHash:accessHash limit:100] deliverOn:[SQueue mainQueue]] startWithNext:^(id next)
    {
        TGForumTopicsController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        
        [strongSelf->_spinner stopAnimating];
        strongSelf->_spinner.hidden = true;
        
        if ([next isKindOfClass:[TLmessages_ForumTopics$messages_forumTopics class]])
        {
            TLmessages_ForumTopics *forumTopics = (TLmessages_ForumTopics *)next;
            if (channelId != 0)
                [TGTopicsSignals registerForumChannelId:channelId];
            
            NSMutableArray *topics = [[NSMutableArray alloc] init];
            for (id topic in forumTopics.topics)
            {
                if (![topic isKindOfClass:[TLForumTopic class]])
                    continue;
                if ([topic isKindOfClass:NSClassFromString(@"TLForumTopic$forumTopicDeleted")])
                    continue;
                [topics addObject:topic];
            }
            
            strongSelf->_topics = topics;
            [strongSelf->_tableView reloadData];
            strongSelf->_emptyLabel.hidden = topics.count != 0;
        }
        else
        {
            strongSelf->_topics = @[];
            [strongSelf->_tableView reloadData];
            strongSelf->_emptyLabel.hidden = false;
        }
    } error:^(__unused id error)
    {
        TGForumTopicsController *strongSelf = weakSelf;
        if (strongSelf == nil)
            return;
        
        [strongSelf->_spinner stopAnimating];
        strongSelf->_spinner.hidden = true;
        strongSelf->_errorLabel.hidden = false;
    } completed:nil];
}

- (NSInteger)tableView:(UITableView *)__unused tableView numberOfRowsInSection:(NSInteger)__unused section
{
    return _topics.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.row < 0 || indexPath.row >= (NSInteger)_topics.count)
        return [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TGForumTopicCell"];
    if (cell == nil)
    {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"TGForumTopicCell"];
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
        cell.textLabel.text = nil;
        
        UIView *iconContainerView = [[UIView alloc] init];
        iconContainerView.tag = 2001;
        iconContainerView.layer.cornerRadius = 20.0f;
        iconContainerView.clipsToBounds = true;
        [cell.contentView addSubview:iconContainerView];
        
        UILabel *titleLabel = [[UILabel alloc] init];
        titleLabel.tag = 2002;
        titleLabel.font = [UIFont boldSystemFontOfSize:16.0f];
        titleLabel.textColor = [UIColor blackColor];
        titleLabel.backgroundColor = [UIColor clearColor];
        titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [cell.contentView addSubview:titleLabel];
        
        UILabel *statusLabel = [[UILabel alloc] init];
        statusLabel.tag = 2003;
        statusLabel.font = [UIFont systemFontOfSize:13.0f];
        statusLabel.textColor = [UIColor colorWithWhite:0.5f alpha:1.0f];
        statusLabel.backgroundColor = [UIColor clearColor];
        statusLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        [cell.contentView addSubview:statusLabel];
    }
    
    TLForumTopic *topic = _topics[indexPath.row];
    
    CGRect contentBounds = cell.contentView.bounds;
    CGFloat iconY = floorf((contentBounds.size.height - 40.0f) * 0.5f);
    
    UIView *iconContainerView = [cell.contentView viewWithTag:2001];
    [iconContainerView setFrame:CGRectMake(15.0f, iconY, 40.0f, 40.0f)];
    
    UILabel *titleLabel = [cell.contentView viewWithTag:2002];
    UILabel *statusLabel = [cell.contentView viewWithTag:2003];
    
    CGFloat labelWidth = contentBounds.size.width - 67.0f - 56.0f;
    
    int32_t unreadCount = topic.unread_count;
    BOOL closed = topic.closed;
    
    if (unreadCount < 1 && !closed)
    {
        [titleLabel setFrame:CGRectMake(67.0f, 12.0f, labelWidth, 20.0f)];
        [statusLabel setFrame:CGRectZero];
        statusLabel.hidden = true;
    }
    else
    {
        [titleLabel setFrame:CGRectMake(67.0f, 12.0f, labelWidth, 20.0f)];
        [statusLabel setFrame:CGRectMake(67.0f, 33.0f, labelWidth, 16.0f)];
        statusLabel.hidden = false;
    }
    
    int32_t iconColor = topic.icon_color;
    if (iconColor == 0)
        iconColor = 0x6FB9F0;
    iconContainerView.backgroundColor = [UIColor colorWithRed:(float)((iconColor >> 16) & 0xff) / 255.0f
                                                          green:(float)((iconColor >> 8) & 0xff) / 255.0f
                                                           blue:(float)(iconColor & 0xff) / 255.0f
                                                          alpha:1.0f];
    
    NSString *title = topic.title;
    if (title.length == 0)
        title = [NSString stringWithFormat:@"Topic %d", topic.n_id];
    titleLabel.text = TGStringByStrippingUnsupportedEmoji(title);
    
    NSMutableArray *statusComponents = [[NSMutableArray alloc] init];
    if (unreadCount >= 1)
        [statusComponents addObject:[NSString stringWithFormat:@"%d new", unreadCount]];
    if (closed)
        [statusComponents addObject:@"closed"];
    statusLabel.text = TGStringByStrippingUnsupportedEmoji([statusComponents componentsJoinedByString:@" · "]);
    
    if (unreadCount < 1)
    {
        cell.accessoryView = nil;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    else
    {
        UIView *accessoryView = cell.accessoryView;
        if (accessoryView == nil || ![accessoryView isKindOfClass:[UILabel class]])
        {
            UILabel *badgeLabel = [[UILabel alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 24.0f, 24.0f)];
            badgeLabel.backgroundColor = [UIColor colorWithRed:0.0f green:0.48f blue:1.0f alpha:1.0f];
            badgeLabel.textColor = [UIColor whiteColor];
            badgeLabel.font = [UIFont boldSystemFontOfSize:12.0f];
            badgeLabel.textAlignment = NSTextAlignmentCenter;
            badgeLabel.layer.cornerRadius = 12.0f;
            badgeLabel.clipsToBounds = true;
            accessoryView = badgeLabel;
        }
        ((UILabel *)accessoryView).text = [NSString stringWithFormat:@"%d", unreadCount];
        cell.accessoryView = accessoryView;
    }
    
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:true];
    
    if (indexPath.row < 0 || indexPath.row >= (NSInteger)_topics.count)
        return;
    
    TLForumTopic *topic = _topics[indexPath.row];
    int64_t conversationId = _conversation.conversationId;
    if (topic.top_message != 0)
    {
        NSLog(@"IOS6TOPIC tap row=%d/%d topicId=%d topMsg=%d title='%@'",
              (int)indexPath.row, (int)_topics.count, topic.n_id, topic.top_message, topic.title);
        [[TGInterfaceManager instance] navigateToForumTopic:topic.n_id topMessage:topic.top_message inChannelId:conversationId];
    }
    else
    {
        NSLog(@"IOS6TOPIC tap row=%d topicId=%d has no topMessage, skip", (int)indexPath.row, topic.n_id);
    }
}

@end
