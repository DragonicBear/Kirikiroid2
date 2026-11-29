#import <UIKit/UIKit.h>
#include "cocos2d/MainScene.h"
#include "ios/IOSInterface.h"
#include "ConfigManager/IndividualConfigManager.h"
#include "Application.h"

extern void TVPOpenGameCommands();

static UIView *gameSurface() {
	auto view = cocos2d::Director::getInstance()->getOpenGLView();
	return view ? (__bridge UIView *)view->getEAGLView() : nil;
}

static UIViewController *presenter() {
	UIViewController *host = gameSurface().window.rootViewController;
	while (host.presentedViewController) host = host.presentedViewController;
	return host;
}

static UIButton *gameButton;

// Use an existing per-game override when editing during play. Otherwise
// changes go to the same global preferences used by the library.
static iSysConfigManager *preferences(NSString *key) {
	auto individual = IndividualConfigManager::GetInstance();
	if (gameButton && individual->IsValueExist(key.UTF8String)) return individual;
	return GlobalConfigManager::GetInstance();
}

@interface KRSettings : UITableViewController
@end

@implementation KRSettings
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Settings";
	if (self.navigationController.viewControllers.firstObject == self)
		self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Done"
		style:UIBarButtonItemStyleDone target:self action:@selector(done)];
	self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
}
- (void)done {
	[self.view endEditing:YES];
	[self dismissViewControllerAnimated:YES completion:nil];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return section == 1 ? 3 : 1;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return @[@"Controls", @"Display", @"Library"][section];
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
	UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
	cell.selectionStyle = UITableViewCellSelectionStyleNone;
	if (index.section == 0) {
		cell.textLabel.text = @"Cursor Size";
		float value = preferences(@"vcursor_scale")->GetValue<float>("vcursor_scale", 0.5f);
		UISlider *slider = [[UISlider alloc] initWithFrame:CGRectMake(0, 0, 128, 44)];
		slider.value = value;
		slider.continuous = NO;
		slider.accessibilityLabel = @"Cursor size";
		[slider addTarget:self action:@selector(resizeCursor:) forControlEvents:UIControlEventValueChanged];
		cell.accessoryView = slider;
		cell.detailTextLabel.text = [NSString stringWithFormat:@"%.0f%%", 100 * TVPMainScene::convertCursorScale(value)];
		slider.accessibilityValue = cell.detailTextLabel.text;
	} else if (index.section == 1 && index.row == 2) {
		cell.textLabel.text = @"Frame Rate";
		int fps = preferences(@"fps_limit")->GetValue<int>("fps_limit", 60);
		UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
		[button setTitle:[NSString stringWithFormat:@"%d fps", fps] forState:UIControlStateNormal];
		NSMutableArray *choices = [NSMutableArray array];
		for (NSNumber *number in @[@15, @30, @45, @60]) {
			UIAction *action = [UIAction actionWithTitle:[number.stringValue stringByAppendingString:@" fps"] image:nil identifier:nil handler:^(UIAction *unused) {
				auto config = preferences(@"fps_limit");
				config->SetValueInt("fps_limit", number.intValue);
				config->SaveToFile();
				if (gameButton) cocos2d::Director::getInstance()->setAnimationInterval(1.0 / number.intValue);
				[self.tableView reloadData];
			}];
			action.state = fps == number.intValue ? UIMenuElementStateOn : UIMenuElementStateOff;
			[choices addObject:action];
		}
		button.menu = [UIMenu menuWithTitle:@"" children:choices];
		button.showsMenuAsPrimaryAction = YES;
		[button sizeToFit];
		cell.accessoryView = button;
	} else {
		BOOL library = index.section == 2, keepAwake = index.section == 1 && index.row == 0;
		NSString *key = library ? @"remember_last_path" : keepAwake ? @"keep_screen_alive" : @"showfps";
		cell.textLabel.text = library ? @"Remember Recent Games" : keepAwake ? @"Keep Screen Awake" : @"Show Frame Rate";
		if (!library && !keepAwake) cell.detailTextLabel.text = @"Applies at the next game launch";
		UISwitch *toggle = [[UISwitch alloc] init];
		auto config = library || keepAwake ? GlobalConfigManager::GetInstance() : preferences(key);
		toggle.on = config->GetValue<bool>(key.UTF8String, library || keepAwake);
		[toggle addAction:[UIAction actionWithHandler:^(UIAction *action) {
			UISwitch *sender = (UISwitch *)action.sender;
			config->SetValueInt(key.UTF8String, sender.on);
			config->SaveToFile();
			if (keepAwake && gameButton) UIApplication.sharedApplication.idleTimerDisabled = sender.on;
		}] forControlEvents:UIControlEventValueChanged];
		cell.accessoryView = toggle;
	}
	return cell;
}
- (void)resizeCursor:(UISlider *)slider {
	auto config = preferences(@"vcursor_scale");
	config->SetValueFloat("vcursor_scale", slider.value);
	if (gameButton) TVPMainScene::GetInstance()->setCursorSize(slider.value);
	NSString *percent = [NSString stringWithFormat:@"%.0f%%", 100 * TVPMainScene::convertCursorScale(slider.value)];
	slider.accessibilityValue = percent;
	[self.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]].detailTextLabel.text = percent;
	config->SaveToFile();
}
@end

void TVPPushIOSSettings(UINavigationController *library) {
	[library pushViewController:[[KRSettings alloc] initWithStyle:UITableViewStyleInsetGrouped] animated:YES];
}

void TVPShowIOSSettings() {
	KRSettings *settings = [[KRSettings alloc] initWithStyle:UITableViewStyleInsetGrouped];
	UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:settings];
	[presenter() presentViewController:navigation animated:YES completion:nil];
}

static UIAction *gameAction(NSString *title, NSString *symbol, void (^handler)(void)) {
	return [UIAction actionWithTitle:title image:[UIImage systemImageNamed:symbol] identifier:nil
		handler:^(UIAction *action) { handler(); }];
}

static UIMenu *gameMenu() {
	auto scene = TVPMainScene::GetInstance();
	UIAction *cursor = gameAction(@"Cursor Mode", @"cursorarrow", ^{ scene->toggleVirtualMouseCursor(); gameButton.menu = gameMenu(); });
	cursor.state = scene->isVirtualMouseMode() ? UIMenuElementStateOn : UIMenuElementStateOff;
	UIAction *quit = gameAction(@"Quit to Library", @"rectangle.portrait.and.arrow.right", ^{
		UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Quit this game?"
			message:@"Unsaved progress will be lost." preferredStyle:UIAlertControllerStyleAlert];
		[alert addAction:[UIAlertAction actionWithTitle:@"Keep Playing" style:UIAlertActionStyleCancel handler:nil]];
		[alert addAction:[UIAlertAction actionWithTitle:@"Quit to Library" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
			Application->Terminate();
		}]];
		[presenter() presentViewController:alert animated:YES completion:nil];
	});
	quit.attributes = UIMenuElementAttributesDestructive;
	return [UIMenu menuWithTitle:@"" children:@[cursor,
		gameAction(@"Keyboard", @"keyboard", ^{ scene->attachWithIME(); }),
		gameAction(@"Game Commands", @"list.bullet", ^{ TVPOpenGameCommands(); }),
		gameAction(@"Game Windows", @"square.on.square", ^{ scene->toggleWindowManager(); }),
		gameAction(@"Settings", @"gearshape", ^{ TVPShowIOSSettings(); }), quit]];
}

void TVPSetIOSGameMenuVisible(bool visible) {
	if (!visible) TVPCloseIOSGameCommands();
	[gameButton removeFromSuperview];
	gameButton = nil;
	if (!visible) return;
	UIView *surface = gameSurface();
	gameButton = [UIButton buttonWithType:UIButtonTypeSystem];
	if (@available(iOS 26.0, *)) gameButton.configuration = UIButtonConfiguration.glassButtonConfiguration;
	else {
		gameButton.backgroundColor = [UIColor.secondarySystemBackgroundColor colorWithAlphaComponent:0.8];
		gameButton.layer.cornerRadius = 22;
	}
	[gameButton setImage:[UIImage systemImageNamed:@"ellipsis"] forState:UIControlStateNormal];
	gameButton.accessibilityLabel = @"Game controls";
	gameButton.menu = gameMenu();
	gameButton.showsMenuAsPrimaryAction = YES;
	gameButton.translatesAutoresizingMaskIntoConstraints = NO;
	[surface addSubview:gameButton];
	[NSLayoutConstraint activateConstraints:@[
		[gameButton.trailingAnchor constraintEqualToAnchor:surface.safeAreaLayoutGuide.trailingAnchor constant:-8],
		[gameButton.topAnchor constraintEqualToAnchor:surface.safeAreaLayoutGuide.topAnchor constant:4],
		[gameButton.widthAnchor constraintEqualToConstant:44], [gameButton.heightAnchor constraintEqualToConstant:44]]];
}
