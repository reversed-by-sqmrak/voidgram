// Components — what LegacyGram needs but cannot install itself.
//
// The app runs as mobile. /usr/libexec and /Library/LaunchDaemons belong to
// root, the launchd socket is closed to a sandboxed process, and the only
// general-purpose setuid helper on a jailbroken device (Cydia's cydo) checks
// that its caller is Cydia and refuses everyone else. So there is no way for
// the app to grant itself these pieces, and pretending otherwise would only
// produce a button that silently does nothing.
//
// What it can do is show exactly what is missing and hand the job to Cydia,
// which runs as root. That is what this screen is: four honest status lines and
// one link.

#import "TGComponentsController.h"

#import <sys/stat.h>

#import "TGNekroCommand.h"
#import "TGFuckDPILog.h"
#import "../../ShitDownloader/TGPackageInstaller.h"

// The repository carrying fsrgteam.legacygram-components. Empty disables the
// button rather than opening a broken link.
static NSString *const TGComponentsRepositoryURL = @"https://qwertyu1opz.github.io/repo/";
static NSString *const TGComponentsPackageIdentifier = @"fsrgteam.legacygram-components";

static NSString *const TGComponentsHelperTunnelPath = @"/usr/libexec/fuckdpid";
static NSString *const TGComponentsHelperInstallerPath = @"/usr/libexec/pkginstalld";
static NSString *const TGComponentsDaemonPlistPath = @"/Library/LaunchDaemons/com.fsrgteam.pkginstalld.plist";
static NSString *const TGComponentsQueuePath = @"/var/db/legacygram-install";

typedef enum
{
    TGComponentStateMissing = 0,
    TGComponentStateNotPrivileged,
    TGComponentStateOutdated,
    TGComponentStateReady
} TGComponentState;

@interface TGComponentsController ()
{
    NSArray *_components;
}
@end

@implementation TGComponentsController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self != nil)
    {
        self.title = @"Компоненты";
    }
    return self;
}

- (void)viewDidLoad
{
    [super viewDidLoad];
    [self reloadComponents];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];

    // Re-checked on every appearance: the usual way here is to leave for Cydia,
    // install the package and come back.
    [self reloadComponents];
    [self.tableView reloadData];
}

#pragma mark - State

// The components package copies these out of the app bundle, so updating
// LegacyGram from a plain .ipa leaves a newer helper in the bundle and an older
// one in /usr/libexec, with nothing to announce it. That is the same silent
// staleness that has cost this project real debugging time, so it gets its own
// state rather than being folded into "installed".
//
// Compared by size first because that settles almost every case for nothing;
// only equal sizes pay for reading both files.
static BOOL TGHelperMatchesBundledCopy(NSString *installedPath, NSString *bundledName)
{
    NSString *bundledPath = [[NSBundle mainBundle] pathForResource:bundledName ofType:nil];
    if (bundledPath == nil)
        return YES; // nothing to compare against; not a mismatch we can claim

    NSFileManager *fileManager = [NSFileManager defaultManager];
    NSDictionary *installedAttributes = [fileManager attributesOfItemAtPath:installedPath error:NULL];
    NSDictionary *bundledAttributes = [fileManager attributesOfItemAtPath:bundledPath error:NULL];
    if (installedAttributes == nil || bundledAttributes == nil)
        return YES;

    unsigned long long installedSize = [installedAttributes fileSize];
    unsigned long long bundledSize = [bundledAttributes fileSize];
    if (installedSize != bundledSize)
        return NO;

    NSData *installed = [[NSData alloc] initWithContentsOfFile:installedPath options:NSDataReadingMappedIfSafe error:NULL];
    NSData *bundled = [[NSData alloc] initWithContentsOfFile:bundledPath options:NSDataReadingMappedIfSafe error:NULL];
    if (installed == nil || bundled == nil)
        return YES;

    return [installed isEqualToData:bundled];
}

// A helper being present is not enough — without the setuid bit it runs as
// mobile, and then opening a utun or running dpkg fails after the app has
// already told the user it was starting. Same check both helpers do themselves.
static TGComponentState TGComponentStateForHelper(NSString *path, NSString *bundledName)
{
    NSFileManager *fileManager = [NSFileManager defaultManager];
    if (![fileManager isExecutableFileAtPath:path])
        return TGComponentStateMissing;

    NSDictionary *attributes = [fileManager attributesOfItemAtPath:path error:NULL];
    NSUInteger permissions = [[attributes objectForKey:NSFilePosixPermissions] unsignedIntegerValue];
    NSUInteger owner = [[attributes objectForKey:NSFileOwnerAccountID] unsignedIntegerValue];
    if ((permissions & S_ISUID) == 0 || owner != 0)
        return TGComponentStateNotPrivileged;

    if (!TGHelperMatchesBundledCopy(path, bundledName))
        return TGComponentStateOutdated;

    return TGComponentStateReady;
}

static TGComponentState TGComponentStateForPath(NSString *path)
{
    return [[NSFileManager defaultManager] fileExistsAtPath:path] ? TGComponentStateReady : TGComponentStateMissing;
}

- (void)reloadComponents
{
    _components = @[
        @{@"title": @"Помощник туннеля",
          @"detail": TGComponentsHelperTunnelPath,
          @"state": @(TGComponentStateForHelper(TGComponentsHelperTunnelPath, @"FuckDPID"))},
        @{@"title": @"Помощник установки пакетов",
          @"detail": TGComponentsHelperInstallerPath,
          @"state": @(TGComponentStateForHelper(TGComponentsHelperInstallerPath, @"PkgInstallD"))},
        @{@"title": @"Демон установки",
          @"detail": @"com.fsrgteam.pkginstalld",
          @"state": @(TGComponentStateForPath(TGComponentsDaemonPlistPath))},
        @{@"title": @"Очередь заданий",
          @"detail": TGComponentsQueuePath,
          @"state": @(TGComponentStateForPath(TGComponentsQueuePath))},
    ];
}

- (BOOL)anythingOutdated
{
    for (NSDictionary *component in _components)
    {
        if ([component[@"state"] intValue] == TGComponentStateOutdated)
            return YES;
    }
    return NO;
}

- (BOOL)everythingInstalled
{
    for (NSDictionary *component in _components)
    {
        if ([component[@"state"] intValue] != TGComponentStateReady)
            return NO;
    }
    return YES;
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)__unused tableView
{
    return 2;
}

- (NSInteger)tableView:(UITableView *)__unused tableView numberOfRowsInSection:(NSInteger)section
{
    return section == 0 ? (NSInteger)_components.count : 1;
}

- (NSString *)tableView:(UITableView *)__unused tableView titleForHeaderInSection:(NSInteger)section
{
    return section == 0 ? @"Состояние" : nil;
}

- (NSString *)tableView:(UITableView *)__unused tableView titleForFooterInSection:(NSInteger)section
{
    if (section != 1)
        return nil;

    if ([self everythingInstalled])
        return @"Всё на месте. FuckDPI и установка файлов из чата работают.";

    if ([self anythingOutdated])
        return @"Помощник в системе старее того, что лежит внутри приложения — так бывает после обновления из .ipa. Он продолжит работать, но это старая версия. Переустановите пакет компонентов, чтобы обновить.";

    if (TGComponentsRepositoryURL.length == 0)
        return @"Репозиторий не настроен в этой сборке, поэтому установить компоненты отсюда нельзя. Поставьте LegacyGram из .deb — там они входят в пакет.";

    return @"LegacyGram работает от имени mobile и не может установить это сам: помощникам нужны права root. Кнопка откроет Cydia на нужном пакете — Cydia работает от root и поставит его. После установки вернитесь сюда.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.section == 0)
        return [self statusCellForRow:indexPath.row];

    return [self actionCell];
}

- (UITableViewCell *)statusCellForRow:(NSInteger)row
{
    static NSString *identifier = @"ComponentStatusCell";
    UITableViewCell *cell = [self.tableView dequeueReusableCellWithIdentifier:identifier];
    if (cell == nil)
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];

    NSDictionary *component = _components[(NSUInteger)row];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.text = component[@"title"];
    cell.detailTextLabel.text = component[@"detail"];
    cell.detailTextLabel.textColor = [UIColor grayColor];

    UILabel *badge = [[UILabel alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 96.0f, 22.0f)];
    badge.backgroundColor = [UIColor clearColor];
    badge.font = [UIFont systemFontOfSize:15.0f];
    badge.textAlignment = NSTextAlignmentRight;

    switch ((TGComponentState)[component[@"state"] intValue])
    {
        case TGComponentStateReady:
            badge.text = @"установлен";
            badge.textColor = [UIColor colorWithRed:0.0f green:0.6f blue:0.2f alpha:1.0f];
            break;
        case TGComponentStateOutdated:
            badge.text = @"устарел";
            badge.textColor = [UIColor colorWithRed:0.8f green:0.5f blue:0.0f alpha:1.0f];
            break;
        case TGComponentStateNotPrivileged:
            // Present but useless: worth saying so plainly, because "installed"
            // would be a lie and "missing" would send the user looking in the
            // wrong place.
            badge.text = @"без прав root";
            badge.textColor = [UIColor colorWithRed:0.8f green:0.5f blue:0.0f alpha:1.0f];
            break;
        case TGComponentStateMissing:
        default:
            badge.text = @"нет";
            badge.textColor = [UIColor colorWithRed:0.8f green:0.0f blue:0.0f alpha:1.0f];
            break;
    }
    [badge sizeToFit];
    cell.accessoryView = badge;

    return cell;
}

- (UITableViewCell *)actionCell
{
    static NSString *identifier = @"ComponentActionCell";
    UITableViewCell *cell = [self.tableView dequeueReusableCellWithIdentifier:identifier];
    if (cell == nil)
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];

    cell.accessoryView = nil;
    cell.textLabel.font = [UIFont systemFontOfSize:16.0f];
    cell.textLabel.textAlignment = NSTextAlignmentCenter;

    if ([self everythingInstalled])
    {
        cell.textLabel.text = @"Перезапустить SpringBoard";
        cell.textLabel.textColor = [UIColor colorWithRed:0.0f green:0.478f blue:1.0f alpha:1.0f];
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    }
    else if (TGComponentsRepositoryURL.length == 0)
    {
        cell.textLabel.text = @"Установить через Cydia";
        cell.textLabel.textColor = [UIColor grayColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    else
    {
        cell.textLabel.text = [self anythingOutdated] ? @"Обновить через Cydia" : @"Установить через Cydia";
        cell.textLabel.textColor = [UIColor colorWithRed:0.0f green:0.478f blue:1.0f alpha:1.0f];
        cell.selectionStyle = UITableViewCellSelectionStyleBlue;
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    if (indexPath.section != 1)
        return;

    if ([self everythingInstalled])
    {
        [TGPackageInstaller respring];
        return;
    }

    if (TGComponentsRepositoryURL.length == 0)
        return;

    [self openCydia];
}

- (void)openCydia
{
    // Cydia's share link adds the source and opens the package page in one step,
    // which is the only reliable way in: cydia:// cannot install a local file,
    // and the package has to come from a repository.
    NSString *urlString = [[NSString alloc] initWithFormat:
        @"cydia://url/https://cydia.saurik.com/api/share#?source=%@&package=%@",
        TGComponentsRepositoryURL, TGComponentsPackageIdentifier];

    NSURL *url = [NSURL URLWithString:urlString];
    FDPILog(@"components: opening %@", urlString);

    if (url == nil || ![[UIApplication sharedApplication] canOpenURL:url])
    {
        FDPILog(@"components: Cydia did not accept the URL");
        UIAlertView *alert = [[UIAlertView alloc] initWithTitle:nil
                                                        message:@"Не удалось открыть Cydia. Установите пакет вручную: добавьте репозиторий и найдите LegacyGram Components."
                                                       delegate:nil
                                              cancelButtonTitle:@"OK"
                                              otherButtonTitles:nil];
        [alert show];
        return;
    }

    [[UIApplication sharedApplication] openURL:url];
}

@end
