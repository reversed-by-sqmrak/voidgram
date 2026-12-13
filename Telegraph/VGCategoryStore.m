#import "VGCategoryStore.h"

#import <limits.h>

#import "TGDatabase.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

@interface VGCategoryStore ()

- (NSMutableDictionary *)_loadMapping;
- (void)_saveMapping:(NSMutableDictionary *)mapping;

@end

@implementation VGCategoryStore

+ (VGCategoryStore *)shared
{
    static VGCategoryStore *sharedStore = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedStore = [[VGCategoryStore alloc] init];
    });
    return sharedStore;
}

- (NSMutableDictionary *)_loadMapping
{
    NSDictionary *stored = [[NSUserDefaults standardUserDefaults] objectForKey:@"VG_category_mapping"];
    if (stored != nil)
        return [stored mutableCopy];
    return [NSMutableDictionary dictionary];
}

- (void)_saveMapping:(NSMutableDictionary *)mapping
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:mapping forKey:@"VG_category_mapping"];
    [defaults synchronize];
}

- (BOOL)isCategoryPeerId:(int64_t)peerId
{
    TGConversation *conversation = [TGDatabaseInstance() loadConversationWithId:peerId];
    if (conversation == nil)
        return NO;

    NSString *title = conversation.chatTitle;
    if (title == nil)
        title = @"";
    if ([title hasPrefix:@"📁"] || [title hasPrefix:@"📂"] || [title hasPrefix:@"🗂"])
        return YES;

    NSMutableDictionary *mapping = [self _loadMapping];
    NSNumber *key = [NSNumber numberWithLongLong:peerId];
    return [mapping objectForKeyedSubscript:key] != nil;
}

- (NSArray *)subchannelsForCategory:(int64_t)categoryPeerId
{
    NSMutableDictionary *mapping = [self _loadMapping];
    NSArray *subchannels = [mapping objectForKeyedSubscript:[NSNumber numberWithLongLong:categoryPeerId]];
    if (subchannels != nil)
        return subchannels;
    return [NSArray array];
}

- (void)addSubchannel:(int64_t)subchannelPeerId toCategory:(int64_t)categoryPeerId
{
    NSMutableDictionary *mapping = [self _loadMapping];
    NSNumber *categoryKey = [NSNumber numberWithLongLong:categoryPeerId];
    NSArray *stored = [mapping objectForKeyedSubscript:categoryKey];
    NSMutableArray *subchannels = [stored mutableCopy];
    if (subchannels == nil)
        subchannels = [NSMutableArray array];

    NSNumber *subchannelKey = [NSNumber numberWithLongLong:subchannelPeerId];
    if (![subchannels containsObject:subchannelKey]) {
        [subchannels addObject:subchannelKey];
        [mapping setObject:subchannels forKeyedSubscript:categoryKey];
        [self _saveMapping:mapping];
    }
}

- (void)removeSubchannel:(int64_t)subchannelPeerId fromCategory:(int64_t)categoryPeerId
{
    NSMutableDictionary *mapping = [self _loadMapping];
    NSNumber *categoryKey = [NSNumber numberWithLongLong:categoryPeerId];
    NSArray *stored = [mapping objectForKeyedSubscript:categoryKey];
    NSMutableArray *subchannels = [stored mutableCopy];
    if (subchannels != nil) {
        [subchannels removeObject:[NSNumber numberWithLongLong:subchannelPeerId]];
        [mapping setObject:subchannels forKeyedSubscript:categoryKey];
        [self _saveMapping:mapping];
    }
}

- (void)rebuildCategory:(int64_t)categoryPeerId completion:(void (^)(NSArray *peerIds))completion
{
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        NSMutableArray *peerIds = [NSMutableArray array];
        TGDatabase *database = TGDatabaseInstance();
        [database loadMessagesFromConversation:categoryPeerId
                                        maxMid:INT_MAX
                                       maxDate:INT_MAX
                                   maxLocalMid:INT_MAX
                                  atMessageId:0
                                         limit:100
                                   extraUnread:false
                                    completion:^(NSArray *messages, bool historyExistsBelow) {
            for (TGMessage *message in messages) {
                for (TGMediaAttachment *attachment in message.mediaAttachments) {
                    if (attachment.type == TGForwardedMessageMediaAttachmentType) {
                        TGForwardedMessageMediaAttachment *forwardedAttachment = (TGForwardedMessageMediaAttachment *)attachment;
                        int64_t forwardPeerId = forwardedAttachment.forwardPeerId;
                        if (forwardPeerId != 0)
                            [peerIds addObject:[NSNumber numberWithLongLong:forwardPeerId]];
                    }
                }
            }

            NSMutableDictionary *mapping = [self _loadMapping];
            [mapping setObject:peerIds forKeyedSubscript:[NSNumber numberWithLongLong:categoryPeerId]];
            [self _saveMapping:mapping];

            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion != nil)
                    completion(peerIds);
            });
        }];
    });
}

@end
