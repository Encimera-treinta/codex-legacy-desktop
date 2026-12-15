#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
sw_vers
uname -m
xcode-select -p || true
xcrun swift --version || true
command -v python3 || true
command -v codex || true
codex --version || true
codex app-server --help || true
codex mcp list || true
python3 -m unittest discover -s "$ROOT/Tests" -v
