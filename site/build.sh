#!/bin/sh
# Copies only the files the live site needs into site/dist/. Lab files never go in.
# Usage: ./build.sh [one|scroll]   which page becomes index.html (default: one, the locked one-screen page)
set -e
cd "$(dirname "$0")"
home="${1:-one}"
rm -rf dist && mkdir -p dist
cp -R fonts img dist/
cp privacy.html credits.html style.css glass.js dist/
if [ "$home" = scroll ]; then
  cp index.html home.css home.js scene.css scene.js dist/
else
  cp one.html dist/index.html
  # lab.js and lab.css are the one-screen page's engine and layout, despite their names
  cp lab.js lab.css scenes.css words2d.js scene-ink.js dist/
fi
# never shipped: lab.html, tuner.js, scene-soft.js, scene-sticker.js, scene-voices.js, scene-close.js
echo "dist/ ready with the $home page as index.html"
