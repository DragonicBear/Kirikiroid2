#import <UIKit/UIKit.h>
#import "platform/ios/CCEAGLView-ios.h"
#include "cocos2d/AppDelegate.h"
#include "cocos2d/MainScene.h"

@interface KRGameSurface : CCEAGLView
@end
@implementation KRGameSurface
- (UIView *)inputAccessoryView {
	UIToolbar *bar = [[UIToolbar alloc] init];
	[bar sizeToFit];
	bar.items = @[[[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil],
		[[UIBarButtonItem alloc] initWithTitle:@"Done" style:UIBarButtonItemStyleDone target:self action:@selector(closeKeyboard)]];
	return bar;
}
- (void)closeKeyboard {
	TVPMainScene::GetInstance()->detachWithIME();
	[self resignFirstResponder];
}
@end

@interface KRHost : UIResponder <UIApplicationDelegate>
@property(nonatomic, strong) UIWindow *window;
@end

@implementation KRHost
- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)options {
	static TVPAppDelegate engine;
	auto app = cocos2d::Application::getInstance();
	app->initGLContextAttrs();
	cocos2d::GLViewImpl::convertAttrs();
	self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
	CCEAGLView *surface = [KRGameSurface viewWithFrame:self.window.bounds
		pixelFormat:(__bridge NSString *)cocos2d::GLViewImpl::_pixelFormat
		depthFormat:cocos2d::GLViewImpl::_depthFormat preserveBackbuffer:NO
		sharegroup:nil multiSampling:NO numberOfSamples:0];
	if (!surface) return NO;
	surface.multipleTouchEnabled = YES;
	surface.contentScaleFactor = self.window.screen.scale;
	UIViewController *controller = [[UIViewController alloc] init];
	controller.view = surface;
	self.window.rootViewController = controller;
	[self.window makeKeyAndVisible];
	auto view = cocos2d::GLViewImpl::createWithEAGLView((__bridge void *)surface);
	cocos2d::Director::getInstance()->setOpenGLView(view);
	app->run();
	return YES;
}
- (void)applicationDidEnterBackground:(UIApplication *)application {
	cocos2d::Application::getInstance()->applicationDidEnterBackground();
}
- (void)applicationWillEnterForeground:(UIApplication *)application {
	cocos2d::Application::getInstance()->applicationWillEnterForeground();
}
@end

int main(int argc, char **argv) {
	@autoreleasepool {
		return UIApplicationMain(argc, argv, nil, NSStringFromClass([KRHost class]));
	}
}
