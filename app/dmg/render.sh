#!/bin/sh
# Turns background.html into background.tiff, the disk image window's picture at 1x and 2x. Needs Google Chrome.
set -e
cd "$(dirname "$0")"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
for scale in 1 2; do
    "$CHROME" --headless=new --disable-gpu --hide-scrollbars --force-device-scale-factor=$scale --window-size=640,400 \
        --screenshot="$TMP/$scale.png" "file://$PWD/background.html" >/dev/null 2>&1
done
# 72 and 144 dpi, so Finder shows both at 640 by 400 points and picks the sharp one on a Retina screen.
sips -s format tiff -s formatOptions lzw -s dpiWidth 72 -s dpiHeight 72 "$TMP/1.png" --out "$TMP/1.tiff" >/dev/null
sips -s format tiff -s formatOptions lzw -s dpiWidth 144 -s dpiHeight 144 "$TMP/2.png" --out "$TMP/2.tiff" >/dev/null
tiffutil -cat "$TMP/1.tiff" "$TMP/2.tiff" -out background.tiff 2>/dev/null
echo background.tiff
