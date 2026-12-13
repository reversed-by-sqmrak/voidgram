#import <Foundation/Foundation.h>

@interface VGCategoryStore : NSObject

+ (VGCategoryStore *)shared;

- (BOOL)isCategoryPeerId:(int64_t)peerId;
- (NSArray *)subchannelsForCategory:(int64_t)categoryPeerId;
- (void)addSubchannel:(int64_t)subchannelPeerId toCategory:(int64_t)categoryPeerId;
- (void)removeSubchannel:(int64_t)subchannelPeerId fromCategory:(int64_t)categoryPeerId;
- (void)rebuildCategory:(int64_t)categoryPeerId completion:(void (^)(NSArray *peerIds))completion;

@end
