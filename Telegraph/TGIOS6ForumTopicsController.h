#ifndef TG_TELEGRAPH_TGIOS6FORUMTOPICSCONTROLLER_H
#define TG_TELEGRAPH_TGIOS6FORUMTOPICSCONTROLLER_H

#import <UIKit/UIKit.h>

#import "../submodules/LegacyComponents/LegacyComponents/TGViewController.h"

@class ASHandle;
@class TGConversation;

@interface TGIOS6ForumTopicsController : TGViewController <UITableViewDelegate, UITableViewDataSource>

- (instancetype)initWithConversation:(TGConversation *)conversation;
- (instancetype)initWithConversation:(TGConversation *)conversation pendingActions:(NSDictionary *)pendingActions;

- (ASHandle *)actionHandle;

@end

#endif
