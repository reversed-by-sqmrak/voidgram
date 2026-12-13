#ifndef TG_LEGACY_TL_TLPOLL_H
#define TG_LEGACY_TL_TLPOLL_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@class TLPollAnswer;

@interface TLPoll : NSObject <TLObject>

@property (nonatomic) int64_t n_id;
@property (nonatomic) int32_t flags;
@property (nonatomic) char closed;
@property (nonatomic) char public_voters;
@property (nonatomic) char multiple_choice;
@property (nonatomic) char quiz;
@property (nonatomic, copy) NSString *question;
@property (nonatomic, retain) NSArray *answers;
@property (nonatomic) int32_t close_period;
@property (nonatomic) int32_t close_date;

@end

#endif
