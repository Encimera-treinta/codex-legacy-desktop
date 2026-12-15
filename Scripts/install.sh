#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$HOME/Applications/Codex Legacy Desktop.app"
if [[ -e "$APP" ]]; then
  echo 'Cierra la aplicacion antes de actualizarla.'
  read -r -p 'Ya existe. Reemplazarla? [s/N] ' choice
  [[ "$choice" == s || "$choice" == S ]] || exit 1
fi
bash "$ROOT/Scripts/build.sh"
mkdir -p "$HOME/Applications"
# Install at a stable location; never request sudo or change macOS security settings.
if [[ -e "$APP" ]]; then rm -rf "$APP"; fi
/usr/bin/ditto "$ROOT/build/Codex Legacy Desktop.app" "$APP"
echo "Instalada en: $APP"
if ! /usr/bin/open "$APP"; then
  echo 'La app se instalo, pero esta sesion no pudo abrirla. Abrela desde Finder.' >&2
fi
