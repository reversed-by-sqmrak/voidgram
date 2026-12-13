#import <Foundation/Foundation.h>

@interface TGPollAnswerModel : NSObject <NSCopying>

@property (nonatomic) int32_t answerId;
@property (nonatomic, copy) NSString *text;
@property (nonatomic, copy) NSData *option;
@property (nonatomic) int32_t voters;
@property (nonatomic) bool chosen;
@property (nonatomic) bool correct;

@end
