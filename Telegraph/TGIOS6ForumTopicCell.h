#ifndef TG_TELEGRAPH_TGIOS6FORUMTOPICCELL_H
#define TG_TELEGRAPH_TGIOS6FORUMTOPICCELL_H

#import <UIKit/UIKit.h>

@class TGDocumentMediaAttachment;
@class TGImageView;
@class TGPresentation;

@interface TGIOS6ForumTopicCell : UITableViewCell

@property (nonatomic, readonly) TGImageView *topicIconView;

- (void)setUnreadCount:(int32_t)unreadCount unreadMentionCount:(int32_t)unreadMentionCount presentation:(TGPresentation *)presentation;
- (void)setDate:(NSTimeInterval)date presentation:(TGPresentation *)presentation;
- (void)setTopicIconDocument:(TGDocumentMediaAttachment *)document fallbackColor:(int32_t)color;

@end

#endif
