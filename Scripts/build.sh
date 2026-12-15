#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [[ "$(uname -s)" != Darwin ]]; then echo 'Compila este proyecto en macOS Big Sur Intel.' >&2; exit 1; fi
if [[ "$(uname -m)" != x86_64 ]]; then echo 'Este MVP esta destinado a Intel x86_64.' >&2; exit 1; fi
if ! xcode-select -p >/dev/null 2>&1; then echo 'Instala las Command Line Tools con xcode-select --install.' >&2; exit 1; fi
# The Big Sur Intel Command Line Tools ship Swift 5.4 with an 11.x SDK.
# `macosx` can resolve to a leftover 12.x SDK that Swift 5.4 cannot parse.
SDK_NAME=""
SDK=""
for candidate in macosx11.3 macosx11.1; do
  candidate_path="$(xcrun --sdk "$candidate" --show-sdk-path 2>/dev/null || true)"
  if [[ -n "$candidate_path" && -d "$candidate_path" ]]; then
    SDK_NAME="$candidate"
    SDK="$candidate_path"
    break
  fi
done
if [[ -z "$SDK" ]]; then
  echo 'No se encontro un SDK macOS 11.x compatible. Instala Command Line Tools para Big Sur.' >&2
  exit 1
fi
mkdir -p "$ROOT/build"
WORK="$(mktemp -d "$ROOT/build/.compile.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
APP="$WORK/Codex Legacy Desktop.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Bridge/mcp_bridge.py" "$APP/Contents/Resources/mcp_bridge.py"
export MACOSX_DEPLOYMENT_TARGET=11.0
xcrun --sdk "$SDK_NAME" swiftc -swift-version 5 -target x86_64-apple-macosx11.0 -sdk "$SDK" -O \
  "$ROOT"/Sources/*.swift -o "$APP/Contents/MacOS/CodexLegacyDesktop" \
  -framework AppKit -framework ApplicationServices -framework CoreGraphics
/usr/bin/codesign --force --sign - "$APP"
/usr/bin/codesign --verify --strict "$APP"
DEST="$ROOT/build/Codex Legacy Desktop.app"
rm -rf "$DEST"
mv "$APP" "$DEST"
echo "Compilada: $DEST"
file "$DEST/Contents/MacOS/CodexLegacyDesktop"
