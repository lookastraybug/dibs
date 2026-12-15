#!/bin/sh
# Builds "app/build/Dibs.app", or with `test` a separate copy for testing. The test copy uses the models in this folder, so build it again if the folder moves.
set -e
cd "$(dirname "$0")/.."
export GIT_TERMINAL_PROMPT=0
nice -n 19 swift build -c release --disable-keychain -j 4 --product Dibs ${SCRATCH:+--scratch-path "$SCRATCH"}

APP="app/build/Dibs.app"
[ "$1" = test ] && APP="app/build-test/Dibs Test.app"
mkdir -p "$APP/Contents/MacOS"
rm -f "$APP/Contents/MacOS/Dibs"  # Writing over a running copy would make macOS stop it.
cp "${SCRATCH:-.build}/release/Dibs" "$APP/Contents/MacOS/Dibs"
GPU="$APP/Contents/Resources/mlx-swift_Cmlx.bundle"
mkdir -p "$GPU"
rm -f "$GPU/default.metallib"
directions/native-port/gpu.sh "${SCRATCH:-.build}" "${SCRATCH:-.build}/mlx.metallib"
cp "${SCRATCH:-.build}/mlx.metallib" "$GPU/default.metallib"
# SwiftPM marks apps as made for the oldest macOS they run on, and macOS then gives them its old look.
vtool -set-build-version macos 26.0 "$(xcrun --sdk macosx --show-sdk-version)" -replace -output "$APP/Contents/MacOS/Dibs" "$APP/Contents/MacOS/Dibs" 2>/dev/null
# Sparkle, for updates, goes in Frameworks. Its XPC services are only for sandboxed apps.
SPARKLE="$APP/Contents/Frameworks/Sparkle.framework"
rm -rf "$SPARKLE"
mkdir -p "$APP/Contents/Frameworks"
ditto "${SCRATCH:-.build}/release/Sparkle.framework" "$SPARKLE"
rm -rf "$SPARKLE/Versions/B/XPCServices" "$SPARKLE/XPCServices"
otool -l "$APP/Contents/MacOS/Dibs" | grep -q '@executable_path/../Frameworks' ||
    install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/Dibs"
# Whole paths, since actool can run in a helper that started in another folder.
xcrun actool "$PWD/icon/Dibs.icon" --compile "$PWD/$APP/Contents/Resources" --app-icon Dibs --platform macosx --target-device mac \
    --minimum-deployment-target 26.0 --output-partial-info-plist "${SCRATCH:-$PWD/.build}/icon.plist" --output-format human-readable-text \
    --errors --warnings >&2
cp icon/menubar/*.png "$APP/Contents/Resources/"
cp icon/in-app/DibsMark-*-256*.png "$APP/Contents/Resources/"
cp THIRD_PARTY_NOTICES.md "$APP/Contents/Resources/"
cp app/Info.plist "$APP/Contents/Info.plist"
if [ "$1" = test ]; then
    plutil -replace CFBundleIdentifier -string com.lookastraybug.dibs.test "$APP/Contents/Info.plist"
    plutil -replace CFBundleName -string "Dibs Test" "$APP/Contents/Info.plist"
    plutil -insert ProjectFolder -string "$PWD" "$APP/Contents/Info.plist"
    plutil -insert NSDocumentsFolderUsageDescription -string "The test recordings are in the project folder." "$APP/Contents/Info.plist"
fi

# The same certificate every time keeps the permissions after a rebuild. Without one they have to be given again.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Developer ID Application/ { id = $2; exit } /Apple Development/ && !id { id = $2 } END { print id }')
# The hardened runtime is needed for notarizing, and app/release.sh passes SIGN_TIMESTAMP=--timestamp for it too.
# With the hardened runtime, the microphone has to be asked for in the entitlements.
sign() { codesign --force ${SIGN_TIMESTAMP:---timestamp=none} --options runtime --sign "${IDENTITY:--}" "$@"; }
# From the inside out: Sparkle's helpers, Sparkle, then the app.
sign "$SPARKLE/Versions/B/Autoupdate" "$SPARKLE/Versions/B/Updater.app"
sign "$SPARKLE"
sign --entitlements app/Dibs.entitlements "$APP"
echo "$APP"
