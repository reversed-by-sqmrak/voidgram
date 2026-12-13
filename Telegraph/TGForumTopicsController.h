#ifndef TG_TELEGRAPH_TGFORUMTOPICSCONTROLLER_H
#define TG_TELEGRAPH_TGFORUMTOPICSCONTROLLER_H

#import <UIKit/UIKit.h>

@class TGConversation;

@interface TGForumTopicsController : UIViewController <UITableViewDelegate, UITableViewDataSource>

- (instancetype)initWithConversation:(TGConversation *)conversation;

- (void)reloadTopics;

@end

#endif
