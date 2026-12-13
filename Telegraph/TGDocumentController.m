#import "TGDocumentController.h"

#import "../submodules/LegacyComponents/LegacyComponents/LegacyComponents.h"

#import <MobileCoreServices/MobileCoreServices.h>
#import "../submodules/LegacyComponents/LegacyComponents/TGMediaAssetsUtils.h"
#import "TGAppDelegate.h"

#import "TGShareMenu.h"
#import "TGPackageInstaller.h"
#import "TGCustomAlertView.h"

#import "TGLegacyComponentsContext.h"

@interface TGFilePreviewItem : NSObject <QLPreviewItem>

@property (nonatomic, strong) NSURL *previewItemURL;
@property (nonatomic, strong) NSString *previewItemTitle;

@end

@implementation TGFilePreviewItem

@end

@interface TGDocumentController () <QLPreviewControllerDelegate, QLPreviewControllerDataSource, UIDocumentInteractionControllerDelegate>
{
    TGFilePreviewItem *_item;
    int32_t _messageId;
    SMetaDisposable *_fullscreenDisposable;
    UIDocumentInteractionController *_openInController;
    bool _didPresentOpenInFallback;
}

@end

@implementation TGDocumentController

- (instancetype)initWithURL:(NSURL *)url messageId:(int32_t)messageId
{
    self = [super init];
    if (self != nil)
    {
        self.delegate = self;
        self.dataSource = self;
        
        _messageId = messageId;
        
        _item = [[TGFilePreviewItem alloc] init];
        _item.previewItemURL = url;
        _item.previewItemTitle = [url lastPathComponent];
        
        if (iosMajorVersion() < 7)
            self.wantsFullScreenLayout = false;
        
        if ([[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad && iosMajorVersion() < 9)
        {
            [self.navigationItem setLeftBarButtonItem:[[UIBarButtonItem alloc] initWithTitle:TGLocalized(@"Common.Done") style:UIBarButtonItemStyleDone target:self action:@selector(donePressed)]];
        }
        
        _fullscreenDisposable = [[SMetaDisposable alloc] init];
    }
    return self;
}

- (void)dealloc
{
    [_fullscreenDisposable dispose];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
        
    [self.navigationController setNavigationBarHidden:false animated:animated];
    
    if (_previewMode)
    {
        UIView *view = [[[self.view.subviews lastObject] subviews] lastObject];
        if ([view isKindOfClass:[UINavigationBar class]])
            ((UINavigationBar *)view).hidden = true;
    }
}

- (void)viewDidAppear:(BOOL)animated
{
    [super viewDidAppear:animated];
    
    // A .ipa or .deb cannot be previewed, so without this it would go straight to
    // "Open in…" — which on a jailbroken device is not what anyone wants from a
    // build someone just sent them. Offer to install it instead. This is the
    // shared-media path; the one from a conversation is intercepted earlier, in
    // TGModernConversationController, which never gets this far for such files.
    if (!_previewMode && !_didPresentOpenInFallback && [TGPackageInstaller canInstallURL:_item.previewItemURL])
    {
        _didPresentOpenInFallback = true;
        [self offerInstall];
    }
    else if (!_previewMode && !_didPresentOpenInFallback && ![QLPreviewController canPreviewItem:_item])
    {
        _didPresentOpenInFallback = true;
        _openInController = [UIDocumentInteractionController interactionControllerWithURL:_item.previewItemURL];
        _openInController.delegate = self;
        
        CGRect sourceRect = CGRectMake(CGFloor(self.view.bounds.size.width / 2.0f), CGFloor(self.view.bounds.size.height / 2.0f), 1.0f, 1.0f);
        if (![_openInController presentOpenInMenuFromRect:sourceRect inView:self.view animated:true])
            _openInController = nil;
    }
    
    __weak TGDocumentController *weakSelf = self;
    [_fullscreenDisposable setDisposable:[[(TGNavigationBar *)self.navigationController.navigationBar hiddenSignal] startWithNext:^(NSNumber *next)
    {
        __strong TGDocumentController *strongSelf = weakSelf;
        [strongSelf setStatusBarHidden:next.boolValue];
    }]];
}

#pragma mark - Installing packages

- (void)offerInstall
{
    NSURL *url = _item.previewItemURL;

    NSString *unavailable = [TGPackageInstaller unavailableReasonForKind:[TGPackageInstaller kindForURL:url]];
    if (unavailable != nil)
    {
        [self showInstallerMessage:unavailable];
        return;
    }

    // describeURL: asks the helper about a .deb, so it must not run on the main
    // thread; the confirmation then names the package rather than the file.
    __weak TGDocumentController *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        NSString *description = [TGPackageInstaller describeURL:url];
        TGDispatchOnMainThread(^
        {
            [TGCustomAlertView presentAlertWithTitle:@"Установить пакет?" message:description cancelButtonTitle:TGLocalized(@"Common.Cancel") okButtonTitle:@"Установить" completionBlock:^(bool okButtonPressed)
            {
                if (!okButtonPressed)
                    return;

                [TGPackageInstaller installURL:url completion:^(BOOL success, NSString *message)
                {
                    __strong TGDocumentController *strongSelf = weakSelf;
                    [strongSelf showInstallerMessage:message offerRespring:success];
                }];
            }];
        });
    });
}

- (void)showInstallerMessage:(NSString *)message
{
    [self showInstallerMessage:message offerRespring:false];
}

// Most packages do nothing until SpringBoard restarts, so a finished install
// offers it. Only after a success — there is nothing for a respring to bring up
// otherwise.
- (void)showInstallerMessage:(NSString *)message offerRespring:(bool)offerRespring
{
    [TGCustomAlertView presentAlertWithTitle:@"Установка" message:message cancelButtonTitle:TGLocalized(@"Common.OK") okButtonTitle:offerRespring ? @"Респринг" : nil completionBlock:^(bool okButtonPressed)
    {
        if (okButtonPressed)
            [TGPackageInstaller respring];
    }];
}

- (void)setStatusBarHidden:(bool)hidden
{
    [UIView animateWithDuration:0.3 animations:^{
        [[TGLegacyComponentsContext shared] setApplicationStatusBarAlpha:hidden ? 0.0f : 1.0f];
    }];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    
    [self.navigationController setToolbarHidden:true animated:animated];
    
    [self setStatusBarHidden:false];
}

- (void)donePressed
{
    if (iosMajorVersion() >= 8)
        [self.presentingViewController dismissViewControllerAnimated:false completion:nil];
    else
        [self.presentingViewController dismissViewControllerAnimated:true completion:nil];
}

- (NSInteger)numberOfPreviewItemsInPreviewController:(QLPreviewController *)__unused controller
{
    return 1;
}

- (id<QLPreviewItem>)previewController:(QLPreviewController *)__unused controller previewItemAtIndex:(NSInteger)__unused index
{
    return _item;
}

- (UIViewController *)documentInteractionControllerViewControllerForPreview:(UIDocumentInteractionController *)__unused controller
{
    return self;
}

- (void)documentInteractionControllerDidDismissOpenInMenu:(UIDocumentInteractionController *)__unused controller
{
    _openInController = nil;
}

- (BOOL)prefersStatusBarHidden
{
    return true;
}

- (UIStatusBarStyle)preferredStatusBarStyle
{
    return [[TGLegacyComponentsContext shared] prefersLightStatusBar] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault;
}

@end
