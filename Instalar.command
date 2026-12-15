#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bash Scripts/install.sh
bash Scripts/register-mcp.sh
