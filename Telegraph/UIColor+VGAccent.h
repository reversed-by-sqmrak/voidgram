#import <UIKit/UIKit.h>

@interface UIColor (VGAccent)

+ (void)vg_installAccentSwizzle;
+ (UIColor *)vg_originalColorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha;
+ (UIColor *)vg_colorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha;

@end
