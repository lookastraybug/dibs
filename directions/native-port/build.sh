#!/bin/sh
# Builds dicow-native and prints where it is.
set -e
cd "$(dirname "$0")"
export GIT_TERMINAL_PROMPT=0
BUILD=${SCRATCH:-.build}
nice -n 19 swift build -c release --disable-keychain -j 4 --product dicow-native --scratch-path "$BUILD" >&2
./gpu.sh "$BUILD" "$BUILD/release/mlx.metallib"
echo "$BUILD/release/dicow-native"
