// ShitDownloader — installing .ipa and .deb files received in a chat.
//
// Both kinds go through PkgInstallD, a setuid-root helper that ships in the
// bundle and is installed to /usr/libexec by the package's postinst. Neither can
// be done from the app itself:
//
//   .deb — dpkg needs root, and the app runs as mobile.
//
//   .ipa — MobileInstallationInstall is gated on the caller's entitlements. The
//          app is fakesigned with an application-identifier and nothing else, so
//          called in-process it simply returns -1; the helper carries
//          platform-application and com.apple.private.mobileinstall.allowedSPI
//          and installs as mobile. Unsigned packages still need AppSync, which
//          hooks installd rather than the caller.
//
// Without the helper the app cannot install anything and says so instead of
// failing quietly.

#import <Foundation/Foundation.h>

typedef enum
{
    TGPackageKindNone = 0,
    TGPackageKindIpa,
    TGPackageKindDeb
} TGPackageKind;

@interface TGPackageInstaller : NSObject

+ (TGPackageKind)kindForURL:(NSURL *)url;

// YES when this file is something we could install at all.
+ (BOOL)canInstallURL:(NSURL *)url;

// nil when a package of this kind is installable. Otherwise the reason, ready
// to show.
+ (NSString *)unavailableReasonForKind:(TGPackageKind)kind;

// "fsrgteam.legacygram 0.0.5-3" for a .deb, the file name for an .ipa.
// Blocks briefly for .deb (asks the helper); call off the main thread.
+ (NSString *)describeURL:(NSURL *)url;

// Runs off the main thread, reports back on the main thread.
+ (void)installURL:(NSURL *)url completion:(void (^)(BOOL success, NSString *message))completion;

// Restarts SpringBoard, which takes this app down with it. Offered after an
// install because most packages do nothing until it happens. Returns as soon as
// the request is placed; there is nothing to report afterwards.
+ (void)respring;

@end
