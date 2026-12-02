#!/bin/bash
# Copyright © 2026 Magdy Matbooly
# Builds the app WITH the Final Cut panel from the ready Xcode project, then copies it to /Applications.
# Run it yourself in Terminal:   bash build_with_panel.sh
# Not tested on macOS. If the build fails, send me the last 30 lines it prints.
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR"
if ! xcodebuild -version >/dev/null 2>&1; then
  XCODE_APP=""
  for c in /Applications/Xcode.app /Applications/Xcode*.app; do
    if [ -d "$c" ]; then XCODE_APP="$c"; break; fi
  done
  if [ -n "$XCODE_APP" ]; then
    echo "xcodebuild needs full Xcode. Xcode is installed at $XCODE_APP but the Command Line Tools are selected. Run:"
    echo "  sudo xcode-select -s $XCODE_APP   (only if needed)"
  else
    echo "xcodebuild needs full Xcode, which was not found. Install Xcode, open it once, then run this script again."
    echo "The app alone can usually be built without Xcode:  bash build.sh --install"
  fi
  exit 1
fi
if [ ! -d "/Library/Developer/SDKs/WorkflowExtensionSDK.sdk" ]; then
  echo "Apple's Workflow Extension SDK is not at /Library/Developer/SDKs/WorkflowExtensionSDK.sdk."
  echo "The panel needs it (Extension/SETUP.txt, Part A, step 2). Install it, then run this script again."
  echo "To see where it landed, paste:  find /Library /Applications -maxdepth 8 -name 'ProExtensionHost.framework' 2>/dev/null"
  echo "The app alone does not need it:  bash build.sh --install"
  exit 1
fi
BUILD="$DIR/.build-xcode"
echo "Building (this takes a few minutes the first time)..."
xcodebuild -project ProjectArchiver.xcodeproj -scheme ProjectArchiver -configuration Release \
  -derivedDataPath "$BUILD" build 2>&1 | tail -n 40
APP="$BUILD/Build/Products/Release/ProjectArchiver.app"
[ -d "$APP" ] || { echo "Build did not produce the app. See the lines above."; exit 1; }
if [ -d "$APP/Contents/PlugIns/ProjectArchiverPanel.appex" ]; then echo "The Final Cut panel is inside the app."; else echo "Warning: the panel is not inside the app."; fi
echo
echo "Copy to /Applications? An older FCP Archiver there is replaced (it goes to the Trash) and your settings are kept. (y/n)"
read -r ans
if [ "$ans" = "y" ]; then
  bash "$DIR/Packaging/install_app.sh" "$APP"
  echo "Next: on first launch press \"Add the extension\". Then restart Final Cut."
else
  echo "Not copied. The app is at: $APP"
fi
