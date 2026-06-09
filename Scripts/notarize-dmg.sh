#!/usr/bin/env bash
# Notariserar en DMG via Apple notarytool.
#
# Kräver:
#   export APPLE_ID="din@email.com"
#   export APPLE_APP_SPECIFIC_PASSWORD="xxxx-xxxx-xxxx-xxxx"
#   export TEAM_ID="XXXXXXXXXX"
#
# Skapa app-specific password: appleid.apple.com → Säkerhet → App-lösenord
set -euo pipefail

DMG_PATH="${1:?Ange sökväg till DMG}"
: "${APPLE_ID:?Sätt APPLE_ID}"
: "${APPLE_APP_SPECIFIC_PASSWORD:?Sätt APPLE_APP_SPECIFIC_PASSWORD}"
: "${TEAM_ID:?Sätt TEAM_ID}"

echo "→ Skickar $DMG_PATH till Apple för notarisering..."
SUBMISSION="$(xcrun notarytool submit "$DMG_PATH" \
  --apple-id "$APPLE_ID" \
  --password "$APPLE_APP_SPECIFIC_PASSWORD" \
  --team-id "$TEAM_ID" \
  --wait)"

echo "$SUBMISSION"

echo "→ Fäster notariseringsticket..."
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$DMG_PATH"

echo "✓ DMG notariserad och staplad"
