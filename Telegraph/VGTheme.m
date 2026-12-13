#import "VGTheme.h"

#import <string.h>

NSString *const VGThemeDidChangeNotification = @"VGThemeDidChange";

static float VGAccentHueCache = -1.0f;
static float VGAccentSaturationCache = -1.0f;
static float VGAccentBrightnessCache = -1.0f;

static const CGFloat VGClassicNavigationBarGradient[8] = {
    0.32f, 0.55f, 0.82f, 1.0f,
    0.16f, 0.35f, 0.62f, 1.0f
};

static const CGFloat VGGlassNavigationBarGradient[8] = {
    0.94f, 0.97f, 1.0f, 1.0f,
    0.82f, 0.9f, 0.98f, 1.0f
};

static const CGFloat VGVoidNavigationBarGradient[8] = {
    0.14f, 0.1f, 0.2f, 1.0f,
    0.06f, 0.04f, 0.1f, 1.0f
};

static const CGFloat VGDarkGlassGradient[12] = {
    0.25f, 0.2f, 0.4f, 0.85f,
    0.15f, 0.1f, 0.25f, 0.7f,
    0.08f, 0.05f, 0.15f, 0.95f
};

static const CGFloat VGLightGlassGradient[12] = {
    1.0f, 1.0f, 1.0f, 0.55f,
    1.0f, 1.0f, 1.0f, 0.25f,
    0.9f, 0.9f, 0.95f, 0.45f
};

static const CGFloat VGGlassGradientLocations[3] = { 0.0f, 0.5f, 1.0f };

@interface VGTheme ()

- (void)notifyChanged;
- (void)notifyAccentChanged;
- (float)cachedAccentHue;
- (float)cachedAccentSaturation;
- (float)cachedAccentBrightness;
- (void)vg_invalidateAccentCache;

@end

@implementation VGTheme

+ (VGTheme *)shared
{
    static VGTheme *sharedTheme = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sharedTheme = [[VGTheme alloc] init];
        // reading the persisted style without going through the setter avoids a
        // notification before any observer exists
        sharedTheme->_style = (int)[[NSUserDefaults standardUserDefaults] integerForKey:@"VG_theme_style"];
    });
    return sharedTheme;
}

- (void)setStyle:(int)style
{
    if (_style != style) {
        _style = style;
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        [defaults setInteger:style forKey:@"VG_theme_style"];
        [defaults synchronize];
        [self notifyChanged];
    }
}

- (void)notifyChanged
{
    [[NSNotificationCenter defaultCenter] postNotificationName:VGThemeDidChangeNotification object:self];
}

- (BOOL)isDark
{
    return _style == 2;
}

- (float)accentHue
{
    NSNumber *stored = [[NSUserDefaults standardUserDefaults] objectForKey:@"VG_accent_hue"];
    if (stored != nil)
        return [stored floatValue];
    return 0.6f;
}

- (void)setAccentHue:(float)hue
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:[NSNumber numberWithFloat:hue] forKey:@"VG_accent_hue"];
    [defaults synchronize];
    [self vg_invalidateAccentCache];
    [self notifyAccentChanged];
}

- (float)accentSaturation
{
    NSNumber *stored = [[NSUserDefaults standardUserDefaults] objectForKey:@"VG_accent_sat"];
    if (stored != nil)
        return [stored floatValue];
    return 0.85f;
}

- (void)setAccentSaturation:(float)saturation
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:[NSNumber numberWithFloat:saturation] forKey:@"VG_accent_sat"];
    [defaults synchronize];
    [self vg_invalidateAccentCache];
    [self notifyAccentChanged];
}

- (float)accentBrightness
{
    NSNumber *stored = [[NSUserDefaults standardUserDefaults] objectForKey:@"VG_accent_bri"];
    if (stored != nil)
        return [stored floatValue];
    return 0.95f;
}

- (void)setAccentBrightness:(float)brightness
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:[NSNumber numberWithFloat:brightness] forKey:@"VG_accent_bri"];
    [defaults synchronize];
    [self vg_invalidateAccentCache];
    [self notifyAccentChanged];
}

- (void)setAccentFromColor:(UIColor *)color
{
    CGFloat hue = 0.0f;
    CGFloat saturation = 0.0f;
    CGFloat brightness = 0.0f;
    CGFloat alpha = 0.0f;
    if ([color getHue:&hue saturation:&saturation brightness:&brightness alpha:&alpha]) {
        [self setAccentHue:(float)hue];
        [self setAccentSaturation:(float)saturation];
        [self setAccentBrightness:(float)brightness];
    }
}

- (void)resetAccentToDefault
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults removeObjectForKey:@"VG_accent_hue"];
    [defaults removeObjectForKey:@"VG_accent_sat"];
    [defaults removeObjectForKey:@"VG_accent_bri"];
    [defaults synchronize];
    [self vg_invalidateAccentCache];
    [self notifyAccentChanged];
}

- (void)notifyAccentChanged
{
    [[NSNotificationCenter defaultCenter] postNotificationName:@"VGAccentDidChange" object:self];
    [self notifyChanged];
}

- (float)cachedAccentHue
{
    if (VGAccentHueCache < 0.0f)
        VGAccentHueCache = [self accentHue];
    return VGAccentHueCache;
}

- (float)cachedAccentSaturation
{
    if (VGAccentSaturationCache < 0.0f)
        VGAccentSaturationCache = [self accentSaturation];
    return VGAccentSaturationCache;
}

- (float)cachedAccentBrightness
{
    if (VGAccentBrightnessCache < 0.0f)
        VGAccentBrightnessCache = [self accentBrightness];
    return VGAccentBrightnessCache;
}

- (void)vg_invalidateAccentCache
{
    VGAccentHueCache = -1.0f;
    VGAccentSaturationCache = -1.0f;
    VGAccentBrightnessCache = -1.0f;
}

- (UIColor *)accentColor
{
    float hue = [self cachedAccentHue];
    float saturation = [self cachedAccentSaturation];
    float brightness = [self cachedAccentBrightness];
    switch (_style) {
        case 0:
            return [UIColor colorWithHue:0.6f saturation:0.74f brightness:0.2f alpha:1.0f];
        case 1:
            return [UIColor colorWithHue:hue saturation:saturation * 0.9f brightness:brightness alpha:1.0f];
        default:
            return [UIColor colorWithHue:hue saturation:saturation brightness:brightness alpha:1.0f];
    }
}

- (UIColor *)accentColorHighlighted
{
    UIColor *accentColor = [self accentColor];
    CGFloat hue = 0.0f;
    CGFloat saturation = 0.0f;
    CGFloat brightness = 0.0f;
    CGFloat alpha = 0.0f;
    [accentColor getHue:&hue saturation:&saturation brightness:&brightness alpha:&alpha];
    float highlightedBrightness = (float)brightness * 0.75f;
    if (highlightedBrightness < 0.0f)
        highlightedBrightness = 0.0f;
    return [UIColor colorWithHue:hue saturation:saturation brightness:highlightedBrightness alpha:alpha];
}

- (UIColor *)backgroundPrimary
{
    switch (_style) {
        case 0:
            return [UIColor colorWithPatternImage:[UIImage imageNamed:@"bg_linen.png"]];
        case 1:
            return [UIColor colorWithWhite:0.97f alpha:1.0f];
        case 2:
            return [UIColor colorWithWhite:0.08f alpha:1.0f];
        default:
            return [UIColor whiteColor];
    }
}

- (UIColor *)backgroundSecondary
{
    switch (_style) {
        case 1:
            return [UIColor colorWithWhite:0.94f alpha:1.0f];
        case 2:
            return [UIColor colorWithWhite:0.13f alpha:1.0f];
        default:
            return [UIColor whiteColor];
    }
}

- (UIColor *)backgroundTertiary
{
    switch (_style) {
        case 0:
            return [UIColor colorWithWhite:0.92f alpha:1.0f];
        case 1:
            return [UIColor colorWithWhite:0.9f alpha:1.0f];
        case 2:
            return [UIColor colorWithWhite:0.18f alpha:1.0f];
        default:
            return [UIColor lightGrayColor];
    }
}

- (UIColor *)separatorColor
{
    if (_style == 2)
        return [UIColor colorWithWhite:0.25f alpha:1.0f];
    return [UIColor colorWithWhite:0.0f alpha:0.15f];
}

- (UIColor *)textPrimary
{
    return [self isDark] ? [UIColor whiteColor] : [UIColor blackColor];
}

- (UIColor *)textSecondary
{
    return [UIColor colorWithWhite:([self isDark] ? 0.65f : 0.45f) alpha:1.0f];
}

- (UIColor *)textTertiary
{
    return [UIColor colorWithWhite:([self isDark] ? 0.45f : 0.65f) alpha:1.0f];
}

- (UIColor *)bubbleIncoming
{
    switch (_style) {
        case 1:
            return [UIColor colorWithWhite:0.98f alpha:1.0f];
        case 2:
            return [UIColor colorWithWhite:0.18f alpha:1.0f];
        default:
            return [UIColor whiteColor];
    }
}

- (UIColor *)bubbleOutgoing
{
    switch (_style) {
        case 1:
            return [self accentColor];
        case 2:
            return [UIColor colorWithHue:[self cachedAccentHue]
                              saturation:[self cachedAccentSaturation] * 0.55f
                              brightness:[self cachedAccentBrightness] * 0.55f
                                   alpha:1.0f];
        default:
            return [UIColor colorWithHue:0.24f saturation:0.31f brightness:0.94f alpha:1.0f];
    }
}

- (UIColor *)bubbleIncomingText
{
    return [self isDark] ? [UIColor whiteColor] : [UIColor blackColor];
}

- (UIColor *)bubbleOutgoingText
{
    if (_style == 1 || _style == 2)
        return [UIColor whiteColor];
    return [UIColor blackColor];
}

- (UIColor *)navigationBarText
{
    if (_style == 1)
        return [UIColor blackColor];
    return [UIColor whiteColor];
}

- (UIColor *)destructiveColor
{
    return [UIColor colorWithRed:0.9f green:0.24f blue:0.2f alpha:1.0f];
}

- (CGGradientRef)createNavigationBarGradient
{
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    const CGFloat *components = NULL;
    switch (_style) {
        case 0:
            components = VGClassicNavigationBarGradient;
            break;
        case 1:
            components = VGGlassNavigationBarGradient;
            break;
        case 2:
            components = VGVoidNavigationBarGradient;
            break;
        default:
            break;
    }
    CGFloat copiedComponents[8] = { 0.0f };
    if (components != NULL)
        memcpy(copiedComponents, components, sizeof(copiedComponents));
    CGGradientRef gradient = CGGradientCreateWithColorComponents(colorSpace, copiedComponents, NULL, 2);
    CGColorSpaceRelease(colorSpace);
    return gradient;
}

- (CGGradientRef)createGlassGradientForRect:(CGRect)rect
{
    // the rect is part of the original api but never affects the gradient
    (void)rect;
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
    const CGFloat *components = (_style == 2) ? VGDarkGlassGradient : VGLightGlassGradient;
    CGGradientRef gradient = CGGradientCreateWithColorComponents(colorSpace, components, VGGlassGradientLocations, 3);
    CGColorSpaceRelease(colorSpace);
    return gradient;
}

- (UIFont *)navigationTitleFont
{
    if ([self isDark])
        return [UIFont fontWithName:@"Menlo-Bold" size:18.0f];
    return [UIFont boldSystemFontOfSize:20.0f];
}

- (UIFont *)navigationButtonFont
{
    if ([self isDark])
        return [UIFont fontWithName:@"Menlo" size:14.0f];
    return [UIFont boldSystemFontOfSize:14.0f];
}

- (UIFont *)messageFont
{
    if ([self isDark])
        return [UIFont fontWithName:@"Menlo" size:15.0f];
    return [UIFont systemFontOfSize:15.0f];
}

- (UIFont *)chatNameFont
{
    if ([self isDark])
        return [UIFont fontWithName:@"Menlo-Bold" size:15.0f];
    return [UIFont boldSystemFontOfSize:15.0f];
}

- (UIFont *)chatPreviewFont
{
    if ([self isDark])
        return [UIFont fontWithName:@"Menlo" size:13.0f];
    return [UIFont systemFontOfSize:13.0f];
}

- (float)cornerRadius
{
    switch (_style) {
        case 1:
            return 14.0f;
        case 2:
            return 6.0f;
        default:
            return 8.0f;
    }
}

- (float)bubbleCornerRadius
{
    return [self cornerRadius] + 4.0f;
}

- (BOOL)shouldApplyGloss
{
    return _style == 0;
}

- (BOOL)shouldApplyBlur
{
    return _style == 1 || _style == 2;
}

- (float)messageBubbleInset
{
    return [self isDark] ? 12.0f : 8.0f;
}

@end
