#!/usr/bin/env bash
# Skapar/uppdaterar FootballSecrets.swift. Nycklar från env (CI) eller tom mall lokalt.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/Notchy/Config/FootballSecrets.swift"
FD_KEY="${FOOTBALL_DATA_API_KEY:-}"
AF_KEY="${API_FOOTBALL_KEY:-}"

# Behåll befintlig lokal fil om inga env-variabler är satta.
if [[ -z "$FD_KEY" && -z "$AF_KEY" && -f "$OUT" ]]; then
  exit 0
fi

mkdir -p "$(dirname "$OUT")"

escape() {
  python3 -c 'import sys; print(sys.argv[1].replace("\\", "\\\\").replace("\"", "\\\""))' "$1"
}

FD_ESCAPED="$(escape "$FD_KEY")"
AF_ESCAPED="$(escape "$AF_KEY")"

cat > "$OUT" <<EOF
// API-nycklar bakas in vid release — användare behöver aldrig ange dessa.
enum FootballSecrets {
    static let footballDataAPIKey = "$FD_ESCAPED"
    static let apiFootballKey = "$AF_ESCAPED"

    static var hasFootballData: Bool { !footballDataAPIKey.isEmpty }
    static var hasAPISports: Bool { !apiFootballKey.isEmpty }
    static var hasAnyKey: Bool { hasFootballData || hasAPISports }
}
EOF
