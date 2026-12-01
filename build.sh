#!/bin/sh
# Builds build/FireRemote.app. No Xcode needed, only the command line tools.
set -e
cd "$(dirname "$0")"

swift build -c release

app=build/FireRemote.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp .build/release/FireRemote "$app/Contents/MacOS/"
cp Info.plist "$app/Contents/"
codesign --force --sign - "$app"

echo "Built $app"
