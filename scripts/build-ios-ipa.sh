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
    echo "Missing iOS host at $project. Run scripts/ios/prepare.sh to generate the host, or select an existing project. See readme.md." >&2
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
products="$work/device-products"
xcodebuild -quiet "$option" "$project" -scheme "$scheme" -configuration Release \
    -destination 'generic/platform=iOS' -sdk iphoneos -derivedDataPath "$work/DerivedData" \
    CONFIGURATION_BUILD_DIR="$products" CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build

shopt -s nullglob
apps=("$products"/*.app)
if [[ ${#apps[@]} != 1 ]]; then
    echo "Expected one device app in the Release products. Check the shared app scheme." >&2
    exit 1
fi
app=${apps[0]}
executable=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$app/Info.plist")
platform=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleSupportedPlatforms:0' "$app/Info.plist")
[[ "$platform" == iPhoneOS && -f "$app/$executable" ]] || { echo "Invalid iPhone device app." >&2; exit 1; }
xcrun lipo -verify_arch arm64 "$app/$executable"
if [[ "$project" == *build/ios/Kirikiroid2.xcodeproj ]]; then
    for asset in res/ui/MainFileSelector.csb res/locale/en_us.xml res/DroidSansFallback.ttf; do
        [[ -s "$app/$asset" ]] || { echo "Missing game resource: $asset" >&2; exit 1; }
    done
fi

mkdir "$work/Payload"
ditto "$app" "$work/Payload/$(basename "$app")"
ditto -c -k --norsrc --keepParent "$work/Payload" "$work/app.ipa"
unzip -tq "$work/app.ipa"
mkdir -p "$(dirname "$output")"
mv "$work/app.ipa" "$output"
