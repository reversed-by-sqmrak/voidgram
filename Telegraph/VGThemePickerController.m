#import "VGThemePickerController.h"

#import "VGTheme.h"
#import "VGAccentPickerController.h"

@interface VGThemePickerController ()

- (void)themeChanged;
- (void)vg_applyTheme;

@end

@implementation VGThemePickerController

- (void)viewDidLoad
{
    [super viewDidLoad];

    [self setTitle:@"Оформление"];

    UITableView *tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    [self setTableView:tableView];
    [tableView setDelegate:self];
    [tableView setDataSource:self];
    [tableView setAutoresizingMask:UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight];
    [self.view addSubview:tableView];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(themeChanged) name:VGThemeDidChangeNotification object:nil];

    [self vg_applyTheme];
}

- (void)dealloc
{
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)themeChanged
{
    [self vg_applyTheme];
    [self.tableView reloadData];
}

- (void)vg_applyTheme
{
    VGTheme *theme = [VGTheme shared];
    [self.view setBackgroundColor:[theme backgroundPrimary]];
    [self.tableView setBackgroundColor:[theme backgroundPrimary]];
    [self.tableView setSeparatorColor:[theme separatorColor]];
    [[self.navigationController navigationBar] setNeedsDisplay];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView
{
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section
{
    if (section == 0)
        return 3;
    if (section == 1)
        return 1;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section
{
    if (section == 0)
        return @"Стиль темы";
    if (section == 1)
        return @"Акцент";
    return @"Сброс";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath
{
    VGTheme *theme = [VGTheme shared];
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    [cell setBackgroundColor:[theme backgroundSecondary]];
    [[cell textLabel] setTextColor:[theme textPrimary]];
    [[cell textLabel] setFont:[UIFont systemFontOfSize:16.0f]];

    if (indexPath.section == 0) {
        NSArray *titles = [NSArray arrayWithObjects:@"Classic — скевоморфизм iOS 6", @"Glass — Liquid Glass", @"Void — тёмная неоновая", nil];
        NSArray *subtitles = [NSArray arrayWithObjects:@"Как оригинальный Telegram для iOS 6", @"Стеклянные поверхности и свет", @"Тёмная с неоновым акцентом", nil];
        [[cell textLabel] setText:[titles objectAtIndexedSubscript:indexPath.row]];
        [[cell detailTextLabel] setText:[subtitles objectAtIndexedSubscript:indexPath.row]];
        [[cell detailTextLabel] setTextColor:[theme textSecondary]];
        [[cell detailTextLabel] setFont:[UIFont systemFontOfSize:12.0f]];
        if ([theme style] == indexPath.row)
            [cell setAccessoryType:UITableViewCellAccessoryCheckmark];
    } else if (indexPath.section == 1) {
        [[cell textLabel] setText:@"Акцентный цвет"];
        [cell setAccessoryType:UITableViewCellAccessoryDisclosureIndicator];

        UIView *swatch = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 24.0f, 24.0f)];
        [swatch setBackgroundColor:[theme accentColor]];
        [[swatch layer] setCornerRadius:12.0f];
        [[swatch layer] setMasksToBounds:YES];
        [[swatch layer] setBorderWidth:1.0f];
        [[swatch layer] setBorderColor:[[UIColor colorWithWhite:0.0f alpha:0.15f] CGColor]];
        [cell setAccessoryView:swatch];
    } else {
        NSArray *titles = [NSArray arrayWithObjects:@"Сбросить акцент", @"Сбросить всю тему", nil];
        [[cell textLabel] setText:[titles objectAtIndexedSubscript:indexPath.row]];
        [[cell textLabel] setTextColor:[theme destructiveColor]];
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath
{
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    VGTheme *theme = [VGTheme shared];
    if (indexPath.section == 0) {
        [theme setStyle:(int)indexPath.row];
    } else if (indexPath.section == 1) {
        VGAccentPickerController *controller = [[VGAccentPickerController alloc] init];
        [self.navigationController pushViewController:controller animated:YES];
    } else if (indexPath.section == 2) {
        NSInteger row = indexPath.row;
        [theme resetAccentToDefault];
        if (row != 0)
            [theme setStyle:0];
        [tableView reloadData];
    }
}

@end
