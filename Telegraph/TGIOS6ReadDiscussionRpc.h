#ifndef TG_TELEGRAPH_TGIOS6READDISCUSSIONRPC_H
#define TG_TELEGRAPH_TGIOS6READDISCUSSIONRPC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TGIOS6ReadDiscussionRpc : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t messageId;
@property (nonatomic) int32_t readMaxId;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

#endif
