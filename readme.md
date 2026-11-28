Kirikiroid2 - A cross-platform port of Kirikiri2/KirikiriZ
==========================================================

Based on most code from [Kirikiri2](http://kikyou.info/tvp/) and [KirikiriZ](https://github.com/krkrz/krkrz)

Video playback module modified from [kodi](https://github.com/xbmc/xbmc)

Some string code from [glibc](https://www.gnu.org/s/libc) and [Apple Libc](https://opensource.apple.com/source/Libc).

Real-time texture codec modified from [etcpak](https://bitbucket.org/wolfpld/etcpak.git), [pvrtccompressor](https://bitbucket.org/jthlim/pvrtccompressor), [astcrt](https://github.com/daoo/astcrt)

Android storage accessing code from [AmazeFileManager](https://github.com/arpitkh96/AmazeFileManager)

### iOS host integration

The iOS launcher uses UIKit to browse the app’s Documents folder and recent games.
Use **Import Folder** to copy a complete game from Files into the app’s Documents.
Open its folder and tap **Play** for an extracted game with `startup.tjs` or a
game packaged as `data.xp3`. Other playable XP3 archives can be tapped directly.
**File Manager** browses Documents with native navigation. **Library** returns
to the launcher from any folder. The native library requires
iOS 14 or later. Build the host with the iOS 26 SDK or later for Liquid Glass
navigation on supported systems.

### Build an iPhone IPA

On GitHub, open **Actions → Build iOS IPA → Run workflow**. The default build
restores the device dependencies, generates the Xcode project, and builds the
shared Kirikiroid2 scheme. A successful run uploads an unsigned arm64 IPA. Sign
the IPA with a matching provisioning profile before installing it on a device.

For a local build, use a Mac with Xcode 26 or newer selected, Git, CMake 3.24+
and Python 3.8+. From the repository root run:

```sh
bash scripts/ios/prepare.sh
bash scripts/build-ios-ipa.sh build/ios/Kirikiroid2.xcodeproj Kirikiroid2 build/Kirikiroid2-unsigned.ipa
```

The generated Xcode project can also be opened directly. Dependencies live in
`build/ios-deps`. The host uses Cocos2d-x 3.11.1 and its v3-deps-94 libraries.
The resource preparation step checks the original 1.3.9 IPA checksum and copies
its Cocos UI assets and font. The application executable is compiled from this
checkout. The Cocos compatibility patch and p7zip source selection draw on the
[Kirikiroid2-NX port](https://github.com/Erige005/Kirikiroid2-NX/tree/e96b6034c292c6ccdb099823ab6a0a6b505f77f3/platforms/switch).
