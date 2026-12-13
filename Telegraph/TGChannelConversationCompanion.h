#import "TGGenericModernConversationCompanion.h"

@class TGConversation;

@interface TGChannelConversationCompanion : TGGenericModernConversationCompanion

@property (nonatomic) int32_t topicId;

- (instancetype)initWithConversation:(TGConversation *)conversation userActivities:(NSDictionary *)userActivities;
- (instancetype)initWithConversation:(TGConversation *)conversation topicId:(int32_t)topicId userActivities:(NSDictionary *)userActivities;

@end
