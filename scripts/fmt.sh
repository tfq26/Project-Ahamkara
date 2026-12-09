#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
IMAGE="${AHAMKARA_CI_IMAGE:-ahamkara-ci:4.4.1}"

docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "${ROOT_DIR}:/workspace" -w /workspace "${IMAGE}" bash -c '
set -euo pipefail
TARGETS=""
for d in godot/core godot/gameplay godot/ui godot/tests; do
  [ -d "$d" ] && TARGETS="$TARGETS $d"
done
if [ -n "$TARGETS" ]; then
  gdformat $TARGETS
fi
'
