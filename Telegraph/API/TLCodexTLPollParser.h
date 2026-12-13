#ifndef TG_TELEGRAPH_API_TLCODEXTLPOLLPARSER_H
#define TG_TELEGRAPH_API_TLCODEXTLPOLLPARSER_H

#import "TLPoll.h"

id TLPollCodexReadTextWithEntities(NSInputStream *is, id<TLSerializationEnvironment> environment, __autoreleasing NSError **error);
NSArray *TLPollCodexReadEntityVector(NSInputStream *is, id<TLSerializationEnvironment> environment, __autoreleasing NSError **error);

@interface TLCodexTLPollParser : TLPoll

@end

#endif
