#!/usr/bin/env bash
# Bygger och signerar Notchy för release.
#
# Ad-hoc (standard, ingen Apple-konto):
#   ./Scripts/sign-release.sh
#
# Developer ID (kräver cert i nyckelring):
#   export DEVELOPER_ID="Developer ID Application: Ditt Namn (TEAMID)"
#   ./Scripts/sign-release.sh
#
# Notarisera DMG efteråt:
#   ./Scripts/create-dmg.sh
#   ./Scripts/notarize-dmg.sh dist/Notchy.dmg
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

bash "$ROOT/Scripts/build-app.sh"
bash "$ROOT/Scripts/create-dmg.sh"

APP="$ROOT/dist/Notchy.app"
DMG="$ROOT/dist/Notchy.dmg"
IDENTITY="${DEVELOPER_ID:--}"

echo "→ Signerar app med: $IDENTITY"
codesign --force --deep --options runtime \
  --entitlements "$ROOT/Notchy/Notchy.entitlements" \
  --sign "$IDENTITY" \
  "$APP"

echo "→ Signerar DMG..."
codesign --force --sign "$IDENTITY" "$DMG"

echo "✓ Release klar:"
echo "  App: $APP"
echo "  DMG: $DMG"
if [[ "$IDENTITY" == "-" ]]; then
  echo ""
  echo "Ad-hoc-signerad. För distribution utan varning:"
  echo "  export DEVELOPER_ID=\"Developer ID Application: ...\""
  echo "  ./Scripts/sign-release.sh"
  echo "  ./Scripts/notarize-dmg.sh dist/Notchy.dmg"
fi
