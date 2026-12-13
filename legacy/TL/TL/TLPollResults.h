#ifndef TG_LEGACY_TL_TLPOLLRESULTS_H
#define TG_LEGACY_TL_TLPOLLRESULTS_H

#import <Foundation/Foundation.h>

#import "TLObject.h"
#import "TLMetaRpc.h"

@interface TLPollResults : NSObject <TLObject>

@property (nonatomic) int32_t flags;
@property (nonatomic) char min;
@property (nonatomic, retain) NSArray *results;
@property (nonatomic) int32_t total_voters;
@property (nonatomic, retain) NSArray *recent_voters;
@property (nonatomic, copy) NSString *solution;
@property (nonatomic, retain) NSArray *solution_entities;

@end

#endif
