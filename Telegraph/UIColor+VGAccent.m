#import "UIColor+VGAccent.h"

#import <objc/runtime.h>
#import <math.h>

#import "VGTheme.h"

@interface VGTheme (VGAccentPrivate)

- (float)cachedAccentHue;
- (float)cachedAccentSaturation;
- (float)cachedAccentBrightness;

@end

static IMP VGOriginalColorWithRedGreenBlueAlphaIMP = NULL;

@implementation UIColor (VGAccent)

+ (void)vg_installAccentSwizzle
{
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        Method original = class_getClassMethod([UIColor class], @selector(colorWithRed:green:blue:alpha:));
        Method replacement = class_getClassMethod([UIColor class], @selector(vg_colorWithRed:green:blue:alpha:));
        if (original != NULL && replacement != NULL) {
            VGOriginalColorWithRedGreenBlueAlphaIMP = method_getImplementation(original);
            method_exchangeImplementations(original, replacement);
        }
    });
}

+ (UIColor *)vg_originalColorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha
{
    if (VGOriginalColorWithRedGreenBlueAlphaIMP != NULL) {
        id (*originalIMP)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat) = (id (*)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat))VGOriginalColorWithRedGreenBlueAlphaIMP;
        return originalIMP(self, @selector(colorWithRed:green:blue:alpha:), red, green, blue, alpha);
    }
    return [UIColor colorWithRed:red green:green blue:blue alpha:alpha];
}

+ (UIColor *)vg_colorWithRed:(CGFloat)red green:(CGFloat)green blue:(CGFloat)blue alpha:(CGFloat)alpha
{
    BOOL isTelegramAccent = fabsf((float)red - 0.2f) < 0.03f && fabsf((float)green - 0.46f) < 0.03f && fabsf((float)blue - 0.78f) < 0.03f;
    if (isTelegramAccent) {
        VGTheme *theme = [VGTheme shared];
        return [UIColor colorWithHue:[theme cachedAccentHue]
                          saturation:[theme cachedAccentSaturation]
                          brightness:[theme cachedAccentBrightness]
                               alpha:alpha];
    }

    if (VGOriginalColorWithRedGreenBlueAlphaIMP != NULL) {
        id (*originalIMP)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat) = (id (*)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat))VGOriginalColorWithRedGreenBlueAlphaIMP;
        return originalIMP(self, @selector(colorWithRed:green:blue:alpha:), red, green, blue, alpha);
    }
    return [UIColor colorWithRed:red green:green blue:blue alpha:alpha];
}

@end
