#import "TGMessageForumTopicContentProperty.h"

@implementation TGMessageForumTopicContentProperty
{
    int32_t _topicId;
}

- (instancetype)initWithTopicId:(int32_t)topicId
{
    self = [super init];
    if (self != nil)
        _topicId = topicId;
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)decoder
{
    self = [super init];
    if (self != nil)
        _topicId = [decoder decodeInt32ForKey:@"topicId"];
    return self;
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeInt32:_topicId forKey:@"topicId"];
}

- (int32_t)topicId
{
    return _topicId;
}

@end
