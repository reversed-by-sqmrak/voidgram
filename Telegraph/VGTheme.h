#import <UIKit/UIKit.h>

extern NSString *const VGThemeDidChangeNotification;

@interface VGTheme : NSObject

@property (nonatomic) int style;
@property (nonatomic) float accentHue;
@property (nonatomic) float accentSaturation;
@property (nonatomic) float accentBrightness;

+ (VGTheme *)shared;

- (BOOL)isDark;
- (void)setAccentFromColor:(UIColor *)color;
- (void)resetAccentToDefault;

- (UIColor *)accentColor;
- (UIColor *)accentColorHighlighted;
- (UIColor *)backgroundPrimary;
- (UIColor *)backgroundSecondary;
- (UIColor *)backgroundTertiary;
- (UIColor *)separatorColor;
- (UIColor *)textPrimary;
- (UIColor *)textSecondary;
- (UIColor *)textTertiary;
- (UIColor *)bubbleIncoming;
- (UIColor *)bubbleOutgoing;
- (UIColor *)bubbleIncomingText;
- (UIColor *)bubbleOutgoingText;
- (UIColor *)navigationBarText;
- (UIColor *)destructiveColor;

- (CGGradientRef)createNavigationBarGradient;
- (CGGradientRef)createGlassGradientForRect:(CGRect)rect;

- (UIFont *)navigationTitleFont;
- (UIFont *)navigationButtonFont;
- (UIFont *)messageFont;
- (UIFont *)chatNameFont;
- (UIFont *)chatPreviewFont;

- (float)cornerRadius;
- (float)bubbleCornerRadius;
- (BOOL)shouldApplyGloss;
- (BOOL)shouldApplyBlur;
- (float)messageBubbleInset;

@end
