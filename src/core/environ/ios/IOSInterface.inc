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

API_AVAILABLE(ios(14.0))
@interface KRGameLibrary : UITableViewController {
@public
	std::function<void(const std::string &)> launch;
}
@property(nonatomic, copy) NSString *directory;
@property(nonatomic, copy) NSArray<NSString *> *recent;
@property(nonatomic, copy) NSArray<NSURL *> *entries;
@property(nonatomic) BOOL directoryUnavailable;
@end

@implementation KRGameLibrary
#if !__has_feature(objc_arc)
- (void)dealloc {
	[_directory release];
	[_recent release];
	[_entries release];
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
		initWithTitle:NSLocalizedString(@"File Manager", nil) style:style
		target:self action:@selector(browseFiles)];
	self.navigationItem.rightBarButtonItem = browse;
#if !__has_feature(objc_arc)
	[browse release];
#endif
	self.tableView.rowHeight = UITableViewAutomaticDimension;
	self.tableView.estimatedRowHeight = 54;
	NSString *directory = self.directory;
	dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
		NSArray *keys = @[NSURLIsDirectoryKey];
		NSFileManager *files = [NSFileManager defaultManager];
		NSArray *contents = [files contentsOfDirectoryAtURL:[NSURL fileURLWithPath:directory]
			includingPropertiesForKeys:keys options:NSDirectoryEnumerationSkipsHiddenFiles error:nullptr];
		NSMutableArray *entries = [NSMutableArray array];
		for (NSURL *url in contents) {
			NSNumber *folder = nil;
			[url getResourceValue:&folder forKey:NSURLIsDirectoryKey error:nullptr];
			if (folder.boolValue || [url.pathExtension.lowercaseString isEqualToString:@"xp3"])
				[entries addObject:url];
		}
		NSArray *sorted = [entries sortedArrayUsingComparator:^NSComparisonResult(NSURL *lhs, NSURL *rhs) {
			return [lhs.lastPathComponent localizedStandardCompare:rhs.lastPathComponent];
		}];
		dispatch_async(dispatch_get_main_queue(), ^{
			self.directoryUnavailable = contents == nil;
			self.entries = sorted;
			[self.tableView reloadData];
		});
	});
}

- (void)browseFiles {
	[self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
	return self.recent.count ? 2 : 1;
}

- (BOOL)isRecentSection:(NSInteger)section {
	return self.recent.count && section == 0;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
	return [self isRecentSection:section] ? self.recent.count : self.entries.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
	return [self isRecentSection:section] ? NSLocalizedString(@"Recently Played", nil) : self.directory.lastPathComponent;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
	if ([self isRecentSection:section] || !self.entries) return nil;
	if (self.directoryUnavailable) return NSLocalizedString(@"This folder could not be read.", nil);
	if (!self.entries.count)
		return NSLocalizedString(@"Open File Manager to browse other locations. Game folders and XP3 archives appear here.", nil);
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
	BOOL recent = [self isRecentSection:index.section];
	NSURL *url = recent ? [NSURL fileURLWithPath:self.recent[index.row]] : self.entries[index.row];
	BOOL folder = !recent && url.hasDirectoryPath;
	UIListContentConfiguration *content = [cell defaultContentConfiguration];
	content.text = url.lastPathComponent;
	content.secondaryText = recent ? url.URLByDeletingLastPathComponent.lastPathComponent : nil;
	content.image = [UIImage systemImageNamed:folder ? @"folder" : @"play.circle"];
	cell.contentConfiguration = content;
	cell.accessoryType = folder ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
	cell.accessibilityTraits |= UIAccessibilityTraitButton;
	return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)index {
	[tableView deselectRowAtIndexPath:index animated:YES];
	BOOL recent = [self isRecentSection:index.section];
	NSURL *url = recent ? [NSURL fileURLWithPath:self.recent[index.row]] : self.entries[index.row];
	if (!recent && url.hasDirectoryPath && ![[NSFileManager defaultManager]
			fileExistsAtPath:[url.path stringByAppendingPathComponent:@"startup.tjs"]]) {
		KRGameLibrary *child = [[KRGameLibrary alloc] initWithStyle:UITableViewStyleInsetGrouped];
		child.directory = url.path;
		child->launch = launch;
		[self.navigationController pushViewController:child animated:YES];
#if !__has_feature(objc_arc)
		[child release];
#endif
		return;
	}
	[self dismissViewControllerAnimated:YES completion:^{ self->launch(url.path.fileSystemRepresentation); }];
}
@end

void TVPPresentIOSLibrary(const std::deque<std::string> &recent,
		const std::function<void(const std::string &)> &launch) {
	if (@available(iOS 14.0, *)) {
		UIViewController *host = TVPRenderView().window.rootViewController;
		if (!host || host.presentedViewController) return;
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
		[host presentViewController:nav animated:NO completion:nil];
#if !__has_feature(objc_arc)
		[nav release];
		[library release];
#endif
	}
}
