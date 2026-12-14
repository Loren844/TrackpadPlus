#!/bin/zsh
# Crée l'installeur dist/TrackpadPlus.dmg
set -e
cd "${0:A:h}"
./build.sh dist
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
cp -R dist/TrackpadPlus.app "$stage/"
ln -s /Applications "$stage/Applications"
hdiutil create -volname TrackpadPlus -srcfolder "$stage" -format UDZO -ov dist/TrackpadPlus.dmg
echo "OK : dist/TrackpadPlus.dmg"
