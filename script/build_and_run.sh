#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="Nami"
BUNDLE_ID="dev.nami.browser"
MIN_SYSTEM_VERSION="14.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
VERSION="0.1.0"
if [[ "$MODE" == "--dmg" ]]; then
  mkdir -p "$DIST_DIR"
  STAGE="$(mktemp -d "$DIST_DIR/package.XXXXXXXX")"
  trap 'rm -rf "$STAGE"' EXIT
  APP_BUNDLE="$STAGE/$APP_NAME.app"
  FLAGS=( -c release --arch arm64 --arch x86_64 )
else
  APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
  FLAGS=( -c release )
fi
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_BINARY="$APP_MACOS/$APP_NAME"
INFO_PLIST="$APP_CONTENTS/Info.plist"

if [[ "$MODE" != "--dmg" ]]; then
  pkill -f "^$APP_BINARY$" >/dev/null 2>&1 || true
fi

cd "$ROOT_DIR"
swift build "${FLAGS[@]}"
BUILD_BINARY="$(swift build "${FLAGS[@]}" --show-bin-path)/$APP_NAME"

mkdir -p "$APP_CONTENTS/Resources"
cp Assets/Surf.png Assets/Nami.icns "$APP_CONTENTS/Resources/"
mkdir -p "$APP_MACOS"
cp "$BUILD_BINARY" "$APP_BINARY"
chmod +x "$APP_BINARY"

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>CFBundleIconFile</key><string>Nami.icns</string>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP_BUNDLE"
open_app() {
  /usr/bin/open -n "$APP_BUNDLE"
}

case "$MODE" in
  --dmg)
    ARCHS="$(lipo -archs "$APP_BINARY")"
    [[ " $ARCHS " == *" arm64 "* && " $ARCHS " == *" x86_64 "* ]]
    codesign --verify --deep --strict "$APP_BUNDLE"
    ln -s /Applications "$STAGE/Applications"
    cd "$DIST_DIR"
    IMAGE="Nami-$VERSION-universal.dmg"
    hdiutil create -ov -volname "Nami $VERSION" -fs HFS+ -format UDZO -srcfolder "$STAGE" "$IMAGE"
    hdiutil verify "$IMAGE"
    shasum -a 256 "$IMAGE" | tee "$IMAGE.sha256"
    ;;
  run)
    open_app
    ;;
  --debug|debug)
    lldb -- "$APP_BINARY"
    ;;
  --logs|logs)
    open_app
    /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\""
    ;;
  --telemetry|telemetry)
    open_app
    /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\""
    ;;
  --verify|verify)
    open_app
    sleep 1
    pgrep -x "$APP_NAME" >/dev/null
    ;;
  *)
    echo "usage: $0 [run|--dmg|--debug|--logs|--telemetry|--verify]" >&2
    exit 2
    ;;
esac
