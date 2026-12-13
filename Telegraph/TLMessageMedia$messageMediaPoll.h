#import "TLMessageMedia.h"

@class TLPoll;
@class TLPollResults;

//messageMediaPoll poll:Poll results:PollResults = MessageMedia;

@interface TLMessageMedia$messageMediaPoll : TLMessageMedia

@property (nonatomic, retain) TLPoll *poll;
@property (nonatomic, retain) TLPollResults *results;

@end
