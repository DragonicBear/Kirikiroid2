# p7zip 16.02 supplies the POSIX C++ archive writer. LZMA SDK 16.04 supplies its C decoder.
file(GLOB sz_c "${SZ}/C/*.c")
list(FILTER sz_c EXCLUDE REGEX "/(LzFindMt|MtCoder|DllSecur|Bcj2Enc|Ppmd8|Ppmd8Dec|Ppmd8Enc)\\.c$")
set(SZ_CPP_SRC
  ${SZ}/CPP/7zip/Archive/7z/7zOut.cpp ${SZ}/CPP/7zip/Archive/7z/7zEncode.cpp
  ${SZ}/CPP/7zip/Archive/7z/7zSpecStream.cpp ${SZ}/CPP/7zip/Archive/Common/CoderMixer2.cpp
  ${SZ}/CPP/7zip/Common/CreateCoder.cpp ${SZ}/CPP/7zip/Common/FilterCoder.cpp
  ${SZ}/CPP/7zip/Common/MethodProps.cpp ${SZ}/CPP/7zip/Common/StreamBinder.cpp
  ${SZ}/CPP/7zip/Common/LimitedStreams.cpp ${SZ}/CPP/7zip/Common/InBuffer.cpp
  ${SZ}/CPP/7zip/Archive/7z/7zHeader.cpp
  ${SZ}/CPP/7zip/Common/StreamObjects.cpp ${SZ}/CPP/7zip/Common/StreamUtils.cpp ${SZ}/CPP/7zip/Common/OutBuffer.cpp
  ${SZ}/CPP/7zip/Compress/LzmaEncoder.cpp ${SZ}/CPP/7zip/Compress/LzmaDecoder.cpp
  ${SZ}/CPP/7zip/Compress/LzmaRegister.cpp ${SZ}/CPP/7zip/Compress/CopyCoder.cpp
  ${SZ}/CPP/7zip/Compress/CopyRegister.cpp
  ${SZ}/CPP/Common/MyString.cpp ${SZ}/CPP/Common/MyVector.cpp ${SZ}/CPP/Common/MyWindows.cpp
  ${SZ}/CPP/Common/IntToString.cpp ${SZ}/CPP/Common/StringConvert.cpp
  ${SZ}/CPP/Windows/Synchronization.cpp ${SZ}/CPP/myWindows/wine_date_and_time.cpp
  ${SZ}/CPP/Windows/PropVariant.cpp ${SZ}/CPP/7zip/Common/InOutTempBuffer.cpp
  ${SZ}/CPP/Windows/FileIO.cpp ${SZ}/CPP/Windows/FileDir.cpp ${SZ}/CPP/Windows/FileFind.cpp
  ${SZ}/CPP/Windows/FileName.cpp ${SZ}/CPP/Windows/TimeUtils.cpp ${SZ}/CPP/Common/StringToInt.cpp
  ${SZ}/CPP/7zip/Common/CWrappers.cpp
  ${SZ}/CPP/Common/Wildcard.cpp ${SZ}/CPP/Common/UTFConvert.cpp
)

list(REMOVE_DUPLICATES SZ_CPP_SRC)
set(sz_users ${SZ_CPP_SRC} "${CORE}/environ/XP3ArchiveRepack.cpp" "${CMAKE_CURRENT_SOURCE_DIR}/SevenZipGuids.cpp")
set_source_files_properties(${sz_users} PROPERTIES
    INCLUDE_DIRECTORIES "${SZ}/CPP/myWindows;${SZ}/CPP/include_windows;${SZ}/CPP"
    COMPILE_DEFINITIONS "_FILE_OFFSET_BITS=64;_REENTRANT;ENV_UNIX;BREAK_HANDLER;UNICODE;_UNICODE;UNIX_USE_WIN_FILE"
    COMPILE_OPTIONS "-include;${SZ}/CPP/myWindows/StdAfx.h")
set_source_files_properties("${SZ}/C/Threads.c" PROPERTIES
    INCLUDE_DIRECTORIES "${SZ}/CPP/myWindows;${SZ}/CPP/include_windows;${SZ}/CPP"
    COMPILE_DEFINITIONS "_REENTRANT;ENV_UNIX")
target_sources(Kirikiroid2 PRIVATE ${sz_c} ${SZ_CPP_SRC} SevenZipGuids.cpp)
