cmake_minimum_required(VERSION 3.24)
project(Kirikiroid2 LANGUAGES C CXX OBJCXX)
set(CMAKE_XCODE_GENERATE_SCHEME ON)
set(CMAKE_CXX_STANDARD 14)
set(CMAKE_OBJCXX_STANDARD 14)
get_filename_component(ROOT "${CMAKE_CURRENT_SOURCE_DIR}/../.." ABSOLUTE)
set(CORE "${ROOT}/src/core")
set(DEPS "${ROOT}/build/ios-deps")
set(COCOS "${DEPS}/cocos")
set(PORTS "${DEPS}/packages/arm64-ios-release")
set(SZ "${DEPS}/7zip")
set(NATIVE "${DEPS}/device")
# Mirror the portable translation units from src/core/Android.mk.
set(engine_dirs base base/win32 environ environ/ConfigManager environ/cocos2d environ/ui
    environ/ui/extension extension movie movie/ffmpeg msg sound sound/ARM sound/win32
    tjs2 utils utils/encoding utils/minizip utils/win32 visual visual/ARM visual/gl visual/ogl visual/win32)
set(engine)
set(includes)
foreach(dir IN LISTS engine_dirs)
    file(GLOB sources "${CORE}/${dir}/*.c" "${CORE}/${dir}/*.cpp")
    list(APPEND engine ${sources})
    list(APPEND includes "${CORE}/${dir}")
endforeach()
foreach(exclude IN ITEMS base/win32/FuncStubs.cpp base/win32/SusieArchive.cpp
        environ/cocos2d/CustomFileUtils.cpp environ/MainFormUnit.cpp sound/xmmlib.cpp sound/MathAlgorithms.cpp
        sound/WaveFormatConverter_SSE.cpp sound/win32/tvpsnd.c visual/Resampler.cpp visual/win32/GDIFontRasterizer.cpp
        visual/win32/NativeFreeTypeFace.cpp visual/win32/TVPSysFont.cpp visual/win32/VSyncTimingThread.cpp)
    list(REMOVE_ITEM engine "${CORE}/${exclude}")
endforeach()
file(GLOB plugins "${ROOT}/src/plugins/*.cpp" "${ROOT}/src/plugins/*.c")
file(GLOB_RECURSE assets "${DEPS}/res/*")
foreach(asset IN LISTS assets)
    file(RELATIVE_PATH rel "${DEPS}" "${asset}")
    get_filename_component(dir "${rel}" DIRECTORY)
    set_source_files_properties("${asset}" PROPERTIES MACOSX_PACKAGE_LOCATION "Resources/${dir}")
endforeach()

# Compile the Swift translation bridge with its own driver flags. The engine
# uses forced C headers which the Swift driver cannot consume.
execute_process(COMMAND xcrun --sdk iphoneos --show-sdk-path OUTPUT_VARIABLE swift_sdk
    OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
execute_process(COMMAND xcrun --sdk iphoneos --find swiftc OUTPUT_VARIABLE swift_compiler
    OUTPUT_STRIP_TRAILING_WHITESPACE COMMAND_ERROR_IS_FATAL ANY)
get_filename_component(swift_bin "${swift_compiler}" DIRECTORY)
get_filename_component(swift_runtime "${swift_bin}/../lib/swift/iphoneos" ABSOLUTE)
set(command_titles_object "${CMAKE_CURRENT_BINARY_DIR}/CommandTitles.o")
add_custom_command(OUTPUT "${command_titles_object}"
    COMMAND "${swift_compiler}" -parse-as-library -swift-version 5 -O
        -target "arm64-apple-ios${CMAKE_OSX_DEPLOYMENT_TARGET}" -sdk "${swift_sdk}"
        -emit-object "${CMAKE_CURRENT_SOURCE_DIR}/CommandTitles.swift" -o "${command_titles_object}"
    DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/CommandTitles.swift" VERBATIM)
set_source_files_properties("${command_titles_object}" PROPERTIES GENERATED TRUE EXTERNAL_OBJECT TRUE)
add_executable(Kirikiroid2 MACOSX_BUNDLE "${command_titles_object}" Host.mm Platform.mm Settings.mm GameCommands.mm ${engine} ${plugins} ${assets}
    "${CORE}/environ/cocos2d/CustomFileUtils.mm" "${CORE}/environ/win32/SystemControl.cpp"
    "${CORE}/msg/win32/MsgImpl.cpp" "${CORE}/msg/win32/OptionsDesc.cpp"
    "${ROOT}/src/plugins/ncbind/ncbind.cpp")
set_source_files_properties("${CORE}/visual/LoadJXR.cpp" PROPERTIES COMPILE_DEFINITIONS "__ANSI__;DISABLE_PERF_MEASUREMENT")
set_source_files_properties(Host.mm Platform.mm Settings.mm GameCommands.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
set_target_properties(Kirikiroid2 PROPERTIES
    MACOSX_BUNDLE_INFO_PLIST "${CMAKE_CURRENT_SOURCE_DIR}/Info.plist"
    # The IPA packages the build product directly. LiveContainer loads this
    # executable as a guest, so bundled fallbacks must be relative to its image.
    BUILD_WITH_INSTALL_RPATH TRUE
    INSTALL_RPATH "/usr/lib/swift;@loader_path/Frameworks"
    INSTALL_RPATH_USE_LINK_PATH FALSE
    XCODE_ATTRIBUTE_ALWAYS_EMBED_SWIFT_STANDARD_LIBRARIES YES
    XCODE_ATTRIBUTE_PRODUCT_BUNDLE_IDENTIFIER org.kirikiroid2.player
    XCODE_ATTRIBUTE_TARGETED_DEVICE_FAMILY "1,2"
    XCODE_ATTRIBUTE_INSTALL_PATH "/Applications"
    XCODE_ATTRIBUTE_SKIP_INSTALL NO)
install(TARGETS Kirikiroid2 BUNDLE DESTINATION Applications)
target_compile_definitions(Kirikiroid2 PRIVATE TJS_TEXT_OUT_CRLF USE_UNICODE_FSTRING
    __STDC_CONSTANT_MACROS _7ZIP_ST CC_TARGET_OS_IPHONE=1)
target_compile_options(Kirikiroid2 PRIVATE -fno-strict-aliasing -fno-delete-null-pointer-checks
    -Wno-c++11-narrowing -Wno-register "SHELL:-include limits.h" "SHELL:-include math.h")
target_include_directories(Kirikiroid2 PRIVATE ${includes} "${CORE}" "${CORE}/environ/win32"
    "${CORE}/environ/sdl" "${CORE}/msg/win32" "${ROOT}/src/plugins" "${ROOT}/src/plugins/ncbind"
    "${CMAKE_CURRENT_SOURCE_DIR}/include" "${DEPS}" "${NATIVE}/include" "${PORTS}/include"
    "${PORTS}/include/jxrlib" "${PORTS}/include/opencv4" "${PORTS}/include/SDL2" "${PORTS}/include/opus"
    "${COCOS}" "${COCOS}/cocos" "${COCOS}/cocos/platform" "${COCOS}/extensions" "${COCOS}/cocos/editor-support"
    "${COCOS}/external" "${COCOS}/external/tinyxml2" "${COCOS}/external/freetype2/include/ios"
    "${COCOS}/external/freetype2/include/ios/freetype2" "${COCOS}/external/png/include/ios"
    "${COCOS}/external/webp/include/ios")
include(SevenZip.cmake)
target_link_options(Kirikiroid2 PRIVATE "-ObjC" "-weak_framework" "Translation")
target_link_directories(Kirikiroid2 PRIVATE "${swift_runtime}" "${swift_sdk}/usr/lib/swift")
# All ports in this prefix were built for arm64-iphoneos. Use full paths to avoid host libraries.
file(GLOB port_archives "${PORTS}/lib/*.a" "${PORTS}/lib/manual-link/*.a")
target_link_libraries(Kirikiroid2 PRIVATE "${NATIVE}/lib/libcocos2d iOS.a"
    "${NATIVE}/lib/libunrar.a" "${NATIVE}/lib/libbpg.a")
foreach(lib avformat avfilter avcodec swresample swscale avutil)
    target_link_libraries(Kirikiroid2 PRIVATE "${NATIVE}/lib/lib${lib}.a")
endforeach()
target_link_libraries(Kirikiroid2 PRIVATE ${port_archives} z bz2 sqlite3 iconv resolv xml2 c++)
foreach(framework UIKit Foundation QuartzCore CoreGraphics CoreText CoreFoundation OpenGLES
    OpenAL AVFoundation AudioToolbox CoreAudio CoreMedia CoreVideo VideoToolbox
    Security GameController CoreMotion SystemConfiguration CFNetwork Accelerate
    CoreBluetooth CoreHaptics Metal MetalKit AVFAudio MediaPlayer)
    target_link_libraries(Kirikiroid2 PRIVATE "-framework ${framework}")
endforeach()
