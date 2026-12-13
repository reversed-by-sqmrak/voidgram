// Privileged half of ShitDownloader, the in-app package installer.
//
// Both halves of the job need a process that is not the app:
//
//   .deb — dpkg needs root, and the app runs as mobile.
//
//   .ipa — MobileInstallationInstall is gated on the caller's entitlements, not
//          on being root: without platform-application and allowedSPI it just
//          returns -1. The app cannot carry those — it is fakesigned with an
//          application-identifier and nothing else — but this helper can, and
//          does (entitlements.plist). It installs as mobile, like every other
//          app on the device. Unsigned packages still need AppSync, which hooks
//          installd rather than the caller.
//
// The binary ships inside the app bundle and the package's postinst installs it
// to /usr/libexec with mode 4755 root:wheel. The setuid bit is there for dpkg;
// the .ipa half drops straight back to mobile.
//
// It is deliberately *not* part of FuckDPID. That helper is a general WARP
// tunnel and has no business knowing about packages, the same way it has no
// business knowing about Telegram.
//
//   pkginstalld info    /abs/path.deb            → prints "<package> <version>"
//   pkginstalld install /abs/path.{deb,ipa}      → installs it; output on stdout
//
// Only these two verbs, only absolute paths, only .deb and .ipa: this thing runs
// as root and should be able to do as little as possible.

#import <Foundation/Foundation.h>

#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/stat.h>
#include <spawn.h>
#include <sys/sysctl.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>
#include <string.h>

extern char **environ;

static const uid_t kMobileUid = 501;
static const gid_t kMobileGid = 501;

typedef int (*MIInstallFunction)(NSString *, NSDictionary *, void *, NSString *);

static int runTool(const char *path, char *const argv[])
{
    pid_t pid = 0;
    int result = posix_spawn(&pid, path, NULL, NULL, argv, environ);
    if (result != 0)
        return -1;

    int status = 0;
    if (waitpid(pid, &status, 0) != pid || !WIFEXITED(status))
        return -1;
    return WEXITSTATUS(status);
}

static BOOL hasExtension(const char *path, const char *extension)
{
    size_t len = strlen(path);
    size_t extensionLen = strlen(extension);
    return len > extensionLen && strcmp(path + len - extensionLen, extension) == 0;
}

// Installs the .ipa as mobile. Privileges are dropped in this very process and
// nothing is forked: MobileInstallationInstall talks to installd over mach, and
// a fork without a following exec leaves that machinery in a state where the
// call simply returns -1. Dropping first also means the installed bundle ends up
// owned by the user that owns every other app.
static int installIpa(const char *path)
{
    if (geteuid() == 0)
    {
        setgid(kMobileGid);
        setuid(kMobileUid);
    }

    if (getuid() != kMobileUid || geteuid() != kMobileUid)
    {
        fprintf(stderr, "cannot become mobile\n");
        return 77;
    }

    void *framework = dlopen("/System/Library/PrivateFrameworks/MobileInstallation.framework/MobileInstallation", RTLD_LAZY);
    if (framework == NULL)
    {
        fprintf(stderr, "cannot load MobileInstallation: %s\n", dlerror());
        return 69;
    }

    MIInstallFunction install = (MIInstallFunction)dlsym(framework, "MobileInstallationInstall");
    if (install == NULL)
    {
        fprintf(stderr, "MobileInstallationInstall is unavailable\n");
        return 69;
    }

    NSString *target = [NSString stringWithUTF8String:path];
    NSDictionary *options = [NSDictionary dictionaryWithObjectsAndKeys:
                             @"User", @"ApplicationType",
                             [NSNumber numberWithBool:YES], @"AllowInstallLocalProvisioned",
                             nil];
    int result = install(target, options, NULL, target);
    if (result != 0)
        fprintf(stderr, "MobileInstallationInstall returned %d\n", result);
    return result == 0 ? 0 : 1;
}

// Without this a freshly installed app has no icon until the next respring,
// which reads as "the install did nothing". uicache belongs to mobile, so after
// an .ipa we are already the right user and after a .deb we still have to become
// them.
static void refreshIconCache(void)
{
    if (getuid() == kMobileUid)
    {
        char *const args[] = { (char *)"uicache", NULL };
        runTool("/usr/bin/uicache", args);
        return;
    }

    char *const args[] = { (char *)"su", (char *)"mobile", (char *)"-c", (char *)"uicache", NULL };
    runTool("/usr/bin/su", args);
}

// Why a queue directory and a resident daemon, and not something simpler.
//
// A process spawned by the app inherits the app's sandbox. That sandbox lets
// dpkg create and write files under /var/lib/dpkg but refuses the rename() that
// commits them:
//
//   dpkg: unrecoverable fatal error, aborting:
//    unable to install updated status of 'x': Operation not permitted
//
// Handing the job to launchd instead was the obvious escape and it does not
// work either — the same sandbox blocks the bootstrap socket:
//
//   launch_msg(): Socket is not connected
//
// What the sandbox does allow is creating a file outside the container, which
// is exactly how far dpkg got. So the request is a file: this helper drops one
// in the queue, launchd wakes the watcher on the directory's mtime, and the
// watcher — a plain root process that was never a child of the app — does the
// install and writes the answer back.
// /var/db, not /var/tmp. iOS empties /var/tmp on its own schedule — it did so
// here within the hour, no reboot involved — and the queue disappearing takes
// the whole mechanism with it: the helper has nowhere to leave a request and
// reports the daemon as missing. /var/db is state that survives.
#define TGQueueDirectory "/var/db/legacygram-install"
#define TGRespringRequest "respring"

// Created by whoever gets there first — the daemon at boot, or the helper about
// to queue something. Both run as root by then. 1733: anyone may drop a
// request, nobody may list the directory or take another's answer.
static BOOL ensureQueueDirectory(void)
{
    NSString *directory = @TGQueueDirectory;
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDirectory = NO;
    if ([fm fileExistsAtPath:directory isDirectory:&isDirectory] && isDirectory)
        return YES;

    if (mkdir(TGQueueDirectory, 0733) != 0 && errno != EEXIST)
        return NO;

    chmod(TGQueueDirectory, 01733);
    chown(TGQueueDirectory, 0, 0);
    return YES;
}

// Restarts SpringBoard. Looked up through sysctl rather than shelled out to
// killall, which this device does not have.
static BOOL respring(void)
{
    int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ALL, 0 };
    size_t size = 0;
    if (sysctl(mib, 4, NULL, &size, NULL, 0) != 0)
        return NO;

    struct kinfo_proc *processes = malloc(size);
    if (processes == NULL)
        return NO;
    if (sysctl(mib, 4, processes, &size, NULL, 0) != 0)
    {
        free(processes);
        return NO;
    }

    BOOL killed = NO;
    size_t count = size / sizeof(struct kinfo_proc);
    for (size_t i = 0; i < count; i++)
    {
        if (strcmp(processes[i].kp_proc.p_comm, "SpringBoard") == 0)
        {
            killed = kill(processes[i].kp_proc.p_pid, SIGKILL) == 0;
            break;
        }
    }
    free(processes);
    return killed;
}

// The watcher installs whatever it is handed, as root, and anything on the
// device can write to the queue. Requiring the package to sit inside an
// application container keeps that to callers who can already write into one,
// which is the only thing the app ever asks for: files it downloaded itself.
static BOOL pathIsInsideApplicationContainer(NSString *path)
{
    return [path hasPrefix:@"/var/mobile/Applications/"] && [path rangeOfString:@"/Documents/"].location != NSNotFound;
}

// payload is either an absolute .deb path or the word "respring".
static int requestViaDaemon(NSString *payload)
{
    NSString *directory = @TGQueueDirectory;
    if (!ensureQueueDirectory())
    {
        fprintf(stderr, "the installer daemon is not set up — reinstall LegacyGram from .deb\n");
        return 78;
    }

    NSString *stem = [directory stringByAppendingPathComponent:
                      [NSString stringWithFormat:@"%d-%ld", (int)getpid(), (long)time(NULL)]];
    NSString *requestPath = [stem stringByAppendingPathExtension:@"request"];
    NSString *donePath = [stem stringByAppendingPathExtension:@"done"];
    NSString *outputPath = [stem stringByAppendingPathExtension:@"out"];

    // One write, one line. There is no rename to make this atomic with, so the
    // watcher waits for the newline before it treats a request as complete.
    if (![[payload stringByAppendingString:@"\n"] writeToFile:requestPath atomically:NO encoding:NSUTF8StringEncoding error:NULL])
    {
        fprintf(stderr, "cannot queue the request\n");
        return 78;
    }

    // 120 s is well past a large package on this hardware; past that something
    // is wrong and saying so beats hanging the app's dialog forever.
    int rc = -1;
    for (int tick = 0; tick < 1200; tick++)
    {
        NSString *recorded = [NSString stringWithContentsOfFile:donePath encoding:NSUTF8StringEncoding error:NULL];
        if (recorded.length != 0)
        {
            rc = [recorded intValue];
            break;
        }
        usleep(100000);
    }

    NSString *output = [NSString stringWithContentsOfFile:outputPath encoding:NSUTF8StringEncoding error:NULL];
    if (output.length != 0)
        fputs([output UTF8String], rc == 0 ? stdout : stderr);
    if (rc == -1)
        fprintf(stderr, "the installer daemon did not answer\n");

    // Deleting these is the watcher's job — unlink outside the container is as
    // likely to be refused as the rename that started all this.
    return rc;
}

// Runs as a LaunchDaemon, woken by WatchPaths on the queue directory.
static int watchQueue(void)
{
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *directory = @TGQueueDirectory;
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];

    // RunAtLoad brings us here once per boot, which is what puts the directory
    // back if anything removed it.
    ensureQueueDirectory();

    for (NSString *name in [fm contentsOfDirectoryAtPath:directory error:NULL] ?: @[])
    {
        NSString *path = [directory stringByAppendingPathComponent:name];

        if (![[name pathExtension] isEqualToString:@"request"])
        {
            // Answers nobody collected: the app was killed, or it could not
            // delete them. Either way they are litter after a few minutes.
            NSDictionary *attributes = [fm attributesOfItemAtPath:path error:NULL];
            NSDate *modified = [attributes objectForKey:NSFileModificationDate];
            if (modified != nil && now - [modified timeIntervalSinceReferenceDate] > 300.0)
                [fm removeItemAtPath:path error:NULL];
            continue;
        }

        NSString *request = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
        if (![request hasSuffix:@"\n"])
            continue;   // still being written; the next wake will pick it up

        NSString *package = [request stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        NSString *stem = [path stringByDeletingPathExtension];
        [fm removeItemAtPath:path error:NULL];

        int rc = 78;
        NSString *output = @"";
        if ([package isEqualToString:@TGRespringRequest])
        {
            // Answer before killing SpringBoard: the app dies with it, but the
            // helper waiting on the .done file should not be left hanging if
            // the respring is refused.
            [@"0" writeToFile:[stem stringByAppendingPathExtension:@"done"] atomically:NO encoding:NSUTF8StringEncoding error:NULL];
            respring();
            continue;
        }
        else if (![package hasPrefix:@"/"] || ![package hasSuffix:@".deb"] || !pathIsInsideApplicationContainer(package)
            || ![fm fileExistsAtPath:package])
        {
            output = @"the queued package is not one this daemon will install\n";
        }
        else
        {
            NSString *capturePath = [stem stringByAppendingPathExtension:@"out"];
            [@"" writeToFile:capturePath atomically:NO encoding:NSUTF8StringEncoding error:NULL];

            posix_spawn_file_actions_t actions;
            posix_spawn_file_actions_init(&actions);
            posix_spawn_file_actions_addopen(&actions, STDOUT_FILENO, [capturePath fileSystemRepresentation], O_WRONLY | O_APPEND, 0644);
            posix_spawn_file_actions_adddup2(&actions, STDOUT_FILENO, STDERR_FILENO);

            char *const args[] = { (char *)"dpkg", (char *)"-i", (char *)[package fileSystemRepresentation], NULL };
            pid_t pid = 0;
            if (posix_spawn(&pid, "/usr/bin/dpkg", &actions, NULL, args, environ) == 0)
            {
                int status = 0;
                if (waitpid(pid, &status, 0) == pid && WIFEXITED(status))
                    rc = WEXITSTATUS(status);
                else
                    rc = -1;
            }
            posix_spawn_file_actions_destroy(&actions);

            if (rc == 0)
                refreshIconCache();
            output = nil;   // already in the .out file
        }

        if (output != nil)
            [output writeToFile:[stem stringByAppendingPathExtension:@"out"] atomically:NO encoding:NSUTF8StringEncoding error:NULL];
        [[NSString stringWithFormat:@"%d", rc] writeToFile:[stem stringByAppendingPathExtension:@"done"] atomically:NO encoding:NSUTF8StringEncoding error:NULL];
    }

    return 0;
}

int main(int argc, char **argv)
{
    @autoreleasepool
    {
        // The daemon half. No package on the command line: it takes its work
        // from the queue, and launchd is the only thing that runs it.
        if (argc == 2 && strcmp(argv[1], "watch") == 0)
        {
            if (setuid(0) != 0 || geteuid() != 0)
            {
                fprintf(stderr, "the watcher has to be root\n");
                return 77;
            }
            setgid(0);
            setenv("PATH", "/usr/bin:/bin:/usr/sbin:/sbin", 1);
            return watchQueue();
        }

        // Offered on the dialog that reports a finished install, because a lot
        // of packages are not worth anything until SpringBoard restarts.
        if (argc == 2 && strcmp(argv[1], TGRespringRequest) == 0)
        {
            if (setuid(0) == 0 && geteuid() == 0 && respring())
                return 0;
            return requestViaDaemon(@TGRespringRequest);
        }

        BOOL isDeb = argc == 3 && argv[2][0] == '/' && hasExtension(argv[2], ".deb");
        BOOL isIpa = argc == 3 && argv[2][0] == '/' && hasExtension(argv[2], ".ipa");
        if (!isDeb && !isIpa)
        {
            fprintf(stderr, "usage: %s info|install /absolute/path.{deb,ipa} | respring | watch\n", argv[0]);
            return 64;
        }

        // Only dpkg needs root. An .ipa is installed as mobile, so the setuid
        // bit is not required for it — and must not be, since dropping back is
        // the one thing that makes the install work at all.
        if (isDeb)
        {
            if (setuid(0) != 0 || geteuid() != 0)
            {
                fprintf(stderr, "not running as root — the setuid bit is missing\n");
                return 77;
            }
            setgid(0);
        }

        // dpkg refuses to run without one, and a process spawned by an app does
        // not necessarily have it: "dpkg: error: PATH is not set".
        setenv("PATH", "/usr/bin:/bin:/usr/sbin:/sbin", 1);

        if (![[NSFileManager defaultManager] fileExistsAtPath:[NSString stringWithUTF8String:argv[2]]])
        {
            fprintf(stderr, "no such file: %s\n", argv[2]);
            return 66;
        }

        if (strcmp(argv[1], "info") == 0)
        {
            if (isIpa)
                return 0;   // nothing to read without unzipping; the app shows the file name

            char *const args[] = { (char *)"dpkg-deb", (char *)"-f", argv[2], (char *)"Package", (char *)"Version", NULL };
            return runTool("/usr/bin/dpkg-deb", args);
        }

        if (strcmp(argv[1], "install") == 0)
        {
            int rc;
            if (isIpa)
            {
                rc = installIpa(argv[2]);
            }
            else
            {
                char *const args[] = { (char *)"dpkg", (char *)"-i", argv[2], NULL };
                rc = runTool("/usr/bin/dpkg", args);

                // Try the direct route first — run from a shell this works and
                // costs nothing. The detour through the daemon is only needed
                // when we are a child of the sandboxed app.
                if (rc != 0)
                {
                    NSString *package = [NSString stringWithUTF8String:argv[2]];
                    if (!pathIsInsideApplicationContainer(package))
                    {
                        fprintf(stderr, "refusing to queue a package from outside the app\n");
                        return 78;
                    }
                    fprintf(stderr, "retrying outside the sandbox\n");
                    rc = requestViaDaemon(package);
                }
            }

            if (rc == 0)
                refreshIconCache();
            return rc;
        }

        fprintf(stderr, "unknown verb: %s\n", argv[1]);
        return 64;
    }
}
