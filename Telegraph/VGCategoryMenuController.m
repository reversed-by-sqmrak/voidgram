#import "VGCategoryMenuController.h"

#import "VGCategoryStore.h"
#import "TGInterfaceManager.h"
#import "TGDatabase.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

@interface VGCategoryMenuController ()
{
    UITableView *_tableView;
    NSMutableArray *_subPeerIds;
    int64_t _categoryPeerId;
}

- (void)loadSubchannels;

@end

@implementation VGCategoryMenuController

- (id)initWithCategoryPeerId:(int64_t)categoryPeerId
{
    self = [super init];
    if (self != nil) {
        _categoryPeerId = categoryPeerId;
        self.subPeerIds = [NSMutableArray array];
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];

    TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:self.categoryPeerId];
    NSString *title = conversation.chatTitle;
    if (title == nil)
        title = @"Категория";
    [self setTitle:title];

    [self.view setBackgroundColor:[UIColor whiteColor]];

    UITableView *tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    [self setTableView:tableView];
    [tableView setDelegate:self];
    [tableView setDataSource:self];
    [tableView setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
    [self.view addSubview:tableView];

    [self loadSubchannels];
}

- (void)loadSubchannels
{
    [self.subPeerIds setArray:[[VGCategoryStore shared] subchannelsForCategory:self.categoryPeerId]];
    [self.tableView reloadData];

    __weak VGCategoryMenuController *weakSelf = self;
    [[VGCategoryStore shared] rebuildCategory:self.categoryPeerId completion:^(NSArray *peerIds) {
        VGCategoryMenuController *strongSelf = weakSelf;
        if (strongSelf != nil) {
            [strongSelf.subPeerIds setArray:peerIds];
            [strongSelf.tableView reloadData];
        }
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    return (NSInteger)[self.subPeerIds count];
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath
{
    return 64.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"VGCategoryCell"];
    if (cell == nil)
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"VGCategoryCell"];

    int64_t peerId = [[self.subPeerIds objectAtIndexedSubscript:indexPath.row] longLongValue];
    TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];

    NSString *chatTitle = conversation.chatTitle;
    if (chatTitle != nil)
        [[cell textLabel] setText:chatTitle];
    else
        [[cell textLabel] setText:[NSString stringWithFormat:@"Чат %lld", peerId]];
    [[cell textLabel] setFont:[UIFont boldSystemFontOfSize:15.0f]];

    NSString *kind = nil;
    if (conversation.isChannel)
        kind = @"Канал";
    else if (conversation.isChat || conversation.conversationId < 0)
        kind = @"Группа";
    else
        kind = @"Чат";
    [[cell detailTextLabel] setText:kind];
    [[cell detailTextLabel] setTextColor:[UIColor grayColor]];
    [[cell detailTextLabel] setFont:[UIFont systemFontOfSize:12.0f]];

    [cell setAccessoryType:UITableViewCellAccessoryDisclosureIndicator];
    [[cell imageView] setImage:nil];

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    int64_t peerId = [[self.subPeerIds objectAtIndexedSubscript:indexPath.row] longLongValue];
    [[TGInterfaceManager instance] navigateToConversationWithId:peerId
                                                  conversation:nil
                                                performActions:nil
                                                   atMessage:nil
                                                  clearStack:NO
                                                openKeyboard:NO
                                canOpenKeyboardWhileInTransition:NO
                                                    animated:YES];
}

@end
