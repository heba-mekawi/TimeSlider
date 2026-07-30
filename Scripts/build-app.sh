#!/bin/bash
# Builds TimeZone.app from the SwiftPM executable.
#
#   ./Scripts/build-app.sh          build only
#   ./Scripts/build-app.sh --run    build, then relaunch the app
#
# SwiftPM produces a bare executable; a menu bar app needs a real bundle so macOS reads
# LSUIElement (no Dock icon) and registers the status item. So we assemble one by hand.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP_NAME="TimeZone"
BINARY="TimeZoneWidget"
CONFIG="release"
APP="dist/${APP_NAME}.app"

echo "==> Building ($CONFIG)"
swift build -c "$CONFIG"
BIN_PATH="$(swift build -c "$CONFIG" --show-bin-path)/$BINARY"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_PATH" "$APP/Contents/MacOS/$BINARY"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Ad-hoc signature: enough for local use and for SMAppService to have something stable
# to identify. A Developer ID would be needed to distribute this to anyone else.
echo "==> Signing (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP" >/dev/null 2>&1

codesign --verify --verbose=1 "$APP" 2>&1 | sed 's/^/    /'
echo "==> Built $APP"

if [[ "${1:-}" == "--run" ]]; then
    echo "==> Relaunching"
    # Match on the bundle id so we don't kill this script or an unrelated process.
    pkill -f "$APP/Contents/MacOS/$BINARY" 2>/dev/null || true
    sleep 0.5
    open "$APP"
    echo "==> Running — look for the globe in your menu bar"
fi
