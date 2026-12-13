#import "TGNekroCommand.h"
#import "TGFuckDPILog.h"

#import <spawn.h>
#import <sys/wait.h>
#import <sys/stat.h>
#import <sys/sysctl.h>
#import <fcntl.h>
#import <unistd.h>

static NSString *const kFuckDPIUnsupportedOSOverrideKey = @"FuckDPIUnsupportedOSOverride_v5";

static const double kFirstUnsupportedOSRelease = 14.0;

@implementation TGNekroCommand

+ (double)osRelease
{
    static double release = -1.0;
    if (release < 0.0)
    {
        char value[256] = {0};
        size_t size = sizeof(value);
        release = (sysctlbyname("kern.osrelease", value, &size, NULL, 0) == 0) ? atof(value) : 0.0;
    }
    return release;
}

+ (BOOL)isOSSupported
{
    return [self osRelease] < kFirstUnsupportedOSRelease;
}

+ (NSString *)osVersionDescription
{
    char value[256] = {0};
    size_t size = sizeof(value);
    if (sysctlbyname("kern.osrelease", value, &size, NULL, 0) != 0)
        return @"неизвестная версия";
    return [NSString stringWithFormat:@"%@ (Darwin %s)",
            [self isOSSupported] ? @"iOS 5–6" : @"iOS 7 или новее", value];
}

+ (BOOL)unsupportedOSOverrideEnabled
{
    return [[NSUserDefaults standardUserDefaults] boolForKey:kFuckDPIUnsupportedOSOverrideKey];
}

+ (void)setUnsupportedOSOverrideEnabled:(BOOL)enabled
{
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setBool:enabled forKey:kFuckDPIUnsupportedOSOverrideKey];
    [defaults synchronize];
    FDPILog(@"nekro: unsupported-OS override %@ (%@)",
            enabled ? @"ENABLED" : @"disabled", [self osVersionDescription]);
}

+ (NSString *)enginePath
{
    NSFileManager *fm = [NSFileManager defaultManager];

    // Where the installer puts the helper. It ships inside LegacyGram — no
    // separate NekroWARP package is involved — but it is *run* from a system
    // path, not from inside the app container: an app spawning a setuid-root
    // binary out of its own sandboxed container is not something to rely on,
    // and the path that shipped working in 0.0.4/0.0.5 was a system one.
    NSString *installed = @"/usr/libexec/fuckdpid";
    if ([fm isExecutableFileAtPath:installed])
        return installed;

    // The copy inside the bundle. Present in every build, but only usable if
    // something gave it the setuid bit.
    NSString *bundled = [[NSBundle mainBundle] pathForResource:@"FuckDPID" ofType:nil];
    if (bundled != nil && [fm isExecutableFileAtPath:bundled])
        return bundled;

    // Last resort: a device that happens to have the standalone package.
    return @"/usr/bin/nekrowarp";
}

+ (TGNekroAvailability)availability
{
    NSString *path = [self enginePath];
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm isExecutableFileAtPath:path])
        return TGNekroMissing;

    // Executable is not enough. Without the setuid bit the helper runs as
    // mobile, setuid(0) fails, and opening a utun fails after the app has
    // already reported "connecting" — so the distinction is worth making before
    // anything is spawned.
    NSDictionary *attributes = [fm attributesOfItemAtPath:path error:nil];
    NSUInteger permissions = [[attributes objectForKey:NSFilePosixPermissions] unsignedIntegerValue];
    NSUInteger owner = [[attributes objectForKey:NSFileOwnerAccountID] unsignedIntegerValue];
    if ((permissions & S_ISUID) == 0 || owner != 0)
        return TGNekroNotPrivileged;

    if (![self isOSSupported] && ![self unsupportedOSOverrideEnabled])
        return TGNekroUnsupportedOS;

    return TGNekroReady;
}

+ (BOOL)isAvailable
{
    return [self availability] == TGNekroReady;
}

+ (int)run:(NSArray *)arguments
{
    return [self run:arguments output:NULL];
}

+ (int)run:(NSArray *)arguments output:(NSString **)output
{
    NSString *path = [self enginePath];
    NSUInteger count = [arguments count] + 1;
    char **argv = calloc(count + 1, sizeof(char *));
    argv[0] = strdup([path fileSystemRepresentation]);
    for (NSUInteger i = 0; i < [arguments count]; i++)
        argv[i + 1] = strdup([[arguments objectAtIndex:i] UTF8String]);

    NSString *stderrPath = nil;
    if (output == NULL) {
        NSString *home = NSHomeDirectory();
        if (home != nil)
            stderrPath = [home stringByAppendingPathComponent:@"Documents/fuckdpi-engine.err"];
    }

    int pipeFds[2] = { -1, -1 };
    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_t *actionsPtr = NULL;
    if (stderrPath != nil) {
        posix_spawn_file_actions_init(&actions);
        posix_spawn_file_actions_addopen(&actions, STDERR_FILENO,
                                         [stderrPath fileSystemRepresentation],
                                         O_WRONLY | O_CREAT | O_TRUNC, 0644);
        actionsPtr = &actions;
    }
    else if (output != NULL && pipe(pipeFds) == 0) {
        posix_spawn_file_actions_init(&actions);
        posix_spawn_file_actions_adddup2(&actions, pipeFds[1], STDOUT_FILENO);
        // stderr as well. The helper reports everything it tried — which DNS
        // answered, which API address it settled on, why it gave up — on stderr,
        // and none of that used to reach us; a failed registration looked
        // identical to every other failed registration. The one caller that
        // reads this output hunts for the JSON object inside the stream, so the
        // two being interleaved costs nothing.
        posix_spawn_file_actions_adddup2(&actions, pipeFds[1], STDERR_FILENO);
        posix_spawn_file_actions_addclose(&actions, pipeFds[0]);
        posix_spawn_file_actions_addclose(&actions, pipeFds[1]);
        actionsPtr = &actions;
    }

    char *envp[2] = { NULL, NULL };
    if ([self unsupportedOSOverrideEnabled])
        envp[0] = (char *)"NW_ALLOW_UNSUPPORTED_OS=1";

    pid_t pid = 0;
    int result = posix_spawn(&pid, [path fileSystemRepresentation], actionsPtr, NULL, argv, envp);

    if (actionsPtr != NULL)
        posix_spawn_file_actions_destroy(actionsPtr);

    if (pipeFds[1] >= 0) close(pipeFds[1]);   // parent keeps the read end only

    NSMutableData *collected = nil;
    if (result == 0 && pipeFds[0] >= 0) {
        // Drain before waiting: a helper that outgrows the pipe buffer would
        // block on write while we blocked in waitpid.
        collected = [NSMutableData data];
        uint8_t buf[4096];
        ssize_t n;
        while ((n = read(pipeFds[0], buf, sizeof(buf))) > 0)
            [collected appendBytes:buf length:(NSUInteger)n];
    }
    if (pipeFds[0] >= 0) close(pipeFds[0]);

    if (result == 0)
    {
        int status = 0;
        if (waitpid(pid, &status, 0) == pid && WIFEXITED(status))
            result = WEXITSTATUS(status);
        else
            result = -1;
    }
    else
    {
        FDPILog(@"nekro: spawn of %@ failed (%d)", path, result);
    }

    if (result != 0 && stderrPath != nil)
    {
        NSString *reason = [NSString stringWithContentsOfFile:stderrPath
                                                     encoding:NSUTF8StringEncoding
                                                        error:nil];
        NSArray *lines = [reason componentsSeparatedByString:@"\n"];
        for (NSString *line in lines)
        {
            if ([[line stringByTrimmingCharactersInSet:
                  [NSCharacterSet whitespaceCharacterSet]] length] == 0)
                continue;
            FDPILog(@"nekro: engine said: %@", line);
            break;
        }
    }

    if (output != NULL)
        *output = collected.length == 0 ? nil
            : [[NSString alloc] initWithData:collected encoding:NSUTF8StringEncoding];

    for (NSUInteger i = 0; i < count; i++)
        free(argv[i]);
    free(argv);
    return result;
}

@end
