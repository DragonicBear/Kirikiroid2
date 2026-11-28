#import <UIKit/UIKit.h>
#import <mach/mach.h>
#import <os/proc.h>
#include <chrono>
#include <sys/stat.h>
#include <sys/time.h>
#include <sched.h>
#undef st_atime
#undef st_mtime
#undef st_ctime
#include "Platform.h"
#include "cocos2d.h"

static NSString *string(const std::string &value) {
	return [NSString stringWithUTF8String:value.c_str()];
}
static UIViewController *presenter() {
	auto view = cocos2d::Director::getInstance()->getOpenGLView();
	UIViewController *controller = ((__bridge UIView *)view->getEAGLView()).window.rootViewController;
	while (controller.presentedViewController) controller = controller.presentedViewController;
	return controller;
}

const std::vector<std::string> &TVPGetApplicationHomeDirectory() {
	static const std::vector<std::string> paths = [] {
		NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
		std::vector<std::string> roots;
		for (NSURL *url in @[documents, [NSURL fileURLWithPath:NSHomeDirectory()], NSBundle.mainBundle.bundleURL]) {
			roots.emplace_back(url.fileSystemRepresentation);
			roots.emplace_back(url.URLByResolvingSymlinksInPath.fileSystemRepresentation);
		}
		return roots;
	}();
	return paths;
}
std::vector<std::string> TVPGetDriverPath() {
	NSURL *dir = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
	return {dir.fileSystemRepresentation};
}
std::vector<std::string> TVPGetAppStoragePath() { return {}; }
bool TVPCheckStartupArg() { return false; }
bool TVPCheckStartupPath(const std::string &path) {
	return [NSFileManager.defaultManager fileExistsAtPath:string(path)];
}
std::string TVPGetPackageVersionString() {
	NSString *version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
	return version.UTF8String ?: "";
}
std::string TVPGetCurrentLanguage() {
	NSString *language = NSLocale.preferredLanguages.firstObject.lowercaseString;
	if ([language hasPrefix:@"ja"]) return "ja_jp";
	if ([language hasPrefix:@"zh"]) {
		return [language containsString:@"hant"] || [language containsString:@"tw"] ||
			[language containsString:@"hk"] ? "zh_tw" : "zh_cn";
	}
	return "en_us";
}
bool TVPCreateFolders(const ttstr &path) {
	return [NSFileManager.defaultManager createDirectoryAtPath:string(path.AsStdString())
		withIntermediateDirectories:YES attributes:nil error:nullptr];
}
bool TVPWriteDataToFile(const ttstr &path, const void *data, unsigned int size) {
	return [[NSData dataWithBytes:data length:size] writeToFile:string(path.AsStdString()) atomically:YES];
}
bool TVPDeleteFile(const std::string &path) {
	return [NSFileManager.defaultManager removeItemAtPath:string(path) error:nullptr];
}
bool TVPRenameFile(const std::string &from, const std::string &to) {
	return [NSFileManager.defaultManager moveItemAtPath:string(from) toPath:string(to) error:nullptr];
}
bool TVP_stat(const char *path, tTVP_stat &out) {
	struct stat s;
	if (stat(path, &s)) return false;
	out.st_size = s.st_size;
	out.st_mode = s.st_mode;
	out.st_atime = s.st_atimespec.tv_sec;
	out.st_mtime = s.st_mtimespec.tv_sec;
	out.st_ctime = s.st_ctimespec.tv_sec;
	return true;
}
bool TVP_stat(const tjs_char *path, tTVP_stat &out) {
	return TVP_stat(ttstr(path).AsStdString().c_str(), out);
}
void TVP_utime(const char *path, time_t modified) {
	struct timeval times[2] = {{modified, 0}, {modified, 0}};
	utimes(path, times);
}
void TVPGetMemoryInfo(TVPMemoryInfo &info) {
	info = {};
	info.MemTotal = NSProcessInfo.processInfo.physicalMemory / 1024;
	info.MemFree = os_proc_available_memory() / 1024;
}
tjs_int TVPGetSystemFreeMemory() { return os_proc_available_memory() / (1024 * 1024); }
tjs_int TVPGetSelfUsedMemory() {
	task_vm_info_data_t info = {};
	mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
	if (task_info(mach_task_self(), TASK_VM_INFO, reinterpret_cast<task_info_t>(&info), &count) != KERN_SUCCESS) return 0;
	return info.phys_footprint / (1024 * 1024);
}
tjs_uint32 TVPGetRoughTickCount32() {
	using namespace std::chrono;
	return static_cast<tjs_uint32>(duration_cast<milliseconds>(steady_clock::now().time_since_epoch()).count());
}
void TVPRelinquishCPU() { sched_yield(); }
void TVPPrintLog(const char *message) { NSLog(@"%s", message); }
void TVPProcessInputEvents() { CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0, true); }
void TVPForceSwapBuffer() { cocos2d::Director::getInstance()->getOpenGLView()->swapBuffers(); }
void TVPShowIME(int, int, int, int) { cocos2d::Director::getInstance()->getOpenGLView()->setIMEKeyboardState(true); }
void TVPHideIME() { cocos2d::Director::getInstance()->getOpenGLView()->setIMEKeyboardState(false); }
void TVPSendToOtherApp(const std::string &path) {
	NSURL *url = [NSURL fileURLWithPath:string(path)];
	dispatch_async(dispatch_get_main_queue(), ^{
		UIViewController *host = presenter();
		UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[url] applicationActivities:nil];
		share.popoverPresentationController.sourceView = host.view;
		share.popoverPresentationController.sourceRect = host.view.bounds;
		[host presentViewController:share animated:YES completion:nil];
	});
}
void TVPExitApplication(int code) { exit(code); }
void TVPControlAdDialog(int, int, int) {}
void TVPFetchSDCardPermission() {}

// The scripting API expects a synchronous result, including when invoked on its UI thread.
static int prompt(NSString *title, NSString *message, NSArray<NSString *> *buttons, NSString **input) {
	if (!buttons.count) return -1;
	__block NSInteger selected = -1;
	__block NSString *value = input ? *input : nil;
	BOOL wantsText = input != nullptr;
	BOOL mainThread = NSThread.isMainThread;
	dispatch_semaphore_t done = dispatch_semaphore_create(0);
	void (^show)(void) = ^{
		UIViewController *host = presenter();
		if (!host || !host.view.window) { dispatch_semaphore_signal(done); return; }
		UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message
			preferredStyle:UIAlertControllerStyleAlert];
		if (wantsText) [alert addTextFieldWithConfigurationHandler:^(UITextField *field) { field.text = value; }];
		[buttons enumerateObjectsUsingBlock:^(NSString *label, NSUInteger i, BOOL *stop) {
			[alert addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault
				handler:^(UIAlertAction *action) {
					selected = i;
					if (wantsText) value = alert.textFields.firstObject.text;
					dispatch_semaphore_signal(done);
				}]];
		}];
		[host presentViewController:alert animated:YES completion:nil];
	};
	if (mainThread) {
		auto director = cocos2d::Director::getInstance();
		director->stopAnimation();
		show();
		while (dispatch_semaphore_wait(done, DISPATCH_TIME_NOW)) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.03, true);
		director->startAnimation();
	} else {
		dispatch_async(dispatch_get_main_queue(), show);
		dispatch_semaphore_wait(done, DISPATCH_TIME_FOREVER);
	}
	if (input) *input = value;
	return (int)selected;
}
int TVPShowSimpleMessageBox(const char *message, const char *caption, unsigned int count, const char **titles) {
	NSMutableArray *buttons = [NSMutableArray array];
	for (unsigned int i = 0; i < count; ++i) [buttons addObject:string(titles[i]) ?: @""];
	return prompt(string(caption), string(message), buttons, nullptr);
}
static NSArray *buttonTitles(const std::vector<ttstr> &buttons) {
	NSMutableArray *titles = [NSMutableArray array];
	for (const ttstr &button : buttons) [titles addObject:string(button.AsStdString()) ?: @""];
	return titles;
}
int TVPShowSimpleMessageBox(const ttstr &message, const ttstr &caption, const std::vector<ttstr> &buttons) {
	return prompt(string(caption.AsStdString()), string(message.AsStdString()), buttonTitles(buttons), nullptr);
}
int TVPShowSimpleInputBox(ttstr &text, const ttstr &caption, const ttstr &message, const std::vector<ttstr> &buttons) {
	NSString *value = string(text.AsStdString());
	int answer = prompt(string(caption.AsStdString()), string(message.AsStdString()), buttonTitles(buttons), &value);
	if (answer >= 0) text = value.UTF8String;
	return answer;
}

void TVPShowIOSStartupError(const ttstr &error, const ttstr &selected, const ttstr &project, const ttstr &log) {
	NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
	NSURL *file = [documents URLByAppendingPathComponent:@"Kirikiroid2-startup.txt"];
	NSString *report = [NSString stringWithFormat:@"Kirikiroid2 build %@\nSelected: %@\nProject: %@\nError: %@\n%@",
		[NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleVersion"], string(selected.AsStdString()),
		string(project.AsStdString()), string(error.AsStdString()), string(log.AsStdString())];
	BOOL saved = [report writeToURL:file atomically:YES encoding:NSUTF8StringEncoding error:nullptr];
	NSString *detail = string(error.AsStdString());
	if (saved) detail = [detail stringByAppendingString:@"\n\nReport saved in Documents/Kirikiroid2-startup.txt."];
	if (prompt(@"Game could not start", detail, @[@"Close", @"Copy Report"], nullptr) == 1)
		UIPasteboard.generalPasteboard.string = report;
}
