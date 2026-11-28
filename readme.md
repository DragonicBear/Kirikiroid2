Kirikiroid2 - A cross-platform port of Kirikiri2/KirikiriZ
==========================================================

Based on most code from [Kirikiri2](http://kikyou.info/tvp/) and [KirikiriZ](https://github.com/krkrz/krkrz)

Video playback module modified from [kodi](https://github.com/xbmc/xbmc)

Some string code from [glibc](https://www.gnu.org/s/libc) and [Apple Libc](https://opensource.apple.com/source/Libc).

Real-time texture codec modified from [etcpak](https://bitbucket.org/wolfpld/etcpak.git), [pvrtccompressor](https://bitbucket.org/jthlim/pvrtccompressor), [astcrt](https://github.com/daoo/astcrt)

Android storage accessing code from [AmazeFileManager](https://github.com/arpitkh96/AmazeFileManager)

### iOS host integration

The iOS launcher uses UIKit to browse the app’s Documents folder and recent games.
Tap an XP3 archive or a folder containing `startup.tjs` to play. File Manager opens
the existing browser, preferences, and file tools. The native library requires
iOS 14 or later. Build the host with the iOS 26 SDK or later for Liquid Glass
navigation on supported systems.

This checkout contains the engine sources. Building an app requires the iOS
host project, its Cocos2d-x fork, platform services, and compiled UI resources.
The host should compile `CustomFileUtils.mm` as Objective-C++ for iOS. It includes
the UIKit bridge. Enable the orientations the host supports and supply a launch
screen so iOS gives the renderer the full display bounds.

### Build an iPhone IPA on GitHub

The manual **Build iOS IPA** workflow archives the selected revision on a GitHub
macOS runner. It produces an unsigned arm64 device IPA without Apple signing secrets.

1. Supply a complete iOS host in the repository or a checked-out submodule. Its shared
   app scheme must build this checkout’s engine and UIKit changes and bundle the
   required UI resources. Include or restore its dependencies before the archive step.
   The original 1.3.9 source tag contains only the Android project. Its downloadable
   IPA is the already-built original app.
2. Once the workflow is on your fork’s default branch, open **Actions → Build iOS IPA
   → Run workflow**. Select the branch containing the host, enter the path to its
   Xcode workspace or project, and enter the shared scheme name. The defaults are
   suggested locations for a future host.
3. Download the artifact from the completed run and unzip it to get
   `Kirikiroid2-unsigned.ipa`. Sign it with your Apple identity and a matching
   provisioning profile using your preferred sideloading tool to install it on an iPhone.

On a Mac with Xcode 26 or later, run the same build from the repository root:

```sh
bash scripts/build-ios-ipa.sh project/ios/Kirikiroid2.xcodeproj Kirikiroid2 build/Kirikiroid2-unsigned.ipa
```
