#!/bin/bash
# Builds LogSheet.app into ./build.
# Needs macOS 14 or later with Xcode or the Command Line Tools (Swift 5.9 or later).

set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --product LogSheet
BIN_DIR="$(swift build -c release --show-bin-path)"

APP="build/LogSheet.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/LogSheet" "$APP/Contents/MacOS/LogSheet"
cp Resources/Info.plist "$APP/Contents/Info.plist"
iconutil -c icns Resources/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

echo
echo "Built $APP"
echo "Drag it to Applications, or run: open $APP"
