#ifndef TG_LEGACY_TL_TLMESSAGES_FORUMTOPICS_H
#define TG_LEGACY_TL_TLMESSAGES_FORUMTOPICS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@interface TLmessages_ForumTopics : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) int32_t count;
@property (nonatomic, retain) NSArray *topics;
@property (nonatomic, retain) NSArray *messages;
@property (nonatomic, retain) NSArray *chats;
@property (nonatomic, retain) NSArray *users;
@property (nonatomic) int32_t pts;

@end

@interface TLmessages_ForumTopics$messages_forumTopics : TLmessages_ForumTopics


@end

#endif
