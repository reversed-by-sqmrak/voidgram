#ifndef TG_LEGACY_TL_TLFORUMTOPIC_H
#define TG_LEGACY_TL_TLFORUMTOPIC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLPeer;
@class TLPeerNotifySettings;
@class TLDraftMessage;

@interface TLForumTopic : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) bool closed;
@property (nonatomic) bool hidden;
@property (nonatomic) int32_t n_id;
@property (nonatomic) int32_t date;
@property (nonatomic, retain) TLPeer *peer;
@property (nonatomic, retain) NSString *title;
@property (nonatomic) int32_t icon_color;
@property (nonatomic) int64_t icon_emoji_id;
@property (nonatomic) int32_t top_message;
@property (nonatomic) int32_t read_inbox_max_id;
@property (nonatomic) int32_t read_outbox_max_id;
@property (nonatomic) int32_t unread_count;
@property (nonatomic) int32_t unread_mentions_count;
@property (nonatomic) int32_t unread_reactions_count;
@property (nonatomic, retain) TLPeer *from_id;
@property (nonatomic, retain) TLPeerNotifySettings *notify_settings;
@property (nonatomic, retain) TLDraftMessage *draft;

@end

@interface TLForumTopic$forumTopicDeleted : TLForumTopic


@end

#endif
