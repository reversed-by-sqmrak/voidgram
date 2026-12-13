#ifndef TG_TELEGRAPH_TGIOS6FORUMTOPICTHREADCONTROLLER_H
#define TG_TELEGRAPH_TGIOS6FORUMTOPICTHREADCONTROLLER_H

#import <UIKit/UIKit.h>

#import "../submodules/LegacyComponents/LegacyComponents/TGViewController.h"

@class TGConversation;
@class TGIOS6ForumTopicThreadControllerReference;

@interface TGIOS6ForumTopicThreadController : TGViewController <UITableViewDelegate, UITableViewDataSource>

- (instancetype)initWithConversation:(TGConversation *)conversation topic:(id)topic;

@end

#endif
