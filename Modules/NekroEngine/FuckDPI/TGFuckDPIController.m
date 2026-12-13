#import "TGFuckDPIController.h"
#import "TGRouteCoordinator.h"
#import "TGFuckDPILog.h"
#import "TGFuckDPILogController.h"
#import "TGComponentsController.h"
#import "TGFuckDPIProfilesController.h"
#import "TGWarpProfileStore.h"
#import "TGNekroCommand.h"

static NSString *const kFuckDPILoggingEnabledKey = @"FuckDPILoggingEnabled_v5";
static NSString *const kFuckDPISelectedProfileKey = @"FuckDPISelectedProfileIndex_v5";

@interface TGFuckDPIController () <UIAlertViewDelegate>
{
    UISwitch *_enabledSwitch;
    UISwitch *_loggingSwitch;
    UILabel *_statusLabel;
    UIActivityIndicatorView *_activityIndicator;
    TGRouteCoordinator *_coordinator;
    NSString *_currentStatusText;
    UIColor *_currentStatusColor;
    BOOL _supported;
    BOOL _osUnsupported;
}
@end

@implementation TGFuckDPIController

- (instancetype)init
{
    self = [super initWithStyle:UITableViewStyleGrouped];
    if (self != nil)
    {
        self.title = @"FuckDPI";
        _coordinator = [[TGRouteCoordinator alloc] init];
        // The helper ships in the bundle, so what can be missing is its
        // setuid bit — i.e. the jailbreak. Without it the screen is shown but
        // inert: there is no second path.
        _supported = [TGRouteCoordinator isSupported];
        _osUnsupported = ![TGNekroCommand isOSSupported];
        _currentStatusText = _supported ? @"Выключено" : [TGRouteCoordinator unsupportedReason];
        _currentStatusColor = [UIColor grayColor];
    }
    return self;
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
}

- (void)viewDidLoad
{
    [super viewDidLoad];

    self.tableView.backgroundView = nil;
    self.tableView.backgroundColor = [UIColor colorWithWhite:0.94f alpha:1.0f];

    __unsafe_unretained TGFuckDPIController *weakSelf = self;
    _coordinator.stateChanged = ^(TGRouteState state, NSString *message)
    {
        [weakSelf updateForState:state message:message];
    };

    // The supervisor can reconnect while this screen is open; without this the
    // status would sit on whatever it said before the route died.
    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(routeStateChanged:)
                                                 name:TGRouteStateChangedNotification
                                               object:nil];

    // Opened from the login screen's connection-failure alert this is the root
    // of a modal stack, with nothing to go back to. Pushed from Settings it is
    // not, and the back button covers it.
    if (self.navigationController != nil
        && [self.navigationController.viewControllers objectAtIndex:0] == self)
    {
        self.navigationItem.rightBarButtonItem =
            // Plain string, like the rest of this module's UI: it does not pull
            // in Telegram's localization machinery.
            [[UIBarButtonItem alloc] initWithTitle:@"Готово"
                                             style:UIBarButtonItemStyleDone
                                            target:self
                                            action:@selector(dismissModal)];
    }
}

- (void)dismissModal
{
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)routeStateChanged:(NSNotification *)notification
{
    NSNumber *state = [notification.userInfo objectForKey:@"state"];
    NSString *message = [notification.userInfo objectForKey:@"message"];
    if (state != nil)
        [self updateForState:(TGRouteState)[state intValue] message:message];
}

- (void)viewWillAppear:(BOOL)animated
{
    [super viewWillAppear:animated];
    FDPILog(@"TGFuckDPIController viewWillAppear - refreshing state");
    _supported = [TGRouteCoordinator isSupported];
    _osUnsupported = ![TGNekroCommand isOSSupported];
    [_coordinator refreshState];
    [self.tableView reloadData];
}

// Components is the last section in both layouts. It has to be reachable
// precisely when the helper is missing — that is the screen that explains how to
// get it — so it survives the cut that hides profiles and diagnostics.
- (NSInteger)componentsSection
{
    return _supported ? 3 : 1;
}

- (NSInteger)restrictionSection
{
    return _osUnsupported ? [self componentsSection] + 1 : NSNotFound;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    // Profiles and diagnostics are meaningless without the helper.
    return (_supported ? 4 : 2) + (_osUnsupported ? 1 : 0);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == [self restrictionSection]) return 1;
    if (section == [self componentsSection]) return 1;
    if (section == 0) return 1;
    if (section == 1) return 1;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == [self restrictionSection]) return @"ОГРАНИЧЕНИЕ ПО ВЕРСИИ iOS";
    if (section == [self componentsSection]) return @"КОМПОНЕНТЫ";
    if (section == 0) return @"ОБХОД БЛОКИРОВОК";
    if (section == 1) return @"ПРОФИЛЬ WARP / AWG";
    return @"ДИАГНОСТИКА";
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section
{
    if (section == [self restrictionSection])
        return [TGNekroCommand unsupportedOSOverrideEnabled]
            ? [NSString stringWithFormat:@"Ограничение снято: FuckDPI будет запускаться на %@. Модуль экспериментальный и на этой прошивке не проверялся — возможны потеря сети, зависания и перезагрузка устройства. Если что-то пошло не так, верните ограничение и перезагрузите устройство.",
               [TGNekroCommand osVersionDescription]]
            : [NSString stringWithFormat:@"Туннель написан и проверен только для iOS 5–6, а на устройстве %@, поэтому помощник отказывается запускаться. Снять ограничение можно, но это эксперимент: возможны потеря сети, зависания и перезагрузка устройства.",
               [TGNekroCommand osVersionDescription]];
    if (section == [self componentsSection])
        return @"Состояние помощников, которым нужны права root, и установка недостающих.";
    if (section == 0)
    {
        if (_supported)
            return @"LegacyGram автоматически проверит встроенные WARP-профили и выберет первый маршрут, через который доступен Telegram.";
        if (_osUnsupported)
            return @"Обход блокировок недоступен на этой версии iOS. Снять ограничение можно в самом низу экрана — на свой страх и риск.";
        return @"FuckDPI работает только на устройствах с джейлбрейком, и помощнику, который держит туннель, нужны права root. Откройте «Компоненты» ниже — там видно, чего не хватает, и как это поставить.";
    }
    if (section == 1)
        return @"Выберите определенный конфиг WARP для использования или оставьте Автовыбор.";
    return @"Включите логирование для записи подробного отчета работы WARP/AWG в реальном времени.";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    if (indexPath.section == [self restrictionSection])
    {
        static NSString *identifier = @"FuckDPIRestrictionCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
        if (cell == nil)
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];

        BOOL overridden = [TGNekroCommand unsupportedOSOverrideEnabled];
        cell.textLabel.text = overridden ? @"Вернуть ограничение" : @"Отключить ограничение";
        cell.textLabel.font = [UIFont systemFontOfSize:17.0f];
        cell.textLabel.textAlignment = NSTextAlignmentCenter;
        cell.textLabel.textColor = overridden
            ? [UIColor colorWithRed:0.0f green:0.478f blue:1.0f alpha:1.0f]
            : [UIColor colorWithRed:0.78f green:0.16f blue:0.16f alpha:1.0f];
        return cell;
    }
    else if (indexPath.section == [self componentsSection])
    {
        static NSString *identifier = @"FuckDPIComponentsCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
        if (cell == nil)
        {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:identifier];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }

        cell.textLabel.text = @"Компоненты";
        cell.textLabel.font = [UIFont systemFontOfSize:17.0f];
        cell.detailTextLabel.text = _supported ? @"установлены" : @"не установлены";
        cell.detailTextLabel.textColor = _supported
            ? [UIColor grayColor]
            : [UIColor colorWithRed:0.8f green:0.0f blue:0.0f alpha:1.0f];

        return cell;
    }
    else if (indexPath.section == 0)
    {
        static NSString *identifier = @"FuckDPIMainSwitchCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
        if (cell == nil)
        {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:identifier];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;

            _enabledSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
            [_enabledSwitch addTarget:self action:@selector(enabledChanged:) forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = _enabledSwitch;

            _activityIndicator = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
        }

        cell.textLabel.text = @"Взлом РКН";
        cell.textLabel.font = [UIFont systemFontOfSize:17.0f];
        _enabledSwitch.enabled = _supported;
        cell.detailTextLabel.text = _currentStatusText ?: @"Выключено";
        cell.detailTextLabel.textColor = _currentStatusColor ?: [UIColor grayColor];
        _statusLabel = cell.detailTextLabel;

        return cell;
    }
    else if (indexPath.section == 1)
    {
        static NSString *identifier = @"FuckDPIProfileSelectCell";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
        if (cell == nil)
        {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:identifier];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }

        cell.textLabel.text = @"Выбор профиля";
        cell.textLabel.font = [UIFont systemFontOfSize:17.0f];

        NSInteger selIdx = [[NSUserDefaults standardUserDefaults] integerForKey:kFuckDPISelectedProfileKey];
        NSArray *profiles = [TGWarpProfileStore availableProfileNames];
        NSString *profName = @"Автовыбор";
        if (selIdx > 0 && (selIdx - 1) < (NSInteger)profiles.count)
        {
            profName = [profiles objectAtIndex:(NSUInteger)(selIdx - 1)];
        }
        cell.detailTextLabel.text = profName;
        cell.detailTextLabel.textColor = [UIColor grayColor];

        return cell;
    }
    else
    {
        if (indexPath.row == 0)
        {
            static NSString *identifier = @"FuckDPILogSwitchCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
            if (cell == nil)
            {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
                cell.selectionStyle = UITableViewCellSelectionStyleNone;

                _loggingSwitch = [[UISwitch alloc] initWithFrame:CGRectZero];
                BOOL logEnabled = [[NSUserDefaults standardUserDefaults] boolForKey:kFuckDPILoggingEnabledKey];
                _loggingSwitch.on = logEnabled;
                [_loggingSwitch addTarget:self action:@selector(loggingChanged:) forControlEvents:UIControlEventValueChanged];
                cell.accessoryView = _loggingSwitch;
            }
            cell.textLabel.text = @"Логирование";
            cell.textLabel.font = [UIFont systemFontOfSize:17.0f];
            return cell;
        }
        else
        {
            static NSString *identifier = @"FuckDPILogViewerCell";
            UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
            if (cell == nil)
            {
                cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:identifier];
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            }
            cell.textLabel.text = @"Просмотр логов";
            cell.textLabel.font = [UIFont systemFontOfSize:17.0f];
            cell.textLabel.textColor = [UIColor colorWithRed:0.0f green:0.478f blue:1.0f alpha:1.0f];
            return cell;
        }
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == [self restrictionSection])
    {
        if ([TGNekroCommand unsupportedOSOverrideEnabled])
        {
            [self applyRestrictionOverride:NO];
            return;
        }

        UIAlertView *alert = [[UIAlertView alloc]
            initWithTitle:@"Снять ограничение?"
                  message:[NSString stringWithFormat:
                           @"Туннель FuckDPI написан для iOS 5–6 и на %@ никогда не проверялся. Он патчит таблицу маршрутов и ядро, поэтому на неподдерживаемой прошивке возможны потеря сети, зависание и перезагрузка устройства.\n\nПродолжить на свой страх и риск?",
                           [TGNekroCommand osVersionDescription]]
                 delegate:self
        cancelButtonTitle:@"Отмена"
        otherButtonTitles:@"Снять", nil];
        [alert show];
        return;
    }
    else if (indexPath.section == [self componentsSection])
    {
        TGComponentsController *componentsController = [[TGComponentsController alloc] init];
        [self.navigationController pushViewController:componentsController animated:YES];
    }
    else if (indexPath.section == 1)
    {
        TGFuckDPIProfilesController *profilesController = [[TGFuckDPIProfilesController alloc] init];
        __unsafe_unretained TGFuckDPIController *weakSelf = self;
        profilesController.profileChanged = ^(NSInteger newIndex, NSString *newProfileName)
        {
            [weakSelf.tableView reloadData];
        };
        [self.navigationController pushViewController:profilesController animated:YES];
    }
    else if (indexPath.section == 2 && indexPath.row == 1)
    {
        TGFuckDPILogController *logController = [[TGFuckDPILogController alloc] init];
        [self.navigationController pushViewController:logController animated:YES];
    }
}

- (void)alertView:(UIAlertView *)alertView clickedButtonAtIndex:(NSInteger)buttonIndex
{
    if (buttonIndex == alertView.cancelButtonIndex) return;
    [self applyRestrictionOverride:YES];
}

- (void)applyRestrictionOverride:(BOOL)enabled
{
    if (!enabled)
        [_coordinator disable];

    [TGNekroCommand setUnsupportedOSOverrideEnabled:enabled];

    _supported = [TGRouteCoordinator isSupported];
    _currentStatusText = _supported ? @"Выключено" : [TGRouteCoordinator unsupportedReason];
    _currentStatusColor = [UIColor grayColor];
    [self.tableView reloadData];
    [_coordinator refreshState];
}

- (void)enabledChanged:(UISwitch *)sender
{
    FDPILog(@"TGFuckDPIController switch toggled: %s", sender.on ? "ON" : "OFF");
    sender.enabled = NO;
    if (sender.on)
        [_coordinator enable];
    else
        [_coordinator disable];

    // The switch comes back when a state arrives. If the helper hangs, nothing
    // arrives and it would stay dead for the life of the screen, so refresh the
    // state after the longest a full route search should take.
    [self performSelector:@selector(unstickSwitch) withObject:nil afterDelay:120.0];
}

- (void)unstickSwitch
{
    if (_enabledSwitch.enabled) return;
    FDPILog(@"switch still disabled after 120 s — re-reading state");
    [_coordinator refreshState];
}

- (void)loggingChanged:(UISwitch *)sender
{
    [[NSUserDefaults standardUserDefaults] setBool:sender.on forKey:kFuckDPILoggingEnabledKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    FDPILog(@"Logging switch changed: %s", sender.on ? "ENABLED" : "DISABLED");
}

- (void)updateForState:(TGRouteState)state message:(NSString *)message
{
    if (![NSThread isMainThread])
    {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self updateForState:state message:message];
        });
        return;
    }

    FDPILog(@"TGFuckDPIController state update: %d message: '%@'", (int)state, message);

    BOOL busy = state == TGRouteStateSearching || state == TGRouteStateConnecting;
    BOOL connected = state == TGRouteStateConnected;

    _enabledSwitch.enabled = _supported && !busy;
    _enabledSwitch.on = connected || busy;

    _currentStatusText = message;
    _currentStatusColor = connected
        ? [UIColor colorWithRed:0.12f green:0.58f blue:0.24f alpha:1.0f]
        : (state == TGRouteStateFailed ? [UIColor colorWithRed:0.78f green:0.16f blue:0.16f alpha:1.0f] : [UIColor grayColor]);

    if (_statusLabel != nil) {
        _statusLabel.text = _currentStatusText;
        _statusLabel.textColor = _currentStatusColor;
    }

    UITableViewCell *cell = [self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
    if (cell != nil) {
        if (busy)
        {
            [_activityIndicator startAnimating];
            cell.accessoryView = _activityIndicator;
        }
        else
        {
            [_activityIndicator stopAnimating];
            cell.accessoryView = _enabledSwitch;
        }
    }
}

@end
