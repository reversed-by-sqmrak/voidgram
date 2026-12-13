// The module's own log channel. No syslogd runs on the device, so NSLog goes
// nowhere: this file logger is the only way to see what FuckDPI did.
//
// Nothing is recorded unless FuckDPILoggingEnabled_v5 is YES in NSUserDefaults —
// an empty log usually means that switch, not a crash.

#import <Foundation/Foundation.h>

FOUNDATION_EXPORT void FDPILog(NSString *format, ...);
FOUNDATION_EXPORT NSArray *FDPIGetLogs(void);
FOUNDATION_EXPORT void FDPIClearLogs(void);
