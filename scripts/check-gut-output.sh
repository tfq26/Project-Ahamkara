#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ] || [ ! -f "$1" ]; then
  echo "Usage: check-gut-output.sh <log-file>" >&2
  exit 2
fi

if grep -Eq 'SCRIPT ERROR|Parse Error' "$1"; then
  echo "ERROR: GUT output contains a script or parse error." >&2
  exit 1
fi
