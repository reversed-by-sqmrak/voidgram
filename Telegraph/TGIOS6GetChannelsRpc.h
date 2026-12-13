#ifndef TG_TELEGRAPH_TGIOS6GETCHANNELSRPC_H
#define TG_TELEGRAPH_TGIOS6GETCHANNELSRPC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@interface TGIOS6GetChannelsRpc : TLMetaRpc

@property (nonatomic, retain) NSArray *channels;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

#endif
