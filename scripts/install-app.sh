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
open -na "$APP"

echo "$APP"
