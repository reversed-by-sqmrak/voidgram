#ifndef TG_LEGACY_TL_TLRPCMESSAGES_GETPOLLRESULTS_H
#define TG_LEGACY_TL_TLRPCMESSAGES_GETPOLLRESULTS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TLRPCmessages_getPollResults : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t n_id;

- (Class)responseClass;

@end

@interface TLRPCmessages_getPollResults$messages_getPollResults : TLRPCmessages_getPollResults


@end

#endif
