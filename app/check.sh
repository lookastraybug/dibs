#!/bin/sh
# Runs recordings through the built app, without the microphone or typing. My real voice file is left alone.
#   app/check.sh enroll.m4a clip.m4a [clip.m4a ...]
set -e
cd "$(dirname "$0")/.."
ENROLL=$1; shift
CLIPS=$(IFS=,; echo "$*")
trap 'rm -rf recordings/app-check' EXIT
"app/build/Speaker Lock.app/Contents/MacOS/SpeakerLock" -folder recordings/app-check -enroll "$ENROLL" -check "$CLIPS" -keepsAudio NO
