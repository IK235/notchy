#!/usr/bin/env bash
# Full release-pipeline: bygg → (signera) → dmg → manifest
#
# Lokal utveckling:
#   ./Scripts/release.sh
#
# Med kodsignering (kräver Apple Developer):
#   DEVELOPER_ID="Developer ID Application: Ditt Namn (TEAMID)" \\
#   ./Scripts/release.sh --sign
#
# Med notarisering:
#   ./Scripts/release.sh --sign --notarize
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

SIGN=false
NOTARIZE=false

for arg in "$@"; do
  case "$arg" in
    --sign) SIGN=true ;;
    --notarize) SIGN=true; NOTARIZE=true ;;
  esac
done

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Notchy/Info.plist)"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' Notchy/Info.plist)"
DMG_PATH="$ROOT/dist/Notchy-${VERSION}.dmg"

echo "→ Release $VERSION (build $BUILD)"
xcodegen generate

XCODE_ARGS=(
  -project Notchy.xcodeproj
  -scheme Notchy
  -configuration Release
  -derivedDataPath "$ROOT/build/DerivedData"
)

if $SIGN; then
  : "${DEVELOPER_ID:?Sätt DEVELOPER_ID=\"Developer ID Application: ...\"}"
  XCODE_ARGS+=(
    CODE_SIGN_IDENTITY="$DEVELOPER_ID"
    CODE_SIGN_STYLE=Manual
    DEVELOPMENT_TEAM="${TEAM_ID:-}"
  )
else
  XCODE_ARGS+=(
    CODE_SIGN_IDENTITY="-"
    CODE_SIGNING_ALLOWED=YES
  )
fi

echo "→ Bygger app..."
xcodebuild "${XCODE_ARGS[@]}" build

APP_PATH="$ROOT/build/DerivedData/Build/Products/Release/Notchy.app"
mkdir -p "$ROOT/dist"
cp -R "$APP_PATH" "$ROOT/dist/Notchy.app"

if $SIGN; then
  echo "→ Signerar app..."
  codesign --force --deep --options runtime --sign "$DEVELOPER_ID" "$ROOT/dist/Notchy.app"
  codesign --verify --verbose "$ROOT/dist/Notchy.app"
fi

echo "→ Skapar DMG..."
STAGING="$ROOT/build/dmg-staging"
rm -rf "$STAGING"
mkdir -p "$STAGING"
cp -R "$ROOT/dist/Notchy.app" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

rm -f "$DMG_PATH" "$ROOT/dist/Notchy.dmg"
hdiutil create -volname "Notchy" -srcfolder "$STAGING" -ov -format UDZO "$DMG_PATH"
cp "$DMG_PATH" "$ROOT/dist/Notchy.dmg"
rm -rf "$STAGING"

if $NOTARIZE; then
  echo "→ Notariserar DMG..."
  bash "$ROOT/Scripts/notarize-dmg.sh" "$DMG_PATH"
fi

DOWNLOAD_URL="${DOWNLOAD_URL:-https://github.com/IK235/notchy/releases/latest/download/Notchy.dmg}"
bash "$ROOT/Scripts/generate-release-manifest.sh" "$VERSION" "$BUILD" "$DMG_PATH"

echo ""
echo "✓ Release klar!"
echo "  App:      $ROOT/dist/Notchy.app"
echo "  DMG:      $DMG_PATH"
echo "  Manifest: $ROOT/releases/latest.json"
echo ""
echo "Nästa steg:"
echo "  1. Ladda upp DMG till GitHub Release (tag v${VERSION})"
echo "  2. Publicera releases/latest.json"
echo "  3. Lovable-sidan: nedladdningsknapp + InstallGuide (docs/lovable/InstallGuide.tsx)"
if ! $SIGN; then
  echo ""
  echo "  ℹ  Osignerad build — se docs/website-integration.md för installationsguide"
fi
