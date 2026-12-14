#!/bin/sh
# Builds "app/build/Speaker Lock.app". It uses the models and Python setup in this folder, so build again if the folder moves.
set -e
cd "$(dirname "$0")/.."
export GIT_TERMINAL_PROMPT=0
nice -n 19 swift build -c release --disable-keychain -j 4 --product SpeakerLock ${SCRATCH:+--scratch-path "$SCRATCH"}

APP="app/build/Speaker Lock.app"
mkdir -p "$APP/Contents/MacOS"
rm -f "$APP/Contents/MacOS/SpeakerLock"  # Writing over a running copy would make macOS stop it.
cp "${SCRATCH:-.build}/release/SpeakerLock" "$APP/Contents/MacOS/SpeakerLock"
cp app/Info.plist "$APP/Contents/Info.plist"
plutil -replace ProjectFolder -string "$PWD" "$APP/Contents/Info.plist"

# A real certificate keeps the permissions after a rebuild. Without one they have to be given again.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2; exit }')
codesign --force --sign "${IDENTITY:--}" "$APP"
echo "$APP"
