#!/usr/bin/env bash
set -euo pipefail
export SHIP_NO_NOTIFY=1
_ahamkara_on_exit() {
  local rc=$?
  if [ -x /usr/local/bin/desktop-notify.py ]; then
    if [ "$rc" -eq 0 ]; then
      /usr/local/bin/desktop-notify.py "ship-wave.sh finished: ${*}" >/dev/null 2>&1 || true
    else
      /usr/local/bin/desktop-notify.py "ship-wave.sh FAILED (exit $rc): ${*}" >/dev/null 2>&1 || true
    fi
  fi
}
trap _ahamkara_on_exit EXIT


if [ "$#" -lt 1 ] || [ "$#" -gt 3 ]; then
  echo "Usage: $0 <id[:agent]> [id2[:agent]] [id3[:agent]]  (max 3 parallel workers)"
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_AGENT="${AGENT:-builder}"

declare -a PIDS=()
declare -a IDS=()

for ITEM in "$@"; do
  ISSUE_ID="${ITEM%%:*}"
  if [[ "$ITEM" == *:* ]]; then
    ISSUE_AGENT="${ITEM#*:}"
  else
    ISSUE_AGENT="${DEFAULT_AGENT}"
  fi

  SPEC_TMP="/tmp/wave-spec-${ISSUE_ID}.md"
  "${ROOT_DIR}/scripts/forgejo-issue.sh" view "${ISSUE_ID}" > "${SPEC_TMP}"
  TITLE="$(head -n 1 "${SPEC_TMP}" | sed -E 's/^#[0-9]+ \[[^]]+\] //')"
  SLUG="$(echo "${TITLE}" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-|-$//g' | cut -c1-36)"
  SLUG="${SLUG:-issue-${ISSUE_ID}}"

  echo "=== [ship-wave.sh] Launching Issue #${ISSUE_ID} (${SLUG}) on agent=${ISSUE_AGENT} ==="
  "${ROOT_DIR}/scripts/ship.sh" "${ISSUE_ID}" "${SLUG}" "${SPEC_TMP}" "${ISSUE_AGENT}" &
  PIDS+=("$!")
  IDS+=("${ISSUE_ID}")
done

FAILED=0
for i in "${!PIDS[@]}"; do
  if ! wait "${PIDS[$i]}"; then
    echo "=== [ship-wave.sh] Issue #${IDS[$i]} FAILED / ESCALATED ==="
    FAILED=1
  else
    echo "=== [ship-wave.sh] Issue #${IDS[$i]} SHIPPED cleanly ==="
  fi
done

if [ "${FAILED}" -ne 0 ]; then
  echo "=== [ship-wave.sh] One or more Wave 1 issues failed; resolve before running Wave 2 integration ==="
  exit 1
fi
echo "=== [ship-wave.sh] Entire Wave 1 shipped cleanly! Ready for Wave 2 integration ==="
