#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

chmod +x Scripts/generate-football-secrets.sh
./Scripts/generate-football-secrets.sh
if [[ ! -f Notchy/Config/FootballSecrets.swift ]]; then
  cp Notchy/Config/FootballSecrets.swift.example Notchy/Config/FootballSecrets.swift
  sed -i '' 's/DIN_FOOTBALL_DATA_NYCKEL//g; s/DIN_API_FOOTBALL_NYCKEL//g' Notchy/Config/FootballSecrets.swift
fi

echo "→ Genererar Xcode-projekt..."
xcodegen generate

echo "→ Bygger Notchy (Release)..."
xcodebuild \
  -project Notchy.xcodeproj \
  -scheme Notchy \
  -configuration Release \
  -derivedDataPath "$ROOT/build/DerivedData" \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGNING_ALLOWED=YES \
  build

APP_PATH="$ROOT/build/DerivedData/Build/Products/Release/Notchy.app"
if [[ ! -d "$APP_PATH" ]]; then
  echo "Fel: Notchy.app hittades inte efter build."
  exit 1
fi

echo "→ Kopierar till dist/..."
rm -rf "$ROOT/dist"
mkdir -p "$ROOT/dist"
cp -R "$APP_PATH" "$ROOT/dist/Notchy.app"

echo "→ Signerar med entitlements..."
codesign --force --sign - \
  --entitlements "$ROOT/Notchy/Notchy.entitlements" \
  -o runtime \
  "$ROOT/dist/Notchy.app"

echo "✓ Klar: $ROOT/dist/Notchy.app"
echo ""
echo "Spotify: Tillåt Notchy under Systeminställningar → Integritet → Automation"
