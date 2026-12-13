#ifndef TG_LEGACY_TL_TLPOLLANSWER_H
#define TG_LEGACY_TL_TLPOLLANSWER_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@interface TLPollAnswer : NSObject <TLObject>

@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy) NSData *option;

@end

#endif
