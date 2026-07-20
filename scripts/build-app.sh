#!/bin/zsh
set -euo pipefail

CONFIGURATION="${1:-debug}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/dist/MenuMusic.app"
SIGNING_REQUIREMENT='=designated => identifier "dev.marcusmartins.MenuMusic.App"'
SIGNING_IDENTITY="${MENUMUSIC_CODESIGN_IDENTITY:--}"
EXTRA_ARGS=()
if [[ "${UI_TEST_HOST:-0}" == "1" ]]; then
  EXTRA_ARGS=(-Xswiftc -DUI_TEST_HOST)
fi

cd "$ROOT"
swift build -c "$CONFIGURATION" "${EXTRA_ARGS[@]}"
BIN_DIR="$(swift build -c "$CONFIGURATION" "${EXTRA_ARGS[@]}" --show-bin-path)"

mkdir -p "$ROOT/dist"
touch "$ROOT/dist/.metadata_never_index"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/MenuMusic" "$APP/Contents/MacOS/MenuMusic"
cp "$ROOT/SupportingFiles/Info.plist" "$APP/Contents/Info.plist"
for LOCALIZATION in "$ROOT"/SupportingFiles/*.lproj; do
  ditto "$LOCALIZATION" "$APP/Contents/Resources/$(basename "$LOCALIZATION")"
done

APP_INTENTS_METADATA="$ROOT/SupportingFiles/Metadata.appintents"
plutil -p "$APP_INTENTS_METADATA/extract.actionsdata" >/dev/null
plutil -p "$APP_INTENTS_METADATA/version.json" >/dev/null
for INTENT_TYPE in \
  PlayPauseSpotifyIntent \
  NextSpotifyTrackIntent \
  PreviousSpotifyTrackIntent \
  SetSpotifyVolumeIntent \
  OpenMenuMusicPlayerIntent \
  OpenMenuMusicMiniPlayerIntent \
  CopyCurrentSpotifyTrackIntent \
  StartMenuMusicQuietModeIntent \
  EndMenuMusicQuietModeIntent; do
  grep -Fq "\"$INTENT_TYPE\"" "$APP_INTENTS_METADATA/extract.actionsdata"
  grep -aFq "$INTENT_TYPE" "$BIN_DIR/MenuMusic"
done
ditto "$APP_INTENTS_METADATA" "$APP/Contents/Resources/Metadata.appintents"

codesign --force --deep --sign "$SIGNING_IDENTITY" \
  --requirements "$SIGNING_REQUIREMENT" \
  --entitlements "$ROOT/SupportingFiles/MenuMusic.entitlements" \
  "$APP"

echo "$APP"
