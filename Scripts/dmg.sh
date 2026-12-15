#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
bash "$ROOT/Scripts/build.sh"
OUT="$ROOT/build/CodexLegacyDesktop-0.1.0-intel.dmg"
[[ ! -e "$OUT" ]] || { echo "Ya existe $OUT. Muevelo o borralo manualmente antes de continuar." >&2; exit 1; }
hdiutil create -volname 'Codex Legacy Desktop' -srcfolder "$ROOT/build/Codex Legacy Desktop.app" -format UDZO "$OUT"
echo "$OUT"
