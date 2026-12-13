#ifndef TG_TELEGRAPH_TGIOS6GETFORUMTOPICSRPC_H
#define TG_TELEGRAPH_TGIOS6GETFORUMTOPICSRPC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TGIOS6GetForumTopicsRpc : TLMetaRpc

@property (nonatomic) int32_t flags;
@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic, retain) NSString *query;
@property (nonatomic) int32_t offsetDate;
@property (nonatomic) int32_t offsetId;
@property (nonatomic) int32_t offsetTopic;
@property (nonatomic) int32_t limit;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

#endif
