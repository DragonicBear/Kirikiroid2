#!/usr/bin/env bash
# Restore the exact Cocos ABI, media libraries, and device resources used by the host.
set -euo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
deps="$root/build/ios-deps"
mkdir -p "$deps"
checkout() {
    local name=$1 repo=$2 revision=$3
    if [[ ! -d "$deps/$name/.git" ]]; then
        git init -q "$deps/$name"
    fi
    if ! git -C "$deps/$name" cat-file -e "$revision^{commit}" 2>/dev/null; then
        git -C "$deps/$name" fetch -q --depth=1 "https://github.com/$repo.git" "$revision"
    fi
    git -C "$deps/$name" checkout -q --detach "$revision"
}
checkout cocos cocos2d/cocos2d-x 967f0078c2bf3d0027f0b9034b9a7f05db0e7e82
checkout cocos-external cocos2d/cocos2d-x-3rd-party-libs-bin 0d7871fc069cc134459500152d681ce0d37c6735
checkout ffmpeg zeas2/FFmpeg 896ab301a75f47aca086936c033f10afc2f9e6d8
checkout p7zip p7zip-project/p7zip 96c6249168b6125b523cad2dd3b01de24f527e9f
checkout lzma welovegit/LZMA-SDK a888fba950ae9b24d82243e08020860b1f601465
checkout libbpg mirrorer/libbpg 0e2aadbe40fd8b962440caa51a52c558ccdbc791
checkout unrar pmachapman/unrar 0b2fdce252e1a13503b8cb2b2234bf7f4c704992
checkout vcpkg microsoft/vcpkg 74e6536215718009aae747d86d84b78376bf9e09

# Keep downloaded source trees intact. Assemble the patched dependencies in the build directory.
mkdir -p "$deps/7zip" "$deps/cocos/external"
cp -R "$deps/p7zip/CPP" "$deps/7zip/"
cp -R "$deps/lzma/C" "$deps/7zip/"
cp -R "$deps/p7zip/C" "$deps/7zip/"
git -C "$deps/cocos-external" archive HEAD | tar -x -C "$deps/cocos/external"
# Reset only patched files in our dedicated Cocos dependency before reapplying.
git -C "$deps/cocos" restore -- cocos/2d/CCFontAtlas.cpp cocos/2d/CCFontAtlas.h cocos/platform/apple/CCFileUtils-apple.h cocos/base/CCRefPtr.h cocos/base/CCEventMouse.h cocos/platform/CCImage.h \
    extensions/GUI/CCScrollView/CCScrollView.h cocos/editor-support/cocostudio/WidgetReader/NodeReader/NodeReader.cpp
git -C "$deps/cocos" apply --whitespace=nowarn "$root/scripts/ios/cocos-3.11.1.patch"

ipa="$deps/Kirikiroid2-1.3.9.ipa"
if [[ ! -f "$ipa" ]]; then
    curl -fL --retry 3 https://github.com/zeas2/Kirikiroid2/releases/download/1.3.9/Kirikiroid2_1.3.9.ipa -o "$ipa.part"
    mv "$ipa.part" "$ipa"
fi
python3 "$root/scripts/ios/resources.py" "$ipa" "$deps/res"
if [[ ${1:-} == --sources-only ]]; then exit 0; fi

sdk=$(xcrun --sdk iphoneos --show-sdk-path)
cc=$(xcrun --sdk iphoneos --find clang)
cxx=$(xcrun --sdk iphoneos --find clang++)
flags="-target arm64-apple-ios14.0 -isysroot $sdk"
prefix="$deps/device"
mkdir -p "$prefix/lib" "$prefix/include" "$deps/ffbuild"
"$deps/vcpkg/bootstrap-vcpkg.sh" -disableMetrics
"$deps/vcpkg/vcpkg" install --x-manifest-root="$root/project/ios" --triplet arm64-ios-release \
    --overlay-triplets="$root/project/ios/triplets" --x-install-root="$deps/packages"
(
    cd "$deps/ffbuild"
    "$deps/ffmpeg/configure" --prefix="$prefix" --target-os=darwin --arch=aarch64 \
        --enable-cross-compile --cc="$cc" --cxx="$cxx" --sysroot="$sdk" \
        --extra-cflags="$flags -Wno-incompatible-function-pointer-types -Wno-int-conversion" \
        --extra-ldflags="$flags" --enable-pic --disable-shared --enable-static \
        --disable-programs --disable-doc --disable-devices --disable-network --disable-asm
    make -j3
    make install
)
make -C "$deps/libbpg" -j3 libbpg.a CC="$cc $flags" AR="$(xcrun -f ar)" \
    USE_X265= USE_JCTVC= USE_EMCC= USE_BPGVIEW=
# libbpg embeds a modified FFmpeg decoder. Keep its codec symbols local so
# movie playback and image decoding each use their own compatible implementation.
bpg_object="$prefix/lib/bpg-decoder.o"
xcrun ld -r -arch arm64 -platform_version ios 14.0 "$(xcrun --sdk iphoneos --show-sdk-version)" \
    -syslibroot "$sdk" -all_load "$deps/libbpg/libbpg.a" -o "$bpg_object"
xcrun nm -gjU "$bpg_object" | awk '/^_bpg_/ { print }' > "$deps/bpg-exports.txt"
grep -qx _bpg_decoder_open "$deps/bpg-exports.txt"
xcrun nmedit -s "$deps/bpg-exports.txt" "$bpg_object"
xcrun libtool -static -o "$prefix/lib/libbpg.a" "$bpg_object"
# Request just the upstream library objects so make does not link a host shared object.
make -C "$deps/unrar" -f makefile -f - -j3 WHAT=RARDLL CXX="$cxx $flags" <<'MAKE'
.DEFAULT_GOAL := ios-static
ios-static: $(OBJECTS) $(LIB_OBJ)
	$(AR) rcs libunrar.a $^
MAKE
cp "$deps/unrar/libunrar.a" "$prefix/lib/"

# The original fat WebP archive has misaligned arm64 members. Cocos uses
# these paths in its Xcode target, including its private header search path.
webp="$deps/cocos/external/webp"
ports="$deps/packages/arm64-ios-release"
cp "$ports/lib/libwebp.a" "$webp/prebuilt/ios/libwebp.a"
cp "$ports/include/webp/"*.h "$webp/include/ios/"
# Cocos and TurboJPEG also share the JPEG ABI.
jpeg="$deps/cocos/external/jpeg"
cp "$ports/lib/libjpeg.a" "$jpeg/prebuilt/ios/libjpeg.a"
for header in jconfig.h jerror.h jmorecfg.h jpeglib.h; do
    cp "$ports/include/$header" "$jpeg/include/ios/$header"
done

xcodebuild -project "$deps/cocos/build/cocos2d_libs.xcodeproj" -target 'libcocos2d iOS' \
    -configuration Release -sdk iphoneos ARCHS=arm64 VALID_ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
    IPHONEOS_DEPLOYMENT_TARGET=14.0 CODE_SIGNING_ALLOWED=NO ENABLE_BITCODE=NO \
    CLANG_CXX_LIBRARY=libc++ CLANG_CXX_LANGUAGE_STANDARD=gnu++14 \
    CONFIGURATION_BUILD_DIR="$prefix/lib" build

cmake -S "$root/project/ios" -B "$root/build/ios" -G Xcode \
    -DCMAKE_SYSTEM_NAME=iOS -DCMAKE_OSX_SYSROOT=iphoneos -DCMAKE_OSX_ARCHITECTURES=arm64 \
    -DCMAKE_OSX_DEPLOYMENT_TARGET=14.0
