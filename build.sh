#!/bin/zsh
# Compile l'app (Apple Silicon + Intel) dans <dossier>/TrackpadPlus.app ; build/ par défaut.
set -e
cd "${0:A:h}"
archs=(--arch arm64 --arch x86_64)
swift build -c release $archs
bin=$(swift build -c release $archs --show-bin-path)
app="${1:-build}/TrackpadPlus.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/TrackpadPlus" "$app/Contents/MacOS/"
strip -S "$app/Contents/MacOS/TrackpadPlus"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
codesign --force --sign - "$app"
echo "OK : $app"
