#import <UIKit/UIKit.h>

@interface VGAccentPickerController : UIViewController

@property (nonatomic, strong) UIImageView *previewView;
@property (nonatomic, strong) UISlider *hueSlider;
@property (nonatomic, strong) UISlider *satSlider;
@property (nonatomic, strong) UISlider *briSlider;
@property (nonatomic, strong) UIImageView *rainbowBar;
@property (nonatomic, strong) UIView *previewBubbleOut;
@property (nonatomic, strong) UIView *previewBubbleIn;

@end
