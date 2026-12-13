#ifndef TG_TELEGRAPH_TGIOS6GETREPLIESRPC_H
#define TG_TELEGRAPH_TGIOS6GETREPLIESRPC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TGIOS6GetRepliesRpc : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t messageId;
@property (nonatomic) int32_t offsetId;
@property (nonatomic) int32_t offsetDate;
@property (nonatomic) int32_t addOffset;
@property (nonatomic) int32_t limit;
@property (nonatomic) int32_t maxId;
@property (nonatomic) int32_t minId;
@property (nonatomic) int64_t hashValue;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

#endif
