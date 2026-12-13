#ifndef TG_TELEGRAPH_TGMESSAGEFORUMTOPICCONTENTPROPERTY_H
#define TG_TELEGRAPH_TGMESSAGEFORUMTOPICCONTENTPROPERTY_H

#import <Foundation/Foundation.h>

@interface TGMessageForumTopicContentProperty : NSObject <NSCoding>

- (instancetype)initWithTopicId:(int32_t)topicId;

- (int32_t)topicId;

@end

#endif
