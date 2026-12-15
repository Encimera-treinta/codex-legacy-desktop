#!/bin/bash
set -euo pipefail
APP="$HOME/Applications/Codex Legacy Desktop.app"
BRIDGE="$APP/Contents/Resources/mcp_bridge.py"
CODEX="${CODEX_BIN:-$(command -v codex || true)}"
PYTHON="${PYTHON_BIN:-$(command -v python3 || true)}"
[[ -f "$BRIDGE" ]] || { echo 'Primero ejecuta bash Scripts/install.sh' >&2; exit 1; }
[[ -n "$CODEX" && -x "$CODEX" ]] || { echo 'No encuentro codex. Usa CODEX_BIN=/ruta/codex bash Scripts/register-mcp.sh' >&2; exit 1; }
[[ -n "$PYTHON" && -x "$PYTHON" ]] || { echo 'Necesitas Python 3 (incluido normalmente con las Command Line Tools).' >&2; exit 1; }
"$PYTHON" -c 'import sys; assert sys.version_info >= (3, 7), "Necesitas Python 3.7+"'
echo 'Se registrara un servidor MCP local llamado mac_legacy en la configuracion de Codex.'
echo 'Para cancelar, pulsa Ctrl+C. No se cambia la autenticacion ni los permisos de Codex.'
read -r -p 'Continuar? [s/N] ' choice
[[ "$choice" == s || "$choice" == S ]] || exit 1
if "$CODEX" mcp get mac_legacy >/dev/null 2>&1; then
  echo 'mac_legacy ya esta registrado. Comprueba su ruta con codex mcp get mac_legacy.'
else
  "$CODEX" mcp add mac_legacy -- "$PYTHON" "$BRIDGE"
fi
"$CODEX" mcp list
echo 'Cierra y vuelve a abrir las sesiones de Codex para cargar el MCP.'
