#ifndef TG_LEGACY_TL_TLRPCMESSAGES_SENDVOTE_H
#define TG_LEGACY_TL_TLRPCMESSAGES_SENDVOTE_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TLRPCmessages_sendVote : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t n_id;
@property (nonatomic, retain) NSArray *options;

- (Class)responseClass;

@end

@interface TLRPCmessages_sendVote$messages_sendVote : TLRPCmessages_sendVote


@end

#endif
