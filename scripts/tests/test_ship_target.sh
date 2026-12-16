#!/usr/bin/env bash
set -euo pipefail

scripts="$(cd "$(dirname "$0")/.." && pwd)"
unset SHIP_TARGET
source "$scripts/worktree.sh"
[[ "$SHIP_TARGET" == main ]]
[[ "$(merge_lock feat/fps-body)" == /tmp/ahamkara-merge-feat-fps-body.lock ]]

missing="missing-ship-target-$$"
if message="$("$scripts/ship-land.sh" "$missing" 2>&1)"; then
  echo "Unexpected success landing feat/$missing" >&2
  exit 1
fi
[[ "$message" == *"feat/$missing does not exist"* ]]
