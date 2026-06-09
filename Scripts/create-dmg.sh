#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

APP_PATH="$ROOT/dist/Notchy.app"
DMG_PATH="$ROOT/dist/Notchy.dmg"
VOLUME_NAME="Notchy"

if [[ ! -d "$APP_PATH" ]]; then
  echo "→ Bygger appen först..."
  bash "$ROOT/Scripts/build-app.sh"
fi

echo "→ Skapar DMG..."
rm -f "$DMG_PATH"

STAGING="$ROOT/build/dmg-staging"
rm -rf "$STAGING"
mkdir -p "$STAGING"
cp -R "$APP_PATH" "$STAGING/"
ln -s /Applications "$STAGING/Applications"

hdiutil create \
  -volname "$VOLUME_NAME" \
  -srcfolder "$STAGING" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGING"

echo "✓ DMG klar: $DMG_PATH"
