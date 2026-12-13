// See TGPackageInstaller.h for why everything goes through the helper.
#import "TGPackageInstaller.h"
#import "TGFuckDPILog.h"

#include <spawn.h>
#include <sys/wait.h>
#include <sys/stat.h>
#include <unistd.h>

static NSString *const TGPackageHelperPath = @"/usr/libexec/pkginstalld";

@implementation TGPackageInstaller

+ (TGPackageKind)kindForURL:(NSURL *)url
{
    NSString *extension = [[url pathExtension] lowercaseString];
    if ([extension isEqualToString:@"ipa"])
        return TGPackageKindIpa;
    if ([extension isEqualToString:@"deb"])
        return TGPackageKindDeb;
    return TGPackageKindNone;
}

+ (BOOL)canInstallURL:(NSURL *)url
{
    return [self kindForURL:url] != TGPackageKindNone;
}

+ (NSString *)unavailableReasonForKind:(TGPackageKind)kind
{
    if (kind == TGPackageKindNone)
        return @"Этот файл не является пакетом.";

    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm isExecutableFileAtPath:TGPackageHelperPath])
        return @"Установка пакетов недоступна: помощник не найден. Переустановите LegacyGram из .deb.";

    // Executable is not enough — dpkg needs root, which only the setuid bit
    // gives. Same check the FuckDPI helper does.
    NSDictionary *attributes = [fm attributesOfItemAtPath:TGPackageHelperPath error:nil];
    NSUInteger permissions = [[attributes objectForKey:NSFilePosixPermissions] unsignedIntegerValue];
    NSUInteger owner = [[attributes objectForKey:NSFileOwnerAccountID] unsignedIntegerValue];
    if ((permissions & S_ISUID) == 0 || owner != 0)
        return @"Установка пакетов недоступна: у помощника нет прав root. Переустановите LegacyGram из .deb.";

    return nil;
}

// Blocking spawn with stdout captured. Drains before waiting so a helper that
// outgrows the pipe buffer cannot deadlock against waitpid.
+ (int)runHelper:(NSArray *)arguments output:(NSString **)output
{
    NSUInteger count = arguments.count + 1;
    char **argv = calloc(count + 1, sizeof(char *));
    argv[0] = strdup([TGPackageHelperPath fileSystemRepresentation]);
    for (NSUInteger i = 0; i < arguments.count; i++)
        argv[i + 1] = strdup([[arguments objectAtIndex:i] UTF8String]);

    int pipeFds[2] = { -1, -1 };
    posix_spawn_file_actions_t actions;
    posix_spawn_file_actions_t *actionsPtr = NULL;
    if (pipe(pipeFds) == 0)
    {
        posix_spawn_file_actions_init(&actions);
        posix_spawn_file_actions_adddup2(&actions, pipeFds[1], STDOUT_FILENO);
        posix_spawn_file_actions_adddup2(&actions, pipeFds[1], STDERR_FILENO);
        posix_spawn_file_actions_addclose(&actions, pipeFds[0]);
        posix_spawn_file_actions_addclose(&actions, pipeFds[1]);
        actionsPtr = &actions;
    }

    pid_t pid = 0;
    int result = posix_spawn(&pid, [TGPackageHelperPath fileSystemRepresentation], actionsPtr, NULL, argv, NULL);
    if (actionsPtr != NULL)
        posix_spawn_file_actions_destroy(actionsPtr);
    if (pipeFds[1] >= 0)
        close(pipeFds[1]);

    NSMutableData *collected = [NSMutableData data];
    if (result == 0 && pipeFds[0] >= 0)
    {
        uint8_t buffer[4096];
        ssize_t n;
        while ((n = read(pipeFds[0], buffer, sizeof(buffer))) > 0)
            [collected appendBytes:buffer length:(NSUInteger)n];
    }
    if (pipeFds[0] >= 0)
        close(pipeFds[0]);

    if (result == 0)
    {
        int status = 0;
        if (waitpid(pid, &status, 0) == pid && WIFEXITED(status))
            result = WEXITSTATUS(status);
        else
            result = -1;
    }

    for (NSUInteger i = 0; i < count; i++)
        free(argv[i]);
    free(argv);

    if (output != NULL)
        *output = [[NSString alloc] initWithData:collected encoding:NSUTF8StringEncoding];
    return result;
}

+ (NSString *)describeURL:(NSURL *)url
{
    NSString *name = [url lastPathComponent];
    if ([self kindForURL:url] != TGPackageKindDeb)
        return name;

    NSString *output = nil;
    if ([self runHelper:@[@"info", [url path]] output:&output] == 0 && output.length > 0)
    {
        // dpkg-deb prints the fields it was asked for as "Package: x" lines, so
        // the names have to come off before this is shown to anyone.
        NSMutableArray *values = [NSMutableArray array];
        NSArray *lines = [[output stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]]
                          componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
        for (NSString *line in lines)
        {
            NSRange separator = [line rangeOfString:@": "];
            NSString *value = separator.location == NSNotFound ? line : [line substringFromIndex:separator.location + separator.length];
            value = [value stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (value.length != 0)
                [values addObject:value];
        }

        if (values.count != 0)
            return [values componentsJoinedByString:@" "];
    }
    return name;
}

+ (void)respring
{
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        NSString *output = nil;
        int rc = [self runHelper:@[@"respring"] output:&output];
        // Rarely reached: SpringBoard is normally already going down, and this
        // process with it. It only gets logged when the respring was refused.
        FDPILog(@"installer: respring → %d: %@", rc, output);
    });
}

+ (void)installURL:(NSURL *)url completion:(void (^)(BOOL, NSString *))completion
{
    TGPackageKind kind = [self kindForURL:url];
    NSString *path = [url path];

    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^
    {
        BOOL success = NO;
        NSString *message = [self unavailableReasonForKind:kind];

        if (message == nil)
        {
            NSString *output = nil;
            int rc = [self runHelper:@[@"install", path] output:&output];
            FDPILog(@"installer: %@ → %d: %@", [path lastPathComponent], rc, output);
            success = rc == 0;

            if (success)
            {
                message = @"Установлено.";
            }
            else
            {
                // dpkg and MobileInstallation are both far more informative than
                // an exit code; show whatever the helper had to say.
                NSString *trimmed = [output stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                NSArray *lines = [trimmed componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
                message = lines.count > 0 && [[lines lastObject] length] > 0
                    ? [lines lastObject]
                    : [NSString stringWithFormat:@"Установка не удалась (код %d).", rc];

                if (kind == TGPackageKindIpa)
                    message = [message stringByAppendingString:@"\n\nДля неподписанных .ipa нужен AppSync."];
            }
        }

        dispatch_async(dispatch_get_main_queue(), ^
        {
            if (completion)
                completion(success, message);
        });
    });
}

@end
