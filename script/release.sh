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
if [[ ! "$VERSION" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]; then
    echo "Invalid release version: $VERSION" >&2
    exit 1
fi
ARCHS="$(lipo -archs "$APP/Contents/MacOS/Payday")"
ARCH="${ARCHS// /-}"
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
/usr/bin/ditto -x -k --norsrc "$STAGING/$ARCHIVE" "$STAGING"
codesign --verify --strict "$STAGING/$APP"
cmp "$APP/Contents/MacOS/Payday" "$STAGING/$APP/Contents/MacOS/Payday"
(
    cd "$STAGING"
    shasum -a 256 "$ARCHIVE" > "$ARCHIVE.sha256"
    shasum -a 256 -c "$ARCHIVE.sha256"
    mkdir latest
    for arch in $ARCHS; do
        ASSET="Payday-macOS-$arch.zip"
        cp "$ARCHIVE" "latest/$ASSET"
        (cd latest && shasum -a 256 "$ASSET" > "$ASSET.sha256" && shasum -a 256 -c "$ASSET.sha256")
    done
)

# Keep the existing release files intact if this checkout cannot publish the tag.
if git show-ref --verify --quiet "refs/tags/v$VERSION"; then
    TAG_COMMIT="$(git rev-parse "v$VERSION^{commit}")"
    HEAD_COMMIT="$(git rev-parse HEAD)"
    if [[ "$TAG_COMMIT" != "$HEAD_COMMIT" ]]; then
        echo "Tag v$VERSION points to $TAG_COMMIT, not HEAD $HEAD_COMMIT. Refusing to publish." >&2
        exit 1
    fi
    if ! git -C "$ROOT" diff --quiet || ! git -C "$ROOT" diff --cached --quiet || [[ -n "$(git -C "$ROOT" ls-files --others --exclude-standard)" ]]; then
        echo "Tagged release requires a clean working tree." >&2
        exit 1
    fi
fi
mv -f "$STAGING/$ARCHIVE" "$STAGING/$ARCHIVE.sha256" .
if [[ -e latest || -L latest ]]; then mv latest "$STAGING/previous"; fi
mv "$STAGING/latest" latest
echo "Created dist/$ARCHIVE (ad hoc signed, not notarized)"
echo "From the repository root: gh release create \"v$VERSION\" dist/latest/* --verify-tag"
