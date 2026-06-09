#!/usr/bin/env bash
# Skapar/uppdaterar FootballSecrets.swift. Nycklar från env (CI), example-fil eller befintlig lokal fil.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/Notchy/Config/FootballSecrets.swift"
EXAMPLE="$ROOT/Notchy/Config/FootballSecrets.swift.example"
FD_KEY="${FOOTBALL_DATA_API_KEY:-}"
AF_KEY="${API_FOOTBALL_KEY:-}"

read_key_from_swift() {
  local file="$1"
  local var="$2"
  python3 - "$file" "$var" <<'PY'
import re, sys
path, var = sys.argv[1], sys.argv[2]
text = open(path, encoding="utf-8").read()
m = re.search(rf'static let {var} = "([^"]*)"', text)
print(m.group(1).strip() if m else "")
PY
}

is_placeholder() {
  case "$1" in
    ""|DIN_FOOTBALL_DATA_NYCKEL|DIN_API_FOOTBALL_NYCKEL) return 0 ;;
    *) return 1 ;;
  esac
}

if is_placeholder "$FD_KEY" && [[ -f "$EXAMPLE" ]]; then
  candidate="$(read_key_from_swift "$EXAMPLE" footballDataAPIKey)"
  is_placeholder "$candidate" || FD_KEY="$candidate"
fi

if is_placeholder "$AF_KEY" && [[ -f "$EXAMPLE" ]]; then
  candidate="$(read_key_from_swift "$EXAMPLE" apiFootballKey)"
  is_placeholder "$candidate" || AF_KEY="$candidate"
fi

if [[ -f "$OUT" ]]; then
  if is_placeholder "$FD_KEY"; then
    candidate="$(read_key_from_swift "$OUT" footballDataAPIKey)"
    is_placeholder "$candidate" || FD_KEY="$candidate"
  fi
  if is_placeholder "$AF_KEY"; then
    candidate="$(read_key_from_swift "$OUT" apiFootballKey)"
    is_placeholder "$candidate" || AF_KEY="$candidate"
  fi
fi

# Behåll befintlig fil om vi fortfarande inte har några nycklar från env/example.
if is_placeholder "$FD_KEY" && is_placeholder "$AF_KEY" && [[ -f "$OUT" ]]; then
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
