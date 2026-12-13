#ifndef TG_TELEGRAPH_TGIOS6GETCUSTOMEMOJIDOCUMENTSRPC_H
#define TG_TELEGRAPH_TGIOS6GETCUSTOMEMOJIDOCUMENTSRPC_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@interface TGIOS6GetCustomEmojiDocumentsRpc : TLMetaRpc

@property (nonatomic, retain) NSArray *documentIds;

- (Class)responseClass;

- (int)impliedResponseSignature;

@end

#endif
