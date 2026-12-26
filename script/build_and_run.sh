#!/usr/bin/env bash
set -euo pipefail

MODE="${1:-run}"
APP_NAME="Payday"
VERSION="1.6.0"
BUILD="12"
BUNDLE_ID="app.payday.menubar"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
case "$MODE" in
  run|--debug|--logs|--telemetry|--verify|--install|--build) ;;
  *) echo "usage: $0 [run|--debug|--logs|--telemetry|--verify|--install|--build]" >&2; exit 2 ;;
esac

if [[ "$MODE" == --debug ]]; then
    CONFIG=debug
    APP_BUNDLE="$ROOT_DIR/.build/debug-app/$APP_NAME.app"
    swift build -c debug --product "$APP_NAME"
else
    CONFIG=release
    APP_BUNDLE="$ROOT_DIR/dist/$APP_NAME.app"
    swift build -c release -debug-info-format none --disable-index-store --product "$APP_NAME"
fi
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_BINARY="$APP_CONTENTS/MacOS/$APP_NAME"
BUILD_BINARY="$(swift build -c "$CONFIG" --show-bin-path)/$APP_NAME"

if [[ ! -f Resources/Payday.icns || ! -f Resources/Payday.png || Sources/Payday/Views/PixelArt.swift -nt Resources/Payday.icns || Sources/Payday/Views/BuddyIcon.swift -nt Resources/Payday.icns || script/RenderIcon.swift -nt Resources/Payday.icns ]]; then
    swiftc -parse-as-library Sources/Payday/Views/PixelArt.swift Sources/Payday/Views/BuddyIcon.swift script/RenderIcon.swift -o .build/render-icon
    .build/render-icon .build/Payday.iconset
    cp .build/Payday.iconset/icon_512x512@2x.png Resources/Payday.png
    iconutil -c icns .build/Payday.iconset -o Resources/Payday.icns
fi
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_CONTENTS/MacOS" "$APP_CONTENTS/Resources"
install -m 755 "$BUILD_BINARY" "$APP_BINARY"
if [[ "$CONFIG" == release ]]; then
    strip -S -x "$APP_BINARY"
fi
cp Resources/Payday.icns LICENSE PRIVACY.md "$APP_CONTENTS/Resources/"
cat > "$APP_CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleIconFile</key><string>Payday.icns</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleDevelopmentRegion</key><string>zh-Hans</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$APP_BUNDLE"
codesign --verify --strict "$APP_BUNDLE"

# Bartender on macOS 27 needs a stable launch location under Applications.
INSTALLED="/Applications/$APP_NAME.app"
if [[ "$MODE" != --build ]]; then
    if [[ -e "$INSTALLED" ]]; then
        if [[ -L "$INSTALLED" || "$(plutil -extract CFBundleIdentifier raw "$INSTALLED/Contents/Info.plist")" != "$BUNDLE_ID" ]]; then
            echo "Refusing to replace an unrelated application: $INSTALLED" >&2
            exit 1
        fi
    fi
    for path in "$APP_BINARY" "$INSTALLED/Contents/MacOS/$APP_NAME"; do
        while read -r pid; do
            [[ -n "$pid" ]] || continue
            command_path="$(ps -p "$pid" -o comm= || true)"
            if [[ "$command_path" == "$path" ]]; then
                kill -TERM "$pid"
            fi
        done < <(pgrep -x "$APP_NAME" || true)
    done
    for attempt in {1..20}; do
        pgrep -x "$APP_NAME" >/dev/null || break
        sleep 0.1
    done
    if [[ "$MODE" != --debug && ( "$MODE" == --install || -d "$INSTALLED" ) ]]; then
        ditto "$APP_BUNDLE" "$INSTALLED"
        codesign --verify --strict "$INSTALLED"
        APP_BUNDLE="$INSTALLED"
        APP_BINARY="$INSTALLED/Contents/MacOS/$APP_NAME"
    fi
fi

open_app() { /usr/bin/open "$APP_BUNDLE"; }
case "$MODE" in
  --build) echo "$APP_BUNDLE" ;;
  run) open_app ;;
  --debug) lldb -- "$APP_BINARY" ;;
  --logs) open_app; /usr/bin/log stream --info --style compact --predicate "process == \"$APP_NAME\"" ;;
  --telemetry) open_app; /usr/bin/log stream --info --style compact --predicate "subsystem == \"$BUNDLE_ID\"" ;;
  --verify|--install)
    REPORT="$ROOT_DIR/.build/menu-verification.txt"
    : > "$REPORT"
    /usr/bin/open --stdout "$REPORT" "$APP_BUNDLE" --args --verify
    for n in {1..20}; do
        [[ -s "$REPORT" ]] && break
        sleep 0.25
    done
    pgrep -x "$APP_NAME" >/dev/null
    grep 'Payday menu bar button' "$REPORT"
    ;;
esac
