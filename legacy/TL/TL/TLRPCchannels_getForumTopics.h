#ifndef TG_LEGACY_TL_TLRPCCHANNELS_GETFORUMTOPICS_H
#define TG_LEGACY_TL_TLRPCCHANNELS_GETFORUMTOPICS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputChannel;

@interface TLRPCchannels_getForumTopics : TLMetaRpc

- (Class)responseClass;

@end

@interface TLRPCchannels_getForumTopics$channels_getForumTopics : TLRPCchannels_getForumTopics

@property (nonatomic, retain) TLInputChannel *channel;
@property (nonatomic) int32_t offset_date;
@property (nonatomic) int32_t offset_id;
@property (nonatomic) int32_t offset_topic;
@property (nonatomic) int32_t limit;

@end

#endif
