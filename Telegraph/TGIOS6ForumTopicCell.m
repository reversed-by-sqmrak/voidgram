#import "TGIOS6ForumTopicCell.h"

#import "../submodules/LegacyComponents/LegacyComponents/TGDateUtils.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGDocumentMediaAttachment.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGImageView.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGMediaOriginInfo.h"
#import "../submodules/LegacyComponents/LegacyComponents/TGStringUtils.h"

#import "TGPresentation.h"

static UIColor *TGIOS6ForumTopicColor(int32_t rgb)
{
    return [UIColor colorWithRed:(float)((rgb >> 16) & 0xff) / 255.0f
                           green:(float)((rgb >> 8) & 0xff) / 255.0f
                            blue:(float)(rgb & 0xff) / 255.0f
                           alpha:1.0f];
}

static UIImage *TGIOS6ForumDefaultTopicIcon(int32_t rgb)
{
    if (rgb == 0)
        rgb = 0x6FB9F0;
    
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^
    {
        cache = [[NSMutableDictionary alloc] init];
    });
    
    NSNumber *cacheKey = [NSNumber numberWithInt:rgb];
    UIImage *cachedImage = [cache objectForKey:cacheKey];
    if (cachedImage != nil)
        return cachedImage;
    
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(40.0f, 40.0f), false, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    
    UIColor *color = TGIOS6ForumTopicColor(rgb);
    CGContextSetFillColorWithColor(context, color.CGColor);
    
    UIBezierPath *bubblePath = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(4.0f, 5.0f, 32.0f, 27.0f) cornerRadius:13.5f];
    [bubblePath fill];
    
    UIBezierPath *tail = [UIBezierPath bezierPath];
    [tail moveToPoint:CGPointMake(11.0f, 28.0f)];
    [tail addLineToPoint:CGPointMake(7.0f, 36.0f)];
    [tail addLineToPoint:CGPointMake(18.0f, 31.0f)];
    [tail closePath];
    [tail fill];
    
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    if (image != nil)
        [cache setObject:image forKey:cacheKey];
    return image;
}

@implementation TGIOS6ForumTopicCell
{
    TGImageView *_topicIconView;
    UIImageView *_unreadBadgeView;
    UILabel *_unreadBadgeLabel;
    UIImageView *_mentionBadgeView;
    UILabel *_dateLabel;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier
{
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self != nil)
    {
        _topicIconView = [[TGImageView alloc] initWithFrame:CGRectMake(11.0f, 11.0f, 40.0f, 40.0f)];
        _topicIconView.contentMode = UIViewContentModeScaleAspectFit;
        _topicIconView.clipsToBounds = NO;
        [self.contentView addSubview:_topicIconView];
        
        _unreadBadgeView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _unreadBadgeView.hidden = YES;
        [self.contentView addSubview:_unreadBadgeView];
        
        _unreadBadgeLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _unreadBadgeLabel.backgroundColor = [UIColor clearColor];
        _unreadBadgeLabel.textAlignment = NSTextAlignmentCenter;
        _unreadBadgeLabel.font = [UIFont systemFontOfSize:14.0f];
        _unreadBadgeLabel.hidden = YES;
        [self.contentView addSubview:_unreadBadgeLabel];
        
        _mentionBadgeView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _mentionBadgeView.hidden = YES;
        [self.contentView addSubview:_mentionBadgeView];
        
        _dateLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _dateLabel.backgroundColor = [UIColor clearColor];
        _dateLabel.textAlignment = NSTextAlignmentRight;
        _dateLabel.font = [UIFont systemFontOfSize:13.0f];
        _dateLabel.hidden = YES;
        [self.contentView addSubview:_dateLabel];
    }
    return self;
}

- (TGImageView *)topicIconView
{
    return _topicIconView;
}

- (void)prepareForReuse
{
    [super prepareForReuse];
    [_topicIconView reset];
    _topicIconView.image = nil;
    _unreadBadgeView.hidden = YES;
    _unreadBadgeLabel.hidden = YES;
    _unreadBadgeLabel.text = nil;
    _mentionBadgeView.hidden = YES;
    _dateLabel.hidden = YES;
    _dateLabel.text = nil;
}

- (void)layoutSubviews
{
    [super layoutSubviews];
    
    _topicIconView.frame = CGRectMake(11.0f, 11.0f, 40.0f, 40.0f);
    
    CGFloat left = 63.0f;
    CGFloat right = 11.0f;
    CGFloat cellRight = self.bounds.size.width - right;
    
    CGFloat titleRight = cellRight;
    if (!_dateLabel.hidden && _dateLabel.text.length != 0)
    {
        CGSize dateSize = [_dateLabel.text sizeWithFont:_dateLabel.font];
        CGFloat dateWidth = ceilf(dateSize.width);
        _dateLabel.frame = CGRectMake(cellRight - dateWidth, 7.0f, dateWidth, 20.0f);
        titleRight = _dateLabel.frame.origin.x - 6.0f;
    }
    else
    {
        _dateLabel.frame = CGRectZero;
    }
    
    CGFloat badgeRight = cellRight;
    const CGFloat badgeY = 34.0f;
    
    if (!_unreadBadgeView.hidden)
    {
        CGFloat countTextWidth = [_unreadBadgeLabel.text sizeWithFont:_unreadBadgeLabel.font].width;
        CGFloat badgeWidth = MAX(20.0f, ceilf(countTextWidth) + 11.0f);
        _unreadBadgeView.frame = CGRectMake(badgeRight - badgeWidth, badgeY, badgeWidth, 20.0f);
        _unreadBadgeLabel.frame = CGRectMake(_unreadBadgeView.frame.origin.x, badgeY + 1.0f, badgeWidth, 18.0f);
        badgeRight = _unreadBadgeView.frame.origin.x - 6.0f;
    }
    
    if (!_mentionBadgeView.hidden)
    {
        _mentionBadgeView.frame = CGRectMake(badgeRight - 20.0f, badgeY, 20.0f, 20.0f);
        badgeRight = _mentionBadgeView.frame.origin.x - 6.0f;
    }
    
    CGFloat titleWidth = MAX(10.0f, titleRight - left);
    CGFloat previewWidth = MAX(10.0f, badgeRight - left);
    self.textLabel.frame = CGRectMake(left, 7.0f, titleWidth, 23.0f);
    self.detailTextLabel.frame = CGRectMake(left, 30.0f, previewWidth, 24.0f);
}

- (void)setUnreadCount:(int32_t)unreadCount unreadMentionCount:(int32_t)unreadMentionCount presentation:(TGPresentation *)presentation
{
    if (presentation == nil)
        presentation = [TGPresentation current];
    
    if (unreadCount > 0)
    {
        NSString *text = nil;
        if (TGIsLocaleArabic())
            text = [TGStringUtils stringWithLocalizedNumberCharacters:[NSString stringWithFormat:@"%d", unreadCount]];
        else if (unreadCount < 1000)
            text = [NSString stringWithFormat:@"%d", unreadCount];
        else
            text = [NSString stringWithFormat:@"%dK", unreadCount / 1000];
        
        _unreadBadgeLabel.text = text;
        [_unreadBadgeLabel sizeToFit];
        _unreadBadgeLabel.textColor = presentation.pallete.dialogBadgeTextColor;
        _unreadBadgeView.image = presentation.images.dialogBadgeImage;
        _unreadBadgeView.hidden = NO;
        _unreadBadgeLabel.hidden = NO;
    }
    else
    {
        _unreadBadgeView.hidden = YES;
        _unreadBadgeLabel.hidden = YES;
        _unreadBadgeLabel.text = nil;
    }
    
    if (unreadMentionCount > 0)
    {
        _mentionBadgeView.image = presentation.images.dialogMentionedIcon;
        _mentionBadgeView.hidden = NO;
    }
    else
    {
        _mentionBadgeView.hidden = YES;
    }
    
    [self setNeedsLayout];
}

- (void)setDate:(NSTimeInterval)date presentation:(TGPresentation *)presentation
{
    if (presentation == nil)
        presentation = [TGPresentation current];
    
    if (date > 0.0)
    {
        _dateLabel.text = [TGDateUtils stringForMessageListDate:(int32_t)date];
        _dateLabel.textColor = presentation.pallete.secondaryTextColor;
        _dateLabel.hidden = NO;
    }
    else
    {
        _dateLabel.text = nil;
        _dateLabel.hidden = YES;
    }
    
    [self setNeedsLayout];
}

- (void)setTopicIconDocument:(TGDocumentMediaAttachment *)document fallbackColor:(int32_t)color
{
    [_topicIconView reset];
    _topicIconView.image = TGIOS6ForumDefaultTopicIcon(color);
    
    if (document == nil)
        return;
    
    NSString *thumbnailUri = [document.thumbnailInfo imageUrlForLargestSize:NULL];
    if (thumbnailUri.length == 0)
        return;
    
    NSMutableString *uri = [[NSMutableString alloc] initWithString:@"sticker-preview://?"];
    [uri appendFormat:@"documentId=%lld", (long long)document.documentId];
    
    TGMediaOriginInfo *originInfo = document.originInfo;
    if (originInfo == nil)
        originInfo = [TGMediaOriginInfo mediaOriginInfoForDocumentAttachment:document];
    if (originInfo != nil)
        [uri appendFormat:@"&origin_info=%@", [TGStringUtils stringByEscapingForURL:[originInfo stringRepresentation]]];
    
    [uri appendFormat:@"&accessHash=%lld", (long long)document.accessHash];
    [uri appendFormat:@"&datacenterId=%d", (int)document.datacenterId];
    [uri appendFormat:@"&legacyThumbnailUri=%@", [TGStringUtils stringByEscapingForURL:thumbnailUri]];
    [uri appendString:@"&width=80&height=80&highQuality=0"];
    
    [_topicIconView loadUri:uri withOptions:@{ TGImageViewOptionKeepCurrentImageAsPlaceholder: @(YES) }];
}

@end
