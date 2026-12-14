#!/bin/sh
# Compiles MLX's GPU code, which SwiftPM cannot do. Does nothing if it is there already.
#   gpu.sh <swift build folder> <output.metallib>
set -e
[ -f "$2" ] && exit 0
GPU="$1/checkouts/mlx-swift/Source/Cmlx/mlx-generated/metal"
AIR=$(mktemp -d)
trap 'rm -rf "$AIR"' EXIT
find "$GPU" -name '*.metal' | while read -r file; do
    nice -n 19 xcrun metal -w -Wno-c++17-extensions -fno-fast-math -std=metal3.2 -mmacosx-version-min=15.0 -I "$GPU" -c "$file" -o "$AIR/$(basename "$file" .metal).air"
done
xcrun metallib "$AIR"/*.air -o "$2"
