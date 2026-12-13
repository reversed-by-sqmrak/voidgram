#import "VGAccentPickerController.h"

#import "VGTheme.h"

@interface VGAccentPickerController ()

- (UISlider *)sliderWithY:(CGFloat)y title:(NSString *)title value:(float)value;
- (void)sliderChanged:(UISlider *)sender;
- (void)presetTapped:(UIButton *)sender;
- (void)vg_updatePreview;
- (void)vg_applyTheme;
- (UIImage *)rainbowImageWithWidth:(CGFloat)width height:(CGFloat)height;

@end

@implementation VGAccentPickerController

- (void)viewDidLoad
{
    [super viewDidLoad];

    [self setTitle:@"Акцент"];
    [self vg_applyTheme];

    CGRect bounds = self.view.bounds;
    CGFloat width = bounds.size.width;

    UIImageView *previewView = [[UIImageView alloc] initWithFrame:CGRectMake(width * 0.5f - 44.0f, 30.0f, 88.0f, 88.0f)];
    [self setPreviewView:previewView];
    [[previewView layer] setCornerRadius:44.0f];
    [[previewView layer] setMasksToBounds:YES];
    [[previewView layer] setBorderWidth:3.0f];
    [[previewView layer] setBorderColor:[[UIColor colorWithWhite:0.0f alpha:0.15f] CGColor]];
    [self.view addSubview:previewView];

    CGFloat bubbleWidth = width * 0.6f;

    UIView *previewBubbleIn = [[UIView alloc] initWithFrame:CGRectMake(20.0f, 140.0f, bubbleWidth, 36.0f)];
    [self setPreviewBubbleIn:previewBubbleIn];
    [[previewBubbleIn layer] setCornerRadius:14.0f];
    [[previewBubbleIn layer] setMasksToBounds:YES];
    [self.view addSubview:previewBubbleIn];

    UIView *previewBubbleOut = [[UIView alloc] initWithFrame:CGRectMake(width - 20.0f - bubbleWidth, 190.0f, bubbleWidth, 36.0f)];
    [self setPreviewBubbleOut:previewBubbleOut];
    [[previewBubbleOut layer] setCornerRadius:14.0f];
    [[previewBubbleOut layer] setMasksToBounds:YES];
    [self.view addSubview:previewBubbleOut];

    UILabel *incomingLabel = [[UILabel alloc] initWithFrame:CGRectMake(12.0f, 0.0f, bubbleWidth - 24.0f, 36.0f)];
    [incomingLabel setText:@"Входящее"];
    [incomingLabel setBackgroundColor:[UIColor clearColor]];
    [incomingLabel setFont:[UIFont systemFontOfSize:14.0f]];
    [incomingLabel setTag:177];
    [previewBubbleIn addSubview:incomingLabel];

    UILabel *outgoingLabel = [[UILabel alloc] initWithFrame:CGRectMake(12.0f, 0.0f, bubbleWidth - 24.0f, 36.0f)];
    [outgoingLabel setText:@"Исходящее"];
    [outgoingLabel setBackgroundColor:[UIColor clearColor]];
    [outgoingLabel setFont:[UIFont systemFontOfSize:14.0f]];
    [outgoingLabel setTextAlignment:NSTextAlignmentRight];
    [outgoingLabel setTag:178];
    [previewBubbleOut addSubview:outgoingLabel];

    VGTheme *theme = [VGTheme shared];
    [self setHueSlider:[self sliderWithY:270.0f title:@"Оттенок" value:[theme accentHue]]];
    [self setSatSlider:[self sliderWithY:330.0f title:@"Насыщенность" value:[theme accentSaturation]]];
    [self setBriSlider:[self sliderWithY:390.0f title:@"Яркость" value:[theme accentBrightness]]];

    CGFloat rainbowWidth = width - 20.0f;
    UIImageView *rainbowBar = [[UIImageView alloc] initWithFrame:CGRectMake(20.0f, 300.0f, rainbowWidth, 8.0f)];
    [self setRainbowBar:rainbowBar];
    [rainbowBar setImage:[self rainbowImageWithWidth:rainbowWidth height:8.0f]];
    [[rainbowBar layer] setCornerRadius:4.0f];
    [[rainbowBar layer] setMasksToBounds:YES];
    [self.view addSubview:rainbowBar];

    NSArray *presets = @[
        @[@0.6, @"Blue"],
        @[@0.75, @"Void"],
        @[@0.0, @"Red"],
        @[@0.08, @"Orange"],
        @[@0.14, @"Yellow"],
        @[@0.33, @"Green"],
        @[@0.5, @"Cyan"],
        @[@0.8, @"Pink"],
        @[@0.9, @"Magenta"]
    ];
    NSUInteger presetCount = [presets count];
    if (presetCount != 0) {
        CGFloat available = rainbowWidth - (CGFloat)(8 * (NSInteger)presetCount - 8);
        CGFloat diameter = MIN(40.0f, available / (CGFloat)presetCount);
        CGFloat step = diameter + 8.0f;
        for (NSUInteger index = 0; index < presetCount; index++) {
            float hue = [[[presets objectAtIndexedSubscript:index] objectAtIndexedSubscript:0] floatValue];
            UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
            [button setFrame:CGRectMake(step * (CGFloat)index + 20.0f, 440.0f, diameter, diameter)];
            [[button layer] setCornerRadius:diameter * 0.5f];
            [[button layer] setMasksToBounds:YES];
            [button setBackgroundColor:[UIColor colorWithHue:hue saturation:0.85f brightness:0.95f alpha:1.0f]];
            [button setTag:(NSInteger)(hue * 1000.0f)];
            [[button layer] setBorderWidth:1.0f];
            [[button layer] setBorderColor:[[UIColor colorWithWhite:0.0f alpha:0.15f] CGColor]];
            [button addTarget:self action:@selector(presetTapped:) forControlEvents:UIControlEventTouchUpInside];
            [self.view addSubview:button];
        }
    }

    [self vg_updatePreview];
}

- (UISlider *)sliderWithY:(CGFloat)y title:(NSString *)title value:(float)value
{
    CGFloat width = self.view.bounds.size.width - 20.0f;

    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(20.0f, y - 22.0f, width, 18.0f)];
    [label setText:title];
    [label setFont:[UIFont boldSystemFontOfSize:13.0f]];
    [label setBackgroundColor:[UIColor clearColor]];
    [label setTextColor:[[VGTheme shared] textSecondary]];
    [label setTag:(NSInteger)y + 3072];
    [self.view addSubview:label];

    UISlider *slider = [[UISlider alloc] initWithFrame:CGRectMake(20.0f, y, width, 30.0f)];
    [slider setMinimumValue:0.0f];
    [slider setMaximumValue:1.0f];
    [slider setValue:value];
    [slider addTarget:self action:@selector(sliderChanged:) forControlEvents:UIControlEventValueChanged];
    [self.view addSubview:slider];

    return slider;
}

- (void)sliderChanged:(UISlider *)sender
{
    VGTheme *theme = [VGTheme shared];
    if (sender == self.hueSlider) {
        [theme setAccentHue:[sender value]];
    } else if (sender == self.satSlider) {
        [theme setAccentSaturation:[sender value]];
    } else if (sender == self.briSlider) {
        [theme setAccentBrightness:[sender value]];
    }
    [self vg_updatePreview];
}

- (void)presetTapped:(UIButton *)sender
{
    double hue = (double)(int)[sender tag] / 1000.0;
    [[VGTheme shared] setAccentHue:(float)hue];
    [self.hueSlider setValue:(float)hue];
    [self vg_updatePreview];
}

- (void)vg_updatePreview
{
    VGTheme *theme = [VGTheme shared];
    [self.previewView setBackgroundColor:[theme accentColor]];
    [self.previewBubbleIn setBackgroundColor:[theme bubbleIncoming]];
    [self.previewBubbleOut setBackgroundColor:[theme bubbleOutgoing]];
    [(UILabel *)[self.previewBubbleIn viewWithTag:177] setTextColor:[theme bubbleIncomingText]];
    [(UILabel *)[self.previewBubbleOut viewWithTag:178] setTextColor:[theme bubbleOutgoingText]];
}

- (void)vg_applyTheme
{
    [self.view setBackgroundColor:[[VGTheme shared] backgroundPrimary]];
}

- (UIImage *)rainbowImageWithWidth:(CGFloat)width height:(CGFloat)height
{
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(width, height), NO, 0.0f);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();

    NSMutableArray *colors = [NSMutableArray array];
    for (int index = 0; index < 13; index++) {
        CGFloat hue = (CGFloat)index / 12.0f;
        UIColor *color = [UIColor colorWithHue:hue saturation:0.85f brightness:0.95f alpha:1.0f];
        [colors addObject:(__bridge id)[color CGColor]];
    }

    CGGradientRef gradient = CGGradientCreateWithColors(colorSpace, (__bridge CFArrayRef)colors, NULL);
    CGContextDrawLinearGradient(context, gradient, CGPointMake(0.0f, 0.0f), CGPointMake(width, 0.0f), 0);
    CGGradientRelease(gradient);
    CGColorSpaceRelease(colorSpace);

    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return image;
}

@end
