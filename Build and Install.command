#!/bin/bash
# Copyright © 2026 Magdy Matbooly
# Double-click this file. It builds FCP Archiver with the Final Cut panel, asks before copying
# anything, installs it over the old version in /Applications, and registers the panel.
# Nothing is copied or changed until you answer y. Your original projects are never touched.
# Not tested on macOS. If something fails, send me the last 30 lines of this window.
DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DIR" || exit 1
LOG="$DIR/build-log.txt"
say() { echo; echo "==> $*"; }
ask() { local a; printf '%s (y/n) ' "$1"; read -r a; [ "$a" = "y" ]; }
finish() { echo; echo "Press Return to close this window."; read -r _; exit "${1:-0}"; }

say "Step 1 of 4: checking Xcode"
XCODE_APP=""
for c in /Applications/Xcode.app /Applications/Xcode*.app; do
  if [ -d "$c" ]; then XCODE_APP="$c"; break; fi
done
if ! xcodebuild -version >/dev/null 2>&1; then
  if [ -n "$XCODE_APP" ]; then
    echo "Xcode is installed at $XCODE_APP but the smaller Command Line Tools are selected."
    echo "Run this line in Terminal, then double-click this file again:"
    echo "  sudo xcode-select -s $XCODE_APP"
    finish 1
  fi
  echo "Full Xcode was not found, only the Command Line Tools."
  echo "The Final Cut panel needs Xcode, but the app itself can usually be built without it."
  if ask "Build the app alone now (no Final Cut panel)?"; then
    bash "$DIR/build.sh" --install
    finish $?
  fi
  echo "To get the panel too: install Xcode from the App Store, open it once, then double-click this file again."
  finish 1
fi
echo "Found: $(xcodebuild -version 2>/dev/null | head -n 1)"

# The panel needs Apple's free Workflow Extension SDK: it provides the static library with the
# entry symbol _ProExtensionMain, at /Library/Developer/SDKs/WorkflowExtensionSDK.sdk.
if [ ! -d "/Library/Developer/SDKs/WorkflowExtensionSDK.sdk" ]; then
  echo "Note: Apple's Workflow Extension SDK is not at /Library/Developer/SDKs/WorkflowExtensionSDK.sdk."
  echo "The Final Cut panel needs it (Extension/SETUP.txt, Part A, step 2). The app itself does not."
  if ask "Build and install the app alone, without the Final Cut panel?"; then
    bash "$DIR/build.sh" --install
    finish $?
  fi
  echo "Install the Workflow Extension SDK, then double-click this file again to build the panel too."
  echo "To see where it landed, paste:  find /Library /Applications -maxdepth 8 -name 'ProExtensionHost.framework' 2>/dev/null"
  finish 1
fi
echo "Workflow Extension SDK: found"

say "Step 2 of 4: building (a few minutes the first time; nothing is copied yet)"
BUILD="$DIR/.build-xcode"
if xcodebuild -project ProjectArchiver.xcodeproj -scheme ProjectArchiver -configuration Release \
     -derivedDataPath "$BUILD" build > "$LOG" 2>&1; then
  echo "Build finished."
else
  echo "The build failed. The last lines:"; echo; tail -n 30 "$LOG"
  echo; echo "Full log: $LOG"
  if grep -q "ProjectArchiverPanel" "$LOG"; then
    echo
    echo "The failing part is the Final Cut panel. The app itself can be built without it."
  else
    echo
    echo "The app alone can also be built a different way (without the Xcode project)."
  fi
  if ask "Build and install the app alone, without the Final Cut panel?"; then
    bash "$DIR/build.sh" --install
    finish $?
  fi
  finish 1
fi
APP="$BUILD/Build/Products/Release/ProjectArchiver.app"
if [ ! -d "$APP" ]; then echo "The build did not produce the app. See $LOG"; finish 1; fi
if [ -d "$APP/Contents/PlugIns/ProjectArchiverPanel.appex" ]; then
  echo "The Final Cut panel is inside the app."
else
  echo "Note: the panel is not inside the app, so the panel step is skipped."
fi

say "Step 3 of 4: install into /Applications"
if [ -d "/Applications/FCP Archiver.app" ]; then
  OLD=$(defaults read "/Applications/FCP Archiver.app/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "?")
  echo "FCP Archiver $OLD is installed. The new one replaces it. The old copy goes to the Trash and your settings stay."
else
  echo "FCP Archiver is not installed yet. The new one will be copied to /Applications."
fi
if ! ask "Copy the new version to /Applications now?"; then
  echo "Nothing was copied. The built app is at: $APP"
  finish 0
fi
while pgrep -x ProjectArchiver >/dev/null 2>&1; do
  echo "FCP Archiver is open. Quit it (Cmd+Q), then press Return."
  read -r _
done
if ! bash "$DIR/Packaging/install_app.sh" "$APP"; then
  echo "The install did not finish. See the message above."
  finish 1
fi

say "Step 4 of 4: register the Final Cut panel"
if [ -d "/Applications/FCP Archiver.app/Contents/PlugIns/ProjectArchiverPanel.appex" ]; then
  if ask "Register the panel so Final Cut can show it?"; then
    pluginkit -a "/Applications/FCP Archiver.app/Contents/PlugIns/ProjectArchiverPanel.appex"
    pluginkit -e use -i local.projectarchiver.panel
    if pluginkit -m -i local.projectarchiver.panel 2>/dev/null | grep -q local.projectarchiver.panel; then
      echo "Panel registered. Restart Final Cut Pro, then open Window > Extensions."
    else
      echo "Could not confirm the panel. Open FCP Archiver > Settings and press \"Add it again\"."
    fi
  else
    echo "Skipped. You can do it later from the app (first-launch step or Settings)."
  fi
else
  echo "No panel in the installed app. Skipped."
fi
echo
echo "Done. FCP Archiver is in /Applications."
finish 0
