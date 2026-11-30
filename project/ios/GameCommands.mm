#import <UIKit/UIKit.h>
#include "tjsCommHead.h"
#include "MenuItemImpl.h"
#include "Application.h"
#include "ios/IOSInterface.h"

@interface KRCommandTitles : NSObject
+ (NSString *)clean:(NSString *)caption;
+ (NSString *)englishAlias:(NSString *)label;
+ (void)translate:(NSArray<NSString *> *)labels completion:(void (^)(NSDictionary<NSString *, NSString *> *))completion;
@end

// UIKit retains only paths of opaque identities. Resolve each tap against the live
// script tree because a game can remove, disable or replace items while a sheet is open.
static tTJSVariant rootOwner;
static NSUInteger generation;

static tTJSNI_MenuItem *resolve(NSArray<NSValue *> *path, NSUInteger session) {
	if (session != generation || rootOwner.Type() != tvtObject) return nullptr;
	iTJSDispatch2 *owner = rootOwner.AsObjectNoAddRef();
	if (owner->IsValid(0, nullptr, nullptr, owner) != TJS_S_TRUE) return nullptr;
	tTJSNI_MenuItem *item = nullptr;
	owner->NativeInstanceSupport(TJS_NIS_GETINSTANCE, tTJSNC_MenuItem::ClassID, (iTJSNativeInstance **)&item);
	for (NSValue *identity in path) {
		if (!item || !item->GetEnabled()) return nullptr;
		const auto &children = item->GetChildren();
		auto found = std::find(children.begin(), children.end(), identity.pointerValue);
		if (found == children.end()) return nullptr;
		item = static_cast<tTJSNI_MenuItem *>(*found);
		if (!item->GetVisible()) return nullptr;
	}
	return item;
}

@interface KRCommand : NSObject
@property(copy) NSString *caption;
@property(copy) NSString *title;
@property(copy) NSArray<NSValue *> *path;
@property BOOL submenu, checked, enabled;
@end
@implementation KRCommand
@end

@interface KRCommands : UITableViewController
@property(copy) NSArray<NSValue *> *path;
@property(copy) NSArray<KRCommand *> *rows;
@property NSUInteger session;
@end

@implementation KRCommands
- (void)viewDidLoad {
	[super viewDidLoad];
	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Done"
		style:UIBarButtonItemStyleDone target:self action:@selector(done)];
}
- (void)done { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self reloadCommands];
}
- (void)reloadCommands {
	auto parent = resolve(self.path, self.session);
	NSMutableArray<KRCommand *> *rows = [NSMutableArray array];
	NSMutableDictionary<NSString *, NSNumber *> *aliases = [NSMutableDictionary dictionary];
	NSMutableArray<NSString *> *unknown = [NSMutableArray array];
	if (parent) for (auto child : parent->GetChildren()) {
		auto item = static_cast<tTJSNI_MenuItem *>(child);
		if (!item || !item->GetVisible()) continue;
		ttstr caption;
		item->GetCaption(caption);
		NSString *label = [KRCommandTitles clean:[NSString stringWithUTF8String:caption.AsStdString().c_str()] ?: @""];
		if (!label.length || [label isEqual:@"-"] || [label isEqual:@"+"]) continue;
		KRCommand *row = [[KRCommand alloc] init];
		row.caption = label;
		NSString *alias = [KRCommandTitles englishAlias:label];
		row.title = alias ?: label;
		row.path = [self.path arrayByAddingObject:[NSValue valueWithPointer:item]];
		row.submenu = !item->GetChildren().empty();
		row.checked = item->GetChecked();
		row.enabled = item->GetEnabled();
		// Only recognized language variants are alternatives. Identically named
		// game-specific actions may invoke different scripts.
		NSString *key = alias ? [alias stringByAppendingString:row.submenu ? @"/" : @"!"] : nil;
		NSNumber *position = key ? aliases[key] : nil;
		if (position) {
			KRCommand *old = rows[position.unsignedIntegerValue];
			if (row.enabled != old.enabled ? row.enabled :
				([label caseInsensitiveCompare:alias] == NSOrderedSame && [old.caption caseInsensitiveCompare:alias] != NSOrderedSame))
				rows[position.unsignedIntegerValue] = row;
		} else {
			if (key) aliases[key] = @(rows.count);
			else [unknown addObject:label];
			[rows addObject:row];
		}
	}
	self.rows = rows;
	[self.tableView reloadData];
	NSArray *snapshot = self.rows;
	[KRCommandTitles translate:unknown completion:^(NSDictionary<NSString *, NSString *> *labels) {
		if (self.session != generation || self.rows != snapshot || !labels.count) return;
		for (KRCommand *row in snapshot) if (labels[row.caption]) row.title = labels[row.caption];
		[self.tableView reloadData];
	}];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.rows.count; }
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	return self.rows.count ? nil : @"This game has no commands available here.";
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"command"];
	if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"command"];
	KRCommand *row = self.rows[index.row];
	UIListContentConfiguration *content = cell.defaultContentConfiguration;
	content.text = row.title;
	content.textProperties.color = row.enabled ? UIColor.labelColor : UIColor.secondaryLabelColor;
	cell.contentConfiguration = content;
	cell.accessoryType = row.submenu ? UITableViewCellAccessoryDisclosureIndicator :
		row.checked ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
	cell.userInteractionEnabled = row.enabled;
	cell.accessibilityTraits = UIAccessibilityTraitButton | (row.enabled ? 0 : UIAccessibilityTraitNotEnabled) |
		(row.checked ? UIAccessibilityTraitSelected : 0);
	return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
	[tableView deselectRowAtIndexPath:index animated:YES];
	KRCommand *row = self.rows[index.row];
	auto item = resolve(row.path, self.session);
	if (!item || !item->GetEnabled()) { [self reloadCommands]; return; }
	if (!item->GetChildren().empty()) {
		KRCommands *next = [[KRCommands alloc] initWithStyle:UITableViewStyleInsetGrouped];
		next.session = self.session;
		next.path = row.path;
		next.title = row.title;
		[self.navigationController pushViewController:next animated:YES];
	} else {
		NSUInteger session = self.session;
		NSArray *path = row.path;
		[self dismissViewControllerAnimated:YES completion:^{
			Application->PostUserMessage([path, session] {
				auto live = resolve(path, session);
				if (live && live->GetEnabled() && live->GetChildren().empty()) {
					tTJSVariant keepAlive(live->GetOwnerNoAddRef());
					live->OnClick();
				}
			});
		}];
	}
}
@end

void TVPCloseIOSGameCommands() {
	++generation;
	rootOwner.Clear();
}

void TVPShowIOSGameCommands(tTJSNI_MenuItem *root) {
	auto view = cocos2d::Director::getInstance()->getOpenGLView();
	UIViewController *host = ((__bridge UIView *)view->getEAGLView()).window.rootViewController;
	if (!host || host.presentedViewController) return;
	TVPCloseIOSGameCommands();
	if (root) rootOwner = tTJSVariant(root->GetOwnerNoAddRef());
	KRCommands *commands = [[KRCommands alloc] initWithStyle:UITableViewStyleInsetGrouped];
	commands.path = @[];
	commands.session = generation;
	commands.title = @"Game Commands";
	[host presentViewController:[[UINavigationController alloc] initWithRootViewController:commands] animated:YES completion:nil];
}
