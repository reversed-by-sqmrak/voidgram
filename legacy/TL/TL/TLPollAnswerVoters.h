#ifndef TG_LEGACY_TL_TLPOLLANSWERVOTERS_H
#define TG_LEGACY_TL_TLPOLLANSWERVOTERS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@interface TLPollAnswerVoters : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) char chosen;
@property (nonatomic) char correct;
@property (nonatomic, copy) NSData *option;
@property (nonatomic) int32_t voters;

@end

#endif
