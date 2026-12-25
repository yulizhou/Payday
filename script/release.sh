#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
./script/build_and_run.sh --build
STAGING="$(mktemp -d "$ROOT/.build/release.XXXXXXXX")"
trap 'rm -rf "$STAGING"' EXIT

cd dist
APP=Payday.app
VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
ARCH="$(lipo -archs "$APP/Contents/MacOS/Payday" | tr ' ' '-')"
ARCHIVE="Payday-$VERSION-macOS-$ARCH.zip"

# Build a new archive from known files only. Never update an old ZIP in place.
FILES=(
    "$APP/Contents/Info.plist"
    "$APP/Contents/MacOS/Payday"
    "$APP/Contents/Resources/Payday.icns"
    "$APP/Contents/Resources/LICENSE"
    "$APP/Contents/Resources/PRIVACY.md"
    "$APP/Contents/_CodeSignature/CodeResources"
)
for file in "${FILES[@]}"; do
    [[ -f "$file" && ! -L "$file" ]] || { echo "Unexpected bundle layout: $file" >&2; exit 1; }
    if LC_ALL=C grep -aFq -e "$ROOT/" -e "$HOME/" -e '/Users/' -e '/private/var/folders/' -e '/Volumes/' "$file"; then
        echo "Found a local path in $file. Archive creation stopped." >&2
        exit 1
    elif [[ $? != 1 ]]; then
        exit 1
    fi
done
/usr/bin/zip -Xq "$STAGING/$ARCHIVE" "${FILES[@]}"
/usr/bin/unzip -q "$STAGING/$ARCHIVE" -d "$STAGING"
codesign --verify --strict "$STAGING/$APP"
cmp "$APP/Contents/MacOS/Payday" "$STAGING/$APP/Contents/MacOS/Payday"
mv -f "$STAGING/$ARCHIVE" "$ARCHIVE"
shasum -a 256 "$ARCHIVE" > "$ARCHIVE.sha256"
shasum -a 256 -c "$ARCHIVE.sha256"
# Stable filenames for GitHub's releases/latest/download links.
ASSET="Payday-macOS-$ARCH.zip"
mkdir -p latest
cp "$ARCHIVE" "latest/$ASSET"
(
    cd latest
    shasum -a 256 "$ASSET" > "$ASSET.sha256"
    shasum -a 256 -c "$ASSET.sha256"
)
echo "Created dist/$ARCHIVE (ad hoc signed, not notarized)"
