#!/bin/sh
# Tries the whole app with recordings: shortcut, speech, and typing into a window of its own. Takes the keyboard for a minute.
#   app/rehearse.sh enroll.m4a clip.m4a [clip.m4a ...]      (full paths)
set -e
cd "$(dirname "$0")/.."
app/build.sh test >&2
ENROLL=$1; shift
CLIPS=$(IFS=,; echo "$*")
OUT=$(mktemp)
trap 'rm -rf recordings/app-check "$OUT"' EXIT
# Opened like a person would, so it has the app's own permissions.
open -n -W --stdout "$OUT" "app/build-test/Speaker Lock Test.app" --args -folder recordings/app-check -enroll "$ENROLL" -rehearse "$CLIPS" -keepsAudio NO
cat "$OUT"
