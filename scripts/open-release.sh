#!/usr/bin/env bash
# AMID Offgrid installer helper: opens release page; intentionally does not bypass platform security.
set -euo pipefail
URL="https://github.com/DimasikBog/AMID-Offgrid/releases/latest"
if command -v xdg-open >/dev/null 2>&1; then xdg-open "$URL"
elif command -v open >/dev/null 2>&1; then open "$URL"
else echo "Open this release URL manually: $URL"; fi
