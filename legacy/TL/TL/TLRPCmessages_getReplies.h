#ifndef TG_LEGACY_TL_TLRPCMESSAGES_GETREPLIES_H
#define TG_LEGACY_TL_TLRPCMESSAGES_GETREPLIES_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TLRPCmessages_getReplies : TLMetaRpc

- (Class)responseClass;

@end

@interface TLRPCmessages_getReplies$messages_getReplies : TLRPCmessages_getReplies

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t msg_id;
@property (nonatomic) int32_t offset;
@property (nonatomic) int32_t limit;
@property (nonatomic) int64_t n_hash;

@end

#endif
