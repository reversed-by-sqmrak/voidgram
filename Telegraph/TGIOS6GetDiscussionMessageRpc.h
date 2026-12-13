#ifndef TG_TELEGRAPH_TGIOS6GETDISCUSSIONMESSAGERPC_H
#define TG_TELEGRAPH_TGIOS6GETDISCUSSIONMESSAGERPC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLInputPeer;

@interface TGIOS6GetDiscussionMessageRpc : TLMetaRpc

@property (nonatomic, retain) TLInputPeer *peer;
@property (nonatomic) int32_t messageId;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

#endif
