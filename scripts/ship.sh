#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"

if [ "$#" -lt 3 ]; then
  echo "Usage: $0 <issue-id> <slug> <spec-file-or-prompt> [agent=builder]"
  exit 1
fi

ISSUE_ID="$1"
SLUG="$2"
SPEC_INPUT="$3"
AGENT="${4:-builder}"
MAX_ATTEMPTS=3

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_DIR="${ROOT_DIR}/logs"
mkdir -p "${LOG_DIR}"
TS="$(date -u +%Y%m%dT%H%M%SZ)"
LOG_FILE="${LOG_DIR}/ship-${ISSUE_ID}-${SLUG}-${TS}.log"
REPORT_FILE="${LOG_DIR}/report-${ISSUE_ID}-${SLUG}-${TS}.md"
ln -sfn "${LOG_FILE}" "${LOG_DIR}/latest.log" 2>/dev/null || true
LEDGER_FILE="${LOG_DIR}/runs.jsonl"

exec > >(tee -a "${LOG_FILE}") 2>&1

START_EPOCH="$(date +%s)"
echo "=== [ship.sh] Starting Issue #${ISSUE_ID} (${SLUG}) with agent=${AGENT} at ${TS} ==="
echo "=== Live log: ${LOG_FILE} (symlink: ${LOG_DIR}/latest.log) ==="

if [ -f "${SPEC_INPUT}" ]; then
  SPEC_TEXT="$(cat "${SPEC_INPUT}")"
else
  SPEC_TEXT="${SPEC_INPUT}"
fi

# Hard daily OpenRouter spend brake (default $10/day; override via DAILY_BUDGET_USD)
DAILY_BUDGET_USD="${DAILY_BUDGET_USD:-10.0}"
python3 - "${DAILY_BUDGET_USD}" << "PY"
import json, sys, urllib.request
from pathlib import Path

cap = float(sys.argv[1])
auth_path = Path.home() / ".local/share/opencode/auth.json"
if not auth_path.exists():
    sys.exit(0)
auth = json.loads(auth_path.read_text(encoding="utf-8"))
key = (auth.get("openrouter") or {}).get("key") or (auth.get("openrouter") or {}).get("apiKey") or ""
if not key:
    sys.exit(0)
req = urllib.request.Request("https://openrouter.ai/api/v1/key", headers={"Authorization": f"Bearer {key}"})
try:
    with urllib.request.urlopen(req, timeout=10) as r:
        data = json.loads(r.read().decode("utf-8")).get("data", {})
    used = float(data.get("usage_daily") or 0.0)
    print(f"=== [ship.sh] OpenRouter daily spend: ${used:.4f} / ${cap:.2f} cap ===")
    if used >= cap:
        print(f"ERROR: OpenRouter daily spend (${used:.4f}) reached DAILY_BUDGET_USD (${cap:.2f}). Aborting.")
        sys.exit(1)
except Exception as e:
    print(f"WARN: Could not verify OpenRouter daily spend ({e}); continuing.")
PY

# Ensure clean main before branching
cd "${ROOT_DIR}"
if [ -n "$(git status --porcelain)" ]; then
  echo "ERROR: Root working tree ${ROOT_DIR} is dirty. Commit or stash changes first."
  exit 1
fi
git fetch origin main >/dev/null 2>&1 || true
git merge --ff-only origin/main >/dev/null 2>&1 || true

WT_BASE="$(dirname "${ROOT_DIR}")/worktrees"
WT_DIR="${WT_BASE}/issue-${ISSUE_ID}-${SLUG}"
BRANCH="feat/issue-${ISSUE_ID}-${SLUG}"

if [ -d "${WT_DIR}" ]; then
  echo "ERROR: Worktree already exists at ${WT_DIR}. Inspect or clean with ./scripts/worktree.sh clean ${ISSUE_ID}."
  exit 1
fi

"${ROOT_DIR}/scripts/worktree.sh" new "${ISSUE_ID}" "${SLUG}"

record_ledger() {
  local status="$1"
  local attempts="$2"
  local commit_sha="$3"
  local end_epoch
  end_epoch="$(date +%s)"
  local dur=$((end_epoch - START_EPOCH))
  python3 - "$LEDGER_FILE" "$TS" "$ISSUE_ID" "$SLUG" "$AGENT" "$status" "$attempts" "$dur" "$commit_sha" "$LOG_FILE" "$REPORT_FILE" << "PY"
import json, sys
_, ledger, ts, issue_id, slug, agent, status, attempts, dur, sha, logf, repf = sys.argv
rec = {
    "timestamp": ts,
    "issue_id": issue_id,
    "slug": slug,
    "agent": agent,
    "status": status,
    "attempts": int(attempts),
    "duration_sec": int(dur),
    "commit_sha": sha,
    "log_file": logf,
    "report_file": repf,
}
with open(ledger, "a", encoding="utf-8") as f:
    f.write(json.dumps(rec) + "\n")
PY
}

generate_report() {
  "${ROOT_DIR}/scripts/inspect-run.py" --dir "${WT_DIR}" --out "${REPORT_FILE}" || true
  if [ -f "${REPORT_FILE}" ]; then
    ln -sfn "${REPORT_FILE}" "${LOG_DIR}/latest-report.md" 2>/dev/null || true
  fi
}

INITIAL_PROMPT="You are executing Issue #${ISSUE_ID} (${SLUG}) inside an isolated Git worktree.

Rules:
- Read AGENTS.md and load only the skills named in the spec below.
- Write Godot 4.4.1 GDScript with strict static typing and follow Call Down / Signal Up.
- Use ./scripts/fmt.sh to format GDScript and ./scripts/qa.sh to verify Stage 1 + Stage 2.
- Stop-on-Green: Once ./scripts/qa.sh exits 0 and all spec requirements are implemented, immediately output a concise summary and STOP. Do NOT write throwaway /tmp verification scripts or run extra manual docker run probes.
- Do NOT run git commit or git push — the outer ship.sh script handles committing, merging, and pushing after QA passes.

Spec:
${SPEC_TEXT}"

run_agent() {
  # $1 = prompt, $2 = 1 when continuing an existing session
  local prompt="$1"
  local use_continue="$2"
  local offset
  offset="$(wc -l < "${LOG_FILE}" 2>/dev/null || echo 0)"
  if [ "${use_continue}" = "1" ]; then
    (cd "${WT_DIR}" && opencode run --standalone --agent "${AGENT}" --auto --thinking --continue "${prompt}" < /dev/null) || true
  else
    (cd "${WT_DIR}" && opencode run --standalone --agent "${AGENT}" --auto --thinking --title "Issue #${ISSUE_ID}: ${SLUG}" "${prompt}" < /dev/null) || true
  fi
  sleep 1
  if tail -n +"$((offset + 1))" "${LOG_FILE}" 2>/dev/null | grep -q "Maximum steps for this agent has been reached"; then
    echo "=== [ship.sh] Agent hit its step limit mid-run — resuming once with --continue ==="
    local resume_offset
    resume_offset="$(wc -l < "${LOG_FILE}" 2>/dev/null || echo 0)"
    (cd "${WT_DIR}" && opencode run --standalone --agent "${AGENT}" --auto --thinking --continue "You ran out of steps mid-run. Review the current worktree state against the original spec, complete ALL remaining requirements, run ./scripts/qa.sh until it exits 0, then output a concise summary and STOP. Do NOT run git commit or git push." < /dev/null) || true
    sleep 1
    if tail -n +"$((resume_offset + 1))" "${LOG_FILE}" 2>/dev/null | grep -q "Maximum steps for this agent has been reached"; then
      echo "=== [ship.sh] ESCALATED: step limit hit twice on attempt ${ATTEMPT}. Worktree preserved at ${WT_DIR} for lead review. ==="
      exit 1
    fi
  fi
}

QA_PASSED=0
ATTEMPTS_USED=0

for ATTEMPT in $(seq 1 "${MAX_ATTEMPTS}"); do
  ATTEMPTS_USED="${ATTEMPT}"
  echo ""
  echo "=== [ship.sh] Attempt ${ATTEMPT}/${MAX_ATTEMPTS}: running opencode (${AGENT}) ==="
  if [ "${ATTEMPT}" -eq 1 ]; then
    run_agent "${INITIAL_PROMPT}" 0
  else
    TAIL_LOG="$(tail -n 120 "${QA_LOG}")"
    FIX_PROMPT="QA failed on attempt $((ATTEMPT - 1))/${MAX_ATTEMPTS}. Fix every error below, use ./scripts/fmt.sh if formatting fails, re-run ./scripts/qa.sh until green, and STOP immediately once ./scripts/qa.sh passes. Do NOT run git commit or git push.

Failing QA output (last 120 lines):
${TAIL_LOG}"
    run_agent "${FIX_PROMPT}" 1
  fi

  QA_LOG="${LOG_DIR}/qa-${ISSUE_ID}-attempt-${ATTEMPT}-${TS}.log"
  echo ""
  echo "=== [ship.sh] Running ${WT_DIR}/scripts/qa.sh (attempt ${ATTEMPT}) ==="
  set +e
  "${WT_DIR}/scripts/fmt.sh" >/dev/null 2>&1 || true
  "${WT_DIR}/scripts/qa.sh" 2>&1 | tee "${QA_LOG}"
  QA_RC="${PIPESTATUS[0]}"
  set -e

  if [ "${QA_RC}" -eq 0 ]; then
    VISUAL_CHANGED="$(git -C "${WT_DIR}" status --porcelain | awk '{print $2}' | grep -E '^godot/(scenes|ui|assets|project\.godot|gameplay/player|gameplay/weapons)/|^godot/project\.godot$' || true)"
    if [ -n "${VISUAL_CHANGED}" ] && [ -x "${WT_DIR}/scripts/snap.sh" ]; then
      echo "=== [ship.sh] Visual files changed — running Stage 3 Visual QA (snap.sh + muse-ember) ==="
      SNAP_OUT="${LOG_DIR}/snap-${ISSUE_ID}-${SLUG}-${TS}"
      set +e
      "${WT_DIR}/scripts/snap.sh" "${SNAP_OUT}" 2>&1 | tee -a "${QA_LOG}"
      SNAP_RC="${PIPESTATUS[0]}"
      if [ "${SNAP_RC}" -eq 0 ] && [ -x "${WT_DIR}/scripts/visual-qa.py" ]; then
        ln -sfn "${SNAP_OUT}" "${LOG_DIR}/snap-latest" 2>/dev/null || true
        "${WT_DIR}/scripts/visual-qa.py" "${SNAP_OUT}" --context "Issue #${ISSUE_ID}: ${SLUG}" 2>&1 | tee -a "${QA_LOG}"
        SNAP_RC="${PIPESTATUS[0]}"
      fi
      set -e
      if [ "${SNAP_RC}" -ne 0 ]; then
        echo "=== [ship.sh] Stage 3 Visual QA FAILED (exit ${SNAP_RC}) on attempt ${ATTEMPT}/${MAX_ATTEMPTS} ==="
        continue
      fi
    else
      echo "=== [ship.sh] No visual paths changed — skipping Stage 3 Visual QA ==="
    fi
    QA_PASSED=1
    echo "=== [ship.sh] QA PASSED on attempt ${ATTEMPT}! ==="
    break
  fi
  echo "=== [ship.sh] QA FAILED (exit ${QA_RC}) on attempt ${ATTEMPT}/${MAX_ATTEMPTS} ==="
done

generate_report

if [ "${QA_PASSED}" -ne 1 ]; then
  echo "=== [ship.sh] ESCALATED: Failed ${MAX_ATTEMPTS} QA attempts. Worktree preserved at ${WT_DIR} for lead review. ==="
  record_ledger "escalated" "${ATTEMPTS_USED}" ""
  exit 1
fi

if [ -z "$(git -C "${WT_DIR}" status --porcelain)" ]; then
  echo "ERROR: Builder exited with no file changes in ${WT_DIR}."
  record_ledger "empty" "${ATTEMPTS_USED}" ""
  exit 1
fi

echo ""
echo "=== [ship.sh] Committing worktree, squash-merging to main, and pushing ==="
git -C "${WT_DIR}" add -A
git -C "${WT_DIR}" commit -m "feat(issue-${ISSUE_ID}): ${SLUG}"

attempt_locked_merge() {
  (
    flock -x 200
    cd "${ROOT_DIR}"
    git fetch origin main >/dev/null 2>&1 || true
    git merge --ff-only origin/main >/dev/null 2>&1 || true
    if ! git merge --squash "${BRANCH}"; then
      git reset --merge
      exit 42
    fi
    git commit -m "feat(issue-${ISSUE_ID}): ${SLUG}"
    GIT_TERMINAL_PROMPT=0 git push origin main
  ) 200>/tmp/ahamkara-main-merge.lock
}

set +e
attempt_locked_merge
MERGE_RC=$?
set -e

if [ "${MERGE_RC}" -eq 42 ]; then
  echo "=== [ship.sh] Merge conflict with latest main; attempting clean rebase + re-QA ==="
  if ! git -C "${WT_DIR}" rebase main; then
    git -C "${WT_DIR}" rebase --abort || true
    echo "=== [ship.sh] CONFLICT: Rebase failed; preserving worktree ${WT_DIR} for lead review ==="
    record_ledger "conflict" "${ATTEMPTS_USED}" ""
    exit 1
  fi
  "${WT_DIR}/scripts/qa.sh"
  attempt_locked_merge
elif [ "${MERGE_RC}" -ne 0 ]; then
  exit "${MERGE_RC}"
fi
COMMIT_SHA="$(git -C "${ROOT_DIR}" rev-parse --short HEAD)"
"${ROOT_DIR}/scripts/worktree.sh" clean "${ISSUE_ID}"
git branch -D "${BRANCH}"

record_ledger "shipped" "${ATTEMPTS_USED}" "${COMMIT_SHA}"
if [ -x "${ROOT_DIR}/scripts/forgejo-issue.sh" ]; then
  "${ROOT_DIR}/scripts/forgejo-issue.sh" close "${ISSUE_ID}" "Shipped in commit ${COMMIT_SHA} (attempts: ${ATTEMPTS_USED}). Forgejo CI is building & delivering to itch.io." || true
fi
echo "=== [ship.sh] SHIPPED ${COMMIT_SHA} to main! Report: ${REPORT_FILE} ==="
