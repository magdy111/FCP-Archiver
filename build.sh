#!/bin/bash
# Copyright © 2026 Magdy Matbooly
# Builds "FCP Archiver.app" and a DMG with a drag-to-Applications shortcut.
# Nothing here needs administrator rights, and nothing here changes macOS security settings.
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
NAME="FCP Archiver"
BUILD="$DIR/build"
APP="$BUILD/$NAME.app"
DMG="${DMG_OUT:-$HOME/Desktop/FCP-Archiver.dmg}"

echo "== 1/7 Checking for Swift"
if ! command -v swift >/dev/null 2>&1; then
  echo ""
  echo "Swift was not found."
  echo "Open Xcode once, let it finish installing, accept the licence, then run this script again."
  echo "Details are in the README, section 'If something goes wrong'."
  exit 1
fi
swift --version

echo "== 2/7 Compiling (the first build takes a minute or two)"
cd "$DIR"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/ProjectArchiver"

echo "== 3/7 Assembling the app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ProjectArchiver"
cp "$DIR/Packaging/Info.plist" "$APP/Contents/Info.plist"
cp "$DIR/Resources/archive.sh" "$APP/Contents/Resources/archive.sh"
cp "$DIR/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$DIR/Resources/AppIconLight.png" "$APP/Contents/Resources/AppIconLight.png"
cp "$DIR/Resources/AppIconDark.png" "$APP/Contents/Resources/AppIconDark.png"
cp "$DIR/Resources/PlaypenSansArabic.ttf" "$APP/Contents/Resources/PlaypenSansArabic.ttf"
cp "$DIR/Resources/OFL-PlaypenSansArabic.txt" "$APP/Contents/Resources/OFL-PlaypenSansArabic.txt"
printf 'APPL????' > "$APP/Contents/PkgInfo"
chmod +x "$APP/Contents/MacOS/ProjectArchiver"
chmod +x "$APP/Contents/Resources/archive.sh"

echo "== 4/7 Signing locally (ad-hoc, no Apple account needed)"
codesign --force --deep --sign - "$APP"
codesign --verify --deep --strict "$APP"

echo "== 5/7 Building the DMG"
STAGE="$BUILD/dmg"
rm -rf "$STAGE"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
if [ -f "$DIR/README.md" ]; then cp "$DIR/README.md" "$STAGE/Read me first.md"; fi
cp "$DIR/STEPS.txt" "$STAGE/Steps.txt"
rm -f "$DMG"
hdiutil create -volname "$NAME" -srcfolder "$STAGE" -ov -format UDZO "$DMG"

echo "== 6/7 Finished"
ls -lh "$DMG"
open -R "$DMG"

if [ "${1:-}" = "--install" ]; then
  echo "== 7/7 Copying the app to Applications and opening it"
  bash "$DIR/Packaging/install_app.sh" "$APP"
fi
