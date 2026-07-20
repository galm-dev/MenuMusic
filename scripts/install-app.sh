#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
INSTALL_DIR="${MENUMUSIC_INSTALL_DIR:-$HOME/Applications}"
APP="$INSTALL_DIR/MenuMusic.app"
EXECUTABLE="$APP/Contents/MacOS/MenuMusic"

"$ROOT/scripts/build-app.sh" release

if [[ -x "$EXECUTABLE" ]]; then
  pkill -f "$EXECUTABLE" 2>/dev/null || true
  for _ in {1..50}; do
    pgrep -f "$EXECUTABLE" >/dev/null || break
    sleep 0.1
  done
  if pgrep -f "$EXECUTABLE" >/dev/null; then
    echo "MenuMusic did not stop; installation aborted." >&2
    exit 1
  fi
fi

mkdir -p "$INSTALL_DIR"
rm -rf "$APP"
ditto "$ROOT/dist/MenuMusic.app" "$APP"
codesign --verify --deep --strict "$APP"
LSREGISTER="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
if [[ -x "$LSREGISTER" ]]; then
  "$LSREGISTER" -u "$ROOT/dist/MenuMusic.app" >/dev/null 2>&1 || true
  "$LSREGISTER" -f "$APP"
fi
open -na "$APP"

echo "$APP"
