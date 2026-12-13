#ifndef TG_TELEGRAPH_API_TLCODEXMODERNFORUMTOPICSPARSER_H
#define TG_TELEGRAPH_API_TLCODEXMODERNFORUMTOPICSPARSER_H

#import <Foundation/Foundation.h>

#import "TLObject.h"

@interface TLCodexModernForumTopicsParser : NSObject <TLObject>

- (id<TLObject>)TLdeserialize:(NSInputStream *)is signature:(int32_t)signature environment:(id<TLSerializationEnvironment>)environment context:(TLSerializationContext *)context error:(__autoreleasing NSError **)error;

@end

#endif
