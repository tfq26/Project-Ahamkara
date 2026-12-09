#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: DAILY_BUDGET_USD=10 $0 <id1[:agent]> [id2[:agent] ...]"
  exit 1
fi

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_AGENT="${AGENT:-builder}"

for ITEM in "$@"; do
  ISSUE_ID="${ITEM%%:*}"
  if [[ "$ITEM" == *:* ]]; then
    ISSUE_AGENT="${ITEM#*:}"
  else
    ISSUE_AGENT="${DEFAULT_AGENT}"
  fi

  echo "=== [ship-phase.sh] Fetching Forgejo Issue #${ISSUE_ID} ==="
  SPEC_TMP="/tmp/phase-spec-${ISSUE_ID}.md"
  "${ROOT_DIR}/scripts/forgejo-issue.sh" view "${ISSUE_ID}" > "${SPEC_TMP}"
  TITLE="$(head -n 1 "${SPEC_TMP}" | sed -E 's/^#[0-9]+ \[[^]]+\] //')"
  SLUG="$(echo "${TITLE}" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-|-$//g' | cut -c1-36)"
  SLUG="${SLUG:-issue-${ISSUE_ID}}"

  echo "=== [ship-phase.sh] Running Issue #${ISSUE_ID} (${SLUG}) with agent=${ISSUE_AGENT} ==="
  if ! "${ROOT_DIR}/scripts/ship.sh" "${ISSUE_ID}" "${SLUG}" "${SPEC_TMP}" "${ISSUE_AGENT}"; then
    echo "=== [ship-phase.sh] HALTED on Issue #${ISSUE_ID} after escalation. Downstream issues skipped. ==="
    "${ROOT_DIR}/scripts/forgejo-issue.sh" comment "${ISSUE_ID}" "Overnight phase queue halted: Issue #${ISSUE_ID} (${ISSUE_AGENT}) escalated after 3 QA attempts. Inspect logs/latest-report.md on servdesktop02." || true
    exit 1
  fi
done

echo "=== [ship-phase.sh] All phase issues shipped! ==="
