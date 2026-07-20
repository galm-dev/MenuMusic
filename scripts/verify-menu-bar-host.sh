#!/bin/zsh
set -euo pipefail

APP="${1:-$HOME/Applications/MenuMusic.app}"
INFO="$APP/Contents/Info.plist"
if [[ ! -f "$INFO" ]]; then
    echo "Missing installed app: $APP" >&2
    exit 2
fi

BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw -o - "$INFO")"
TRACE="$(mktemp -t menumusic-status-item).log"
STREAM_PID=""

cleanup() {
    if [[ -n "$STREAM_PID" ]]; then
        kill "$STREAM_PID" 2>/dev/null || true
        wait "$STREAM_PID" 2>/dev/null || true
    fi
    rm -f "$TRACE"
}
trap cleanup EXIT

/usr/bin/log stream --info --debug --style compact \
    --predicate 'process == "ControlCenter" AND subsystem == "com.apple.controlcenter" AND category == "appStatusItems"' \
    >"$TRACE" 2>&1 &
STREAM_PID=$!
sleep 1

pkill -x MenuMusic 2>/dev/null || true
for _ in {1..30}; do
    pgrep -x MenuMusic >/dev/null 2>&1 || break
    sleep 0.1
done
open -n "$APP"
sleep 3

kill "$STREAM_PID" 2>/dev/null || true
wait "$STREAM_PID" 2>/dev/null || true
STREAM_PID=""

if grep -F "Moving host to blocked list; (bid:$BUNDLE_ID-" "$TRACE" >/dev/null; then
    echo "FAIL: Control Center blocked $BUNDLE_ID"
    cat "$TRACE"
    exit 1
fi

if ! grep -F "Starting to track host; (bid:$BUNDLE_ID-" "$TRACE" >/dev/null; then
    echo "INCONCLUSIVE: Control Center did not report a tracked host for $BUNDLE_ID" >&2
    exit 2
fi

echo "PASS: Control Center is tracking $BUNDLE_ID without blocking it"
