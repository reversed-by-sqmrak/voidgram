#ifndef TG_TELEGRAPH_TGIOS6FORUMTOPICCONVERSATIONCOMPANION_H
#define TG_TELEGRAPH_TGIOS6FORUMTOPICCONVERSATIONCOMPANION_H

#import <Foundation/Foundation.h>

#import "TGChannelConversationCompanion.h"

@class TGConversation;
@class TGMessage;

@interface TGIOS6ForumTopicConversationCompanion : TGChannelConversationCompanion

- (instancetype)initWithConversation:(TGConversation *)conversation
                      userActivities:(NSDictionary *)userActivities
                             topicId:(int32_t)topicId
                        topMessageId:(int32_t)topMessageId
                               title:(NSString *)title;

- (int32_t)forumTopicId;

- (void)setDiscussionThread:(bool)discussionThread;
- (void)setDiscussionRootMessage:(TGMessage *)rootMessage;

@end

#endif
