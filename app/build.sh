#!/bin/sh
# Builds "app/build/Speaker Lock.app", or with `test` a separate copy for testing. It uses the models in this folder, so build again if the folder moves.
set -e
cd "$(dirname "$0")/.."
export GIT_TERMINAL_PROMPT=0
nice -n 19 swift build -c release --disable-keychain -j 4 --product SpeakerLock ${SCRATCH:+--scratch-path "$SCRATCH"}

APP="app/build/Speaker Lock.app"
[ "$1" = test ] && APP="app/build-test/Speaker Lock Test.app"
mkdir -p "$APP/Contents/MacOS"
rm -f "$APP/Contents/MacOS/SpeakerLock"  # Writing over a running copy would make macOS stop it.
cp "${SCRATCH:-.build}/release/SpeakerLock" "$APP/Contents/MacOS/SpeakerLock"
GPU="$APP/Contents/Resources/mlx-swift_Cmlx.bundle"
mkdir -p "$GPU"
rm -f "$GPU/default.metallib"
directions/native-port/gpu.sh "${SCRATCH:-.build}" "${SCRATCH:-.build}/mlx.metallib"
cp "${SCRATCH:-.build}/mlx.metallib" "$GPU/default.metallib"
cp app/Info.plist "$APP/Contents/Info.plist"
if [ "$1" = test ]; then
    plutil -replace CFBundleIdentifier -string com.lookastraybug.speaker-lock.test "$APP/Contents/Info.plist"
    plutil -replace CFBundleName -string "Speaker Lock Test" "$APP/Contents/Info.plist"
fi
plutil -replace ProjectFolder -string "$PWD" "$APP/Contents/Info.plist"

# A real certificate keeps the permissions after a rebuild. Without one they have to be given again.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')
codesign --force --sign "${IDENTITY:--}" "$APP"
echo "$APP"
