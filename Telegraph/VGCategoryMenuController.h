#import <UIKit/UIKit.h>

@interface VGCategoryMenuController : UIViewController <UITableViewDelegate, UITableViewDataSource>

@property (nonatomic) int64_t categoryPeerId;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSMutableArray *subPeerIds;

- (id)initWithCategoryPeerId:(int64_t)categoryPeerId;

@end
