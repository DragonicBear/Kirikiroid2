// Compiled by the iOS Objective-C++ translation unit, including in existing host projects.
#import <UIKit/UIKit.h>
#include "IOSInterface.h"
#include "cocos2d/MainScene.h"

static UIView *TVPRenderView() {
	auto view = cocos2d::Director::getInstance()->getOpenGLView();
	return view ? (__bridge UIView *)view->getEAGLView() : nil;
}

cocos2d::Rect TVPIOSSafeRect(const cocos2d::Size &size) {
	UIView *view = TVPRenderView();
	CGSize bounds = view.bounds.size;
	if (@available(iOS 11.0, *)) {
		UIEdgeInsets insets = view.safeAreaInsets;
		return TVPIOSContentRect(size, cocos2d::Size(bounds.width, bounds.height),
			insets.left, insets.bottom, insets.right, insets.top);
	}
	return cocos2d::Rect(0, 0, size.width, size.height);
}

float TVPIOSMinimumHitSize() {
	CGSize points = TVPRenderView().bounds.size;
	CGFloat longEdge = std::max(points.width, points.height);
	return longEdge > 0 ? 44.f * 960.f / longEdge : 44.f;
}

@interface KRLayoutObserver : UIView
@end
@implementation KRLayoutObserver
- (void)layoutSubviews {
	[super layoutSubviews];
	auto scene = TVPMainScene::GetInstance();
	UIView *view = self.superview;
	if (scene && view) {
		CGSize size = view.bounds.size;
		scene->refreshIOSLayout(cocos2d::Size(round(size.width * view.contentScaleFactor),
			round(size.height * view.contentScaleFactor)));
	}
}
- (void)safeAreaInsetsDidChange {
	[super safeAreaInsetsDidChange];
	[self setNeedsLayout];
}
@end

void TVPObserveIOSLayout() {
	UIView *view = TVPRenderView();
	KRLayoutObserver *observer = [[KRLayoutObserver alloc] initWithFrame:view.bounds];
	observer.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	observer.userInteractionEnabled = NO;
	observer.accessibilityElementsHidden = YES;
	[view addSubview:observer];
#if !__has_feature(objc_arc)
	[observer release];
#endif
}

#include "tjsCommHead.h"
int TVPCheckArchive(const ttstr &localname);

API_AVAILABLE(ios(14.0))
@interface KRGameLibrary : UITableViewController <UIDocumentPickerDelegate> {
@public
	std::function<bool(const std::string &)> launch;
}
@property(nonatomic, copy) NSString *directory;
@property(nonatomic, copy) NSArray<NSString *> *recent;
@property(nonatomic, copy) NSArray<NSURL *> *entries;
@property(nonatomic) BOOL directoryUnavailable;
@property(nonatomic, copy) NSURL *game;
@property(nonatomic) NSUInteger loadGeneration;
@end

@implementation KRGameLibrary
#if !__has_feature(objc_arc)
- (void)dealloc {
	[_directory release];
	[_recent release];
	[_entries release];
	[_game release];
	[super dealloc];
}
#endif

- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = self.recent ? NSLocalizedString(@"Game Library", nil) : self.directory.lastPathComponent;
	// Standard navigation items adopt Liquid Glass when linked against the iOS 26 SDK.
	UIBarButtonItemStyle style = UIBarButtonItemStylePlain;
#if __IPHONE_OS_VERSION_MAX_ALLOWED >= 260000
	if (@available(iOS 26.0, *)) style = UIBarButtonItemStyleProminent;
#endif
	UIBarButtonItem *browse = [[UIBarButtonItem alloc]
		initWithTitle:(self.recent ? @"Settings" : @"Library") style:style
		target:self action:@selector(openNavigationItem)];
	self.navigationItem.rightBarButtonItem = browse;
#if !__has_feature(objc_arc)
	[browse release];
#endif
	if (self.recent) {
		UIBarButtonItem *add = [[UIBarButtonItem alloc] initWithTitle:@"Import Folder" style:UIBarButtonItemStylePlain
			target:self action:@selector(importFolder)];
		self.navigationItem.leftBarButtonItem = add;
#if !__has_feature(objc_arc)
		[add release];
#endif
	}
	self.tableView.rowHeight = UITableViewAutomaticDimension;
	self.tableView.estimatedRowHeight = 54;
}

- (void)viewWillAppear:(BOOL)animated {
	[super viewWillAppear:animated];
	[self reloadDirectory];
}

- (void)reloadDirectory {
	NSString *directory = self.directory;
	NSUInteger generation = ++self.loadGeneration;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSFileManager *files = NSFileManager.defaultManager;
		NSURL *base = [NSURL fileURLWithPath:directory isDirectory:YES];
		NSArray *contents = [files contentsOfDirectoryAtURL:base includingPropertiesForKeys:@[NSURLIsDirectoryKey]
			options:NSDirectoryEnumerationSkipsHiddenFiles error:nullptr];
		NSMutableArray *entries = [NSMutableArray array];
		NSURL *scriptFolder = nil, *archive = nil;
		for (NSURL *url in contents) {
			NSString *name = url.lastPathComponent.lowercaseString;
			if (!url.hasDirectoryPath && [name isEqual:@"startup.tjs"]) scriptFolder = base;
			if (!url.hasDirectoryPath && [name isEqual:@"data.xp3"]) archive = url;
			if (!self.recent || url.hasDirectoryPath || [name.pathExtension isEqual:@"xp3"])
				[entries addObject:url];
		}
		NSArray *sorted = [entries sortedArrayUsingComparator:^NSComparisonResult(NSURL *lhs, NSURL *rhs) {
			return [lhs.lastPathComponent localizedStandardCompare:rhs.lastPathComponent];
		}];
		dispatch_async(dispatch_get_main_queue(), ^{
			if (generation != self.loadGeneration) return;
			self.directoryUnavailable = contents == nil;
			self.entries = sorted;
			self.game = scriptFolder ?: archive;
			[self.tableView reloadData];
		});
	});
}

- (void)openFolder:(NSString *)path {
	KRGameLibrary *child = [[KRGameLibrary alloc] initWithStyle:UITableViewStyleInsetGrouped];
	child.directory = path;
	child->launch = launch;
	[self.navigationController pushViewController:child animated:YES];
#if !__has_feature(objc_arc)
	[child release];
#endif
}

- (void)openNavigationItem {
	if (self.recent) TVPPushIOSSettings(self.navigationController);
	else [self.navigationController popToRootViewControllerAnimated:YES];
}

- (void)importFolder {
	UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
		initWithDocumentTypes:@[@"public.folder"] inMode:UIDocumentPickerModeOpen];
	picker.delegate = self;
	[self presentViewController:picker animated:YES completion:nil];
#if !__has_feature(objc_arc)
	[picker release];
#endif
}

- (void)message:(NSString *)message {
	UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Game Library" message:message
		preferredStyle:UIAlertControllerStyleAlert];
	[alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
	[self presentViewController:alert animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
	NSURL *source = urls.firstObject;
	if (!source) return;
	NSURL *dest = [[NSURL fileURLWithPath:self.directory isDirectory:YES] URLByAppendingPathComponent:source.lastPathComponent];
	self.navigationItem.leftBarButtonItem.enabled = NO;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		BOOL scoped = [source startAccessingSecurityScopedResource];
		NSFileManager *files = NSFileManager.defaultManager;
		NSURL *stage = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:NSUUID.UUID.UUIDString];
		__block NSError *error = nil;
		NSError *coordError = nil;
		NSFileCoordinator *coord = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
		[coord coordinateReadingItemAtURL:source options:0 error:&coordError byAccessor:^(NSURL *url) {
			NSString *path = url.URLByResolvingSymlinksInPath.path;
			if ([files fileExistsAtPath:dest.path] ||
				[stage.URLByResolvingSymlinksInPath.path hasPrefix:[path stringByAppendingString:@"/"]]) {
				error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileWriteFileExistsError userInfo:nil];
			} else if ([files copyItemAtURL:url toURL:stage error:&error]) {
				[files moveItemAtURL:stage toURL:dest error:&error];
			}
		}];
		[files removeItemAtURL:stage error:nullptr];
		if (scoped) [source stopAccessingSecurityScopedResource];
#if !__has_feature(objc_arc)
		[coord release];
#endif
		NSString *failure = (error ?: coordError).localizedDescription;
		dispatch_async(dispatch_get_main_queue(), ^{
			self.navigationItem.leftBarButtonItem.enabled = YES;
			[self reloadDirectory];
			if (failure) [self message:failure];
		});
	});
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return 1 + (self.game ? 1 : 0) + (self.recent.count ? 1 : 0);
}

- (BOOL)isRecentSection:(NSInteger)section {
	return self.recent.count && section == (self.game ? 1 : 0);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	if (self.game && section == 0) return 1;
	return [self isRecentSection:section] ? self.recent.count : self.entries.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	if (self.game && section == 0) return nil;
	return [self isRecentSection:section] ? NSLocalizedString(@"Recently Played", nil) : self.directory.lastPathComponent;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if ((self.game && section == 0) || [self isRecentSection:section] || !self.entries) return nil;
	if (self.directoryUnavailable) return NSLocalizedString(@"This folder could not be read.", nil);
	if (!self.entries.count)
		return NSLocalizedString(@"Use Import Folder in the library to copy a visual novel from Files.", nil);
	return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)index {
	UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"game"];
	if (!cell) {
		cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"game"];
#if !__has_feature(objc_arc)
		[cell autorelease];
#endif
	}
	BOOL play = self.game && index.section == 0;
	BOOL recent = [self isRecentSection:index.section];
	NSURL *url = play ? self.game : recent ? [NSURL fileURLWithPath:self.recent[index.row]] : self.entries[index.row];
	BOOL folder = !play && !recent && url.hasDirectoryPath;
	UIListContentConfiguration *content = [cell defaultContentConfiguration];
	content.text = play ? [@"Play " stringByAppendingString:self.directory.lastPathComponent] : url.lastPathComponent;
	content.secondaryText = play ? (url.hasDirectoryPath ? @"startup.tjs" : url.lastPathComponent) : recent ? url.URLByDeletingLastPathComponent.lastPathComponent : nil;
	content.image = [UIImage systemImageNamed:folder ? @"folder" : (play || recent || [url.pathExtension.lowercaseString isEqual:@"xp3"] ? @"play.circle" : @"doc")];
	cell.contentConfiguration = content;
	cell.accessoryType = folder ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
	cell.accessibilityTraits |= UIAccessibilityTraitButton;
	return cell;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)index {
	if (!self.recent || (self.game && index.section == 0) || [self isRecentSection:index.section]) return nil;
	NSURL *folder = self.entries[index.row];
	if (!folder.hasDirectoryPath) return nil;
	UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
		title:@"Delete" handler:^(UIContextualAction *action, UIView *view, void (^finish)(BOOL)) {
			finish(NO);
			NSString *title = [NSString stringWithFormat:@"Delete “%@”?", folder.lastPathComponent];
			UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
				message:@"This removes the library folder, including any saves inside it." preferredStyle:UIAlertControllerStyleAlert];
			[alert addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
			[alert addAction:[UIAlertAction actionWithTitle:@"Delete Folder" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *unused) {
				dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
					NSError *error = nil;
					BOOL removed = [NSFileManager.defaultManager removeItemAtURL:folder error:&error];
					dispatch_async(dispatch_get_main_queue(), ^{
						if (!removed) [self message:error.localizedDescription];
						else {
							extern void TVPRemoveIOSFolderHistory(const std::string &);
							TVPRemoveIOSFolderHistory(folder.path.fileSystemRepresentation);
							NSString *prefix = [folder.path stringByAppendingString:@"/"];
							self.recent = [self.recent filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(NSString *path, NSDictionary *bindings) {
								return ![path isEqualToString:folder.path] && ![path hasPrefix:prefix];
							}]];
						}
						[self reloadDirectory];
					});
				});
			}]];
			[self presentViewController:alert animated:YES completion:nil];
		}];
	UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[remove]];
	config.performsFirstActionWithFullSwipe = NO;
	return config;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
	[tableView deselectRowAtIndexPath:index animated:YES];
	BOOL play = self.game && index.section == 0;
	BOOL recent = [self isRecentSection:index.section];
	NSURL *url = play ? self.game : recent ? [NSURL fileURLWithPath:self.recent[index.row]] : self.entries[index.row];
	if (!play && !recent && url.hasDirectoryPath) {
		[self openFolder:url.path];
		return;
	}
	if (!play && !recent && [url.lastPathComponent.lowercaseString isEqual:@"startup.tjs"])
		url = url.URLByDeletingLastPathComponent;
	BOOL directory = NO;
	if (![NSFileManager.defaultManager fileExistsAtPath:url.path isDirectory:&directory]) {
		[self message:@"This game has moved. Open its folder in the library."];
		return;
	}
	if (recent && directory && ![NSFileManager.defaultManager fileExistsAtPath:[url.path stringByAppendingPathComponent:@"startup.tjs"]]) {
		[self openFolder:url.path];
		return;
	}
	// XP3 entry points are resolved after the game's startup options and patches load.
	if (!directory && ![url.pathExtension.lowercaseString isEqual:@"xp3"] &&
			TVPCheckArchive(url.path.fileSystemRepresentation) == 0) {
		[self message:@"This file is not a recognized game archive. Choose the main XP3 archive or an extracted game folder."];
		return;
	}
	if (launch(url.path.fileSystemRepresentation)) {
		[self dismissViewControllerAnimated:NO completion:nil];
	} else {
		[self message:@"This game could not be opened. Check that its files are still in the library."];
	}
}
@end

void TVPPresentIOSLibrary(const std::deque<std::string> &recent,
		const std::function<bool(const std::string &)> &launch) {
	if (@available(iOS 14.0, *)) {
		UIViewController *host = TVPRenderView().window.rootViewController;
		if (!host) return;
		KRGameLibrary *library = [[KRGameLibrary alloc] initWithStyle:UITableViewStyleInsetGrouped];
		library.directory = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
		NSMutableArray *paths = [NSMutableArray array];
		for (const auto &path : recent) {
			NSString *value = [NSString stringWithUTF8String:path.c_str()];
			if (value) [paths addObject:value];
		}
		library.recent = paths;
		library->launch = launch;
		UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:library];
		nav.modalPresentationStyle = UIModalPresentationFullScreen;
		void (^presentLibrary)(void) = ^{ [host presentViewController:nav animated:NO completion:nil]; };
		if (host.presentedViewController.isBeingDismissed && host.presentedViewController.transitionCoordinator) {
			[host.presentedViewController.transitionCoordinator animateAlongsideTransition:nil
				completion:^(id<UIViewControllerTransitionCoordinatorContext> context) { presentLibrary(); }];
		} else if (host.presentedViewController) {
			[host dismissViewControllerAnimated:NO completion:presentLibrary];
		} else presentLibrary();
#if !__has_feature(objc_arc)
		[nav release];
		[library release];
#endif
	}
}
