#import <Foundation/Foundation.h>

#import "../submodules/LegacyComponents/LegacyComponents/TGMediaAttachment.h"

@class TGPollMediaView;

@interface TGPollMediaAttachment : TGMediaAttachment <TGMediaAttachmentParser, NSCopying>

@property (nonatomic) int64_t pollId;
@property (nonatomic) bool closed;
@property (nonatomic) bool publicVoters;
@property (nonatomic) bool multipleChoice;
@property (nonatomic) bool quiz;
@property (nonatomic, copy) NSString *question;
@property (nonatomic, retain) NSArray *answers;
@property (nonatomic) int32_t totalVoters;
@property (nonatomic) int32_t chosenAnswerId;
@property (nonatomic) int32_t correctAnswerId;
@property (nonatomic) bool hasVoted;

@end
