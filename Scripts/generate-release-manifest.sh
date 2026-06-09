#!/usr/bin/env bash
# Uppdaterar releases/latest.json med version, checksum och metadata.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="${1:-$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Notchy/Info.plist)}"
BUILD="${2:-$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' Notchy/Info.plist)}"
DMG_PATH="${3:-$ROOT/dist/Notchy.dmg}"
MANIFEST="$ROOT/releases/latest.json"
DOWNLOAD_URL="${DOWNLOAD_URL:-https://github.com/IK235/notchy/releases/latest/download/Notchy.dmg}"

if [[ ! -f "$DMG_PATH" ]]; then
  echo "Fel: DMG saknas på $DMG_PATH"
  exit 1
fi

SHA256="$(shasum -a 256 "$DMG_PATH" | awk '{print $1}')"
SIZE_MB="$(du -m "$DMG_PATH" | awk '{print $1}')"
RELEASED_AT="$(date +%Y-%m-%d)"

python3 - <<PY
import json
from pathlib import Path

manifest = Path("$MANIFEST")
data = json.loads(manifest.read_text()) if manifest.exists() else {}

data.update({
    "version": "$VERSION",
    "build": int("$BUILD"),
    "released_at": "$RELEASED_AT",
    "min_macos": data.get("min_macos", "14.0"),
    "download_url": "$DOWNLOAD_URL",
    "download_size_mb": int("$SIZE_MB"),
    "sha256": "$SHA256",
    "signed": data.get("signed", False),
    "install_note": data.get(
        "install_note",
        "macOS kan visa en säkerhetsvarning vid första öppning — se installationsguiden på hemsidan.",
    ),
})

manifest.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
print(f"✓ Manifest uppdaterat: {manifest}")
print(f"  version:  $VERSION ($BUILD)")
print(f"  sha256:   $SHA256")
print(f"  size:     ${SIZE_MB} MB")
PY
