#pragma once

#include "cocos2d.h"
#include <algorithm>
#include <deque>
#include <functional>

inline cocos2d::Size TVPIOSDesignSize(const cocos2d::Size &frame) {
	const float longEdge = std::max(frame.width, frame.height);
	if (frame.width <= 0 || frame.height <= 0) return cocos2d::Size(960, 640);
	return cocos2d::Size(960.f * frame.width / longEdge, 960.f * frame.height / longEdge);
}

// UIKit measures the top inset downwards. Cocos positions nodes from the bottom left.
inline cocos2d::Rect TVPIOSContentRect(const cocos2d::Size &design, const cocos2d::Size &points,
		float left, float bottom, float right, float top) {
	if (points.width <= left + right || points.height <= top + bottom)
		return cocos2d::Rect(0, 0, design.width, design.height);
	float x = design.width / points.width, y = design.height / points.height;
	return cocos2d::Rect(left * x, bottom * y,
		(points.width - left - right) * x, (points.height - top - bottom) * y);
}

cocos2d::Rect TVPIOSSafeRect(const cocos2d::Size &designSize);
float TVPIOSMinimumHitSize();
void TVPObserveIOSLayout();
#ifdef __OBJC__
@class UINavigationController;
void TVPPushIOSSettings(UINavigationController *library);
#endif
class tTJSNI_MenuItem;
void TVPShowIOSGameCommands(tTJSNI_MenuItem *root);
void TVPCloseIOSGameCommands();
void TVPShowIOSSettings();
void TVPSetIOSGameMenuVisible(bool visible);
void TVPPresentIOSLibrary(const std::deque<std::string> &recent,
	const std::function<bool(const std::string &)> &launch);
