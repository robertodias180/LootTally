#!/bin/sh
# Builds dist/LootTally-<version>.zip: unzip it into the game's _forever_/Interface/AddOns.
set -e
cd "$(dirname "$0")"
version=$(sed -n 's/^## Version: //p' LootTally/LootTally.toc)
mkdir -p dist
rm -f "dist/LootTally-$version.zip"
zip -qr "dist/LootTally-$version.zip" LootTally -x '*.DS_Store'
echo "dist/LootTally-$version.zip"
