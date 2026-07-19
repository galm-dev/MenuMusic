#!/bin/zsh
set -euo pipefail

CONFIGURATION="${1:-debug}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/MenuMusic.app"
SIGNING_REQUIREMENT='=designated => identifier "dev.marcusmartins.MenuMusic.MVP"'
EXTRA_ARGS=()
if [[ "${UI_TEST_HOST:-0}" == "1" ]]; then
  EXTRA_ARGS=(-Xswiftc -DUI_TEST_HOST)
fi

cd "$ROOT"
swift build -c "$CONFIGURATION" "${EXTRA_ARGS[@]}"
BIN_DIR="$(swift build -c "$CONFIGURATION" "${EXTRA_ARGS[@]}" --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/MenuMusic" "$APP/Contents/MacOS/MenuMusic"
cp "$ROOT/SupportingFiles/Info.plist" "$APP/Contents/Info.plist"
for LOCALIZATION in "$ROOT"/SupportingFiles/*.lproj; do
  ditto "$LOCALIZATION" "$APP/Contents/Resources/$(basename "$LOCALIZATION")"
done

codesign --force --deep --sign - \
  --requirements "$SIGNING_REQUIREMENT" \
  --entitlements "$ROOT/SupportingFiles/MenuMusic.entitlements" \
  "$APP"

echo "$APP"
