#!/usr/bin/env bash
set -euo pipefail
project=${1:?Expected a path to an Xcode project or workspace}
scheme=${2:?Expected a shared iOS app scheme}
output=${3:?Expected an output IPA path}

case "$project" in
    *.xcworkspace) option=-workspace; manifest=contents.xcworkspacedata ;;
    *.xcodeproj) option=-project; manifest=project.pbxproj ;;
    *) echo "Choose an .xcworkspace or .xcodeproj." >&2; exit 1 ;;
esac
if [[ ! -f "$project/$manifest" ]]; then
    echo "Missing iOS host at $project. Add the Kirikiroid2 Xcode host and its dependencies to the checkout, or select its correct path. See readme.md." >&2
    exit 1
fi

xcodebuild -version
sdk=$(xcrun --sdk iphoneos --show-sdk-version)
if (( ${sdk%%.*} < 26 )); then
    echo "The selected iPhoneOS SDK is $sdk. Choose Xcode 26 or newer for Liquid Glass." >&2
    exit 1
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
archive="$work/Kirikiroid2.xcarchive"
xcodebuild "$option" "$project" -scheme "$scheme" -configuration Release \
    -destination 'generic/platform=iOS' -sdk iphoneos -archivePath "$archive" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO archive

shopt -s nullglob
apps=("$archive"/Products/Applications/*.app)
if [[ ${#apps[@]} != 1 ]]; then
    echo "Expected one archived iOS app. Check the shared app scheme and its Archive action." >&2
    exit 1
fi
app=${apps[0]}
executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Info.plist")
platform=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleSupportedPlatforms:0' "$app/Info.plist")
[[ "$platform" == iPhoneOS && -f "$app/$executable" ]] || { echo "Invalid iPhone device app." >&2; exit 1; }
xcrun lipo -verify_arch arm64 "$app/$executable"

mkdir "$work/Payload"
ditto "$app" "$work/Payload/$(basename "$app")"
ditto -c -k --norsrc --keepParent "$work/Payload" "$work/app.ipa"
unzip -tq "$work/app.ipa"
mkdir -p "$(dirname "$output")"
mv "$work/app.ipa" "$output"
