#!/bin/bash
# Builds TimeZone.app from the SwiftPM executable.
#
#   ./Scripts/build-app.sh              build only (this Mac's architecture)
#   ./Scripts/build-app.sh --run        build, then relaunch the app
#   ./Scripts/build-app.sh --universal  build arm64 + x86_64, for sharing with someone
#                                       whose Mac may be Intel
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

RUN=0
UNIVERSAL=0
for arg in "$@"; do
    case "$arg" in
        --run) RUN=1 ;;
        --universal) UNIVERSAL=1 ;;
        -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "unknown option: $arg (try --help)" >&2; exit 2 ;;
    esac
done

ARCH_ARGS=()
LABEL="$CONFIG"
if [[ $UNIVERSAL -eq 1 ]]; then
    ARCH_ARGS=(--arch arm64 --arch x86_64)
    LABEL="$CONFIG, universal"
fi

# macOS ships bash 3.2, where "${ARR[@]}" on an empty array trips `set -u`; the
# ${ARR[@]+...} guard below is what makes an empty ARCH_ARGS safe.
echo "==> Building ($LABEL)"
swift build -c "$CONFIG" ${ARCH_ARGS[@]+"${ARCH_ARGS[@]}"}
BIN_PATH="$(swift build -c "$CONFIG" ${ARCH_ARGS[@]+"${ARCH_ARGS[@]}"} --show-bin-path)/$BINARY"

echo "==> Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_PATH" "$APP/Contents/MacOS/$BINARY"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Ad-hoc signature: fine on the machine that built it, but Gatekeeper rejects it once the
# bundle has been downloaded or AirDropped (`spctl -a` says "rejected"). Distributing
# without that friction needs a paid Developer ID plus notarisation.
echo "==> Signing (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP" >/dev/null 2>&1

codesign --verify --verbose=1 "$APP" 2>&1 | sed 's/^/    /'
echo "==> Built $APP ($(lipo -archs "$APP/Contents/MacOS/$BINARY"))"

if [[ $RUN -eq 1 ]]; then
    echo "==> Relaunching"
    # Match on the full binary path so we don't kill this script or an unrelated process.
    pkill -f "$APP/Contents/MacOS/$BINARY" 2>/dev/null || true
    sleep 0.5
    open "$APP"
    echo "==> Running — look for the globe in your menu bar"
fi
