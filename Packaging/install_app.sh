#!/bin/bash
# Copyright © 2026 Magdy Matbooly
# Installs a built FCP Archiver.app into /Applications, in place of any older version.
# Same name and same bundle ID, so macOS treats it as an upgrade and your settings are kept.
# The older copy is moved to the Trash (not deleted), so you can get it back.
# Usage: bash install_app.sh "/path/to/FCP Archiver.app"
set -e
SRC="$1"
[ -d "$SRC" ] || { echo "App not found: $SRC"; exit 1; }
NAME="FCP Archiver.app"
DEST="/Applications/$NAME"
if pgrep -x ProjectArchiver >/dev/null 2>&1; then
  echo "FCP Archiver is open. Quit it first (Cmd+Q), then run this again."
  exit 2
fi
if [ -d "$DEST" ]; then
  OLDVER=$(defaults read "$DEST/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "?")
  NEWVER=$(defaults read "$SRC/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo "?")
  echo "Replacing the installed version $OLDVER with $NEWVER (the old one goes to the Trash)."
  mkdir -p "$HOME/.Trash"
  mv "$DEST" "$HOME/.Trash/ProjectArchiver-$OLDVER-$(date +%H%M%S).app"
fi
ditto "$SRC" "$DEST"
echo "Installed: $DEST"
open "$DEST"
