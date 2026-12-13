#import "VGNavigationBar.h"

#import "VGTheme.h"

@implementation VGNavigationBar

- (id)initWithFrame:(CGRect)frame
{
    self = [super initWithFrame:frame];
    if (self != nil) {
        [self vg_applyTheme];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(vg_themeChanged) name:VGThemeDidChangeNotification object:nil];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)vg_themeChanged
{
    [self vg_applyTheme];
    [self setNeedsDisplay];
}

- (void)vg_applyTheme
{
    VGTheme *theme = [VGTheme shared];
    NSMutableDictionary *attributes = [NSMutableDictionary dictionary];
    [attributes setObject:[theme navigationBarText] forKeyedSubscript:UITextAttributeTextColor];
    [attributes setObject:[theme navigationTitleFont] forKeyedSubscript:UITextAttributeFont];
    if ([theme shouldApplyGloss]) {
        [attributes setObject:[UIColor colorWithWhite:0.0f alpha:0.5f] forKeyedSubscript:UITextAttributeTextShadowColor];
        [attributes setObject:[NSValue valueWithUIOffset:UIOffsetMake(0.0f, -1.0f)] forKeyedSubscript:UITextAttributeTextShadowOffset];
    }
    [self setTitleTextAttributes:attributes];
    [self setTintColor:[theme navigationBarText]];
}

- (void)drawRect:(CGRect)rect
{
    VGTheme *theme = [VGTheme shared];
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);

    CGGradientRef gradient = [theme createNavigationBarGradient];
    CGContextDrawLinearGradient(context, gradient, CGPointMake(0.0f, 0.0f), CGPointMake(0.0f, rect.size.height), 0);
    CGGradientRelease(gradient);

    if ([theme shouldApplyGloss]) {
        CGContextSetFillColorWithColor(context, [[UIColor colorWithWhite:1.0f alpha:0.3f] CGColor]);
        CGContextFillRect(context, CGRectMake(0.0f, 0.0f, rect.size.width, rect.size.height * 0.5f));
    }

    if (![theme shouldApplyGloss]) {
        CGContextSetFillColorWithColor(context, [[theme accentColor] CGColor]);
        CGContextFillRect(context, CGRectMake(0.0f, rect.size.height - 1.5f, rect.size.width, 1.5f));
    }

    CGContextSetStrokeColorWithColor(context, [[theme separatorColor] CGColor]);
    CGContextSetLineWidth(context, 0.5f);
    CGContextMoveToPoint(context, 0.0f, rect.size.height - 0.5f);
    CGContextAddLineToPoint(context, rect.size.width, rect.size.height - 0.5f);
    CGContextStrokePath(context);

    CGContextRestoreGState(context);
}

@end
