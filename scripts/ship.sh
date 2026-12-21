#!/usr/bin/env bash
# Use SHIP_TARGET=feat/<name> only when one big feature has overlapping sub-tickets.
set -euo pipefail
_ahamkara_on_exit() {
  local rc=$?
  kill "${CTRL_WATCH_PID:-0}" 2>/dev/null || true
  dur_sec=0
  [ -n "${SHIP_START_EPOCH:-}" ] && dur_sec=$(( $(date +%s) - SHIP_START_EPOCH ))
  "${ROOT_DIR}/scripts/control-hook.sh" finish "${CTRL_JOB_ID:-}" "${ISSUE_ID:-}" "${SLUG:-}" "${ACTIVE_AGENT:-${AGENT:-}}" "$rc" "${SHIP_FINISH_REASON:-}" "${ATTEMPTS_USED:-${ATTEMPT:-0}}" "$dur_sec" || true
  if [ "${SHIP_NO_NOTIFY:-0}" != "1" ] && [ -x /usr/local/bin/desktop-notify.py ]; then
    if [ "$rc" -eq 0 ]; then
      /usr/local/bin/desktop-notify.py "ship.sh shipped: #${ISSUE_ID:-?} (${SLUG:-}) via ${ACTIVE_AGENT:-${AGENT:-}}" >/dev/null 2>&1 || true
    else
      /usr/local/bin/desktop-notify.py "ship.sh FAILED (exit $rc): #${ISSUE_ID:-?} (${SLUG:-}) via ${ACTIVE_AGENT:-${AGENT:-}}" >/dev/null 2>&1 || true
    fi
  fi
}
trap _ahamkara_on_exit EXIT


export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"

if [ "$#" -lt 3 ]; then
  echo "Usage: $0 <issue-id> <slug> <spec-file-or-prompt> [agent=builder]"
  exit 1
fi

ISSUE_ID="$1"
SLUG="$2"
SPEC_INPUT="$3"
AGENT="${4:-codex}"
MAX_ATTEMPTS=3

ROOT_DIR="${SHIP_ROOT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
CTRL_MODE="$("${ROOT_DIR}/scripts/control-hook.sh" check || echo auto)"
if [ "${CTRL_MODE}" = "paused" ]; then
  echo "=== [ship.sh] Remote control mode is PAUSED on servlenovo1. Aborting cleanly. ==="
  exit 0
elif [ "${CTRL_MODE}" = "codex-only" ] && [ "${AGENT}" != "codex" ]; then
  echo "=== [ship.sh] Remote control mode is CODEX-ONLY; routing ${AGENT} -> codex ==="
  AGENT="codex"
fi
CTRL_JOB_ID="${ISSUE_ID}-$$-$(date +%s)"
SHIP_START_EPOCH="$(date +%s)"
"${ROOT_DIR}/scripts/control-hook.sh" start "${CTRL_JOB_ID}" "${ISSUE_ID}" "${SLUG}" "${AGENT}" "Init" 10
"${ROOT_DIR}/scripts/control-hook.sh" watch "${CTRL_JOB_ID}" "$$" &
CTRL_WATCH_PID=$!

# Guardrail: run from a byte-stable snapshot so mid-flight edits to this script
# cannot desync bash's incremental parser (see docs/LESSONS.md 2026-12-09).
if [ "${SHIP_SNAPSHOT:-0}" != "1" ]; then
  mkdir -p /tmp/opencode
  SNAP_FILE="$(mktemp /tmp/opencode/ship-snapshot-XXXXXXXX.sh)"
  cp "${BASH_SOURCE[0]}" "${SNAP_FILE}"
  chmod +x "${SNAP_FILE}"
  SHIP_SNAPSHOT=1 SHIP_ROOT_DIR="${ROOT_DIR}" SNAP_FILE="${SNAP_FILE}" exec bash "${SNAP_FILE}" "$@"
fi
ROOT_DIR="${SHIP_ROOT_DIR}"
trap 'rm -f "${SNAP_FILE:-}"' EXIT
source "$ROOT_DIR/scripts/worktree.sh"
validate_target "$SHIP_TARGET"
LOG_DIR="${ROOT_DIR}/logs"
mkdir -p "${LOG_DIR}"
TS="$(date -u +%Y%m%dT%H%M%SZ)"
LOG_FILE="${LOG_DIR}/ship-${ISSUE_ID}-${SLUG}-${TS}.log"
REPORT_FILE="${LOG_DIR}/report-${ISSUE_ID}-${SLUG}-${TS}.md"
ln -sfn "${LOG_FILE}" "${LOG_DIR}/latest.log"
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

# Hard spend brakes (dispatch spend only; lead turns and local models are free).
# Daily cap from the authoritative OpenRouter API; monthly cap from the
# per-day snapshot accumulator in logs/monthly-spend.json (refreshed each run).
DAILY_BUDGET_USD="${DAILY_BUDGET_USD:-8.0}"
MONTHLY_BUDGET_USD="${MONTHLY_BUDGET_USD:-50.0}"
SPEND_SNAPSHOT="${LOG_DIR}/monthly-spend.json"
python3 - "${DAILY_BUDGET_USD}" "${MONTHLY_BUDGET_USD}" "${SPEND_SNAPSHOT}" << "PY"
import datetime, json, sys, urllib.request
from pathlib import Path

daily_cap, monthly_cap, snapshot_path = float(sys.argv[1]), float(sys.argv[2]), Path(sys.argv[3])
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
    print(f"=== [ship.sh] OpenRouter daily spend: ${used:.4f} / ${daily_cap:.2f} cap ===")
    if used >= daily_cap:
        print(f"ERROR: OpenRouter daily spend (${used:.4f}) reached DAILY_BUDGET_USD (${daily_cap:.2f}). Aborting.")
        sys.exit(1)

    # Monthly accumulator: keep the latest authoritative daily figure per UTC
    # day, then sum the current month. Days without a dispatch run are not
    # captured (lead-only days cost cents) — deliberately errs cheap, not blind.
    snapshots = {}
    if snapshot_path.exists():
        try:
            snapshots = json.loads(snapshot_path.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, OSError):
            snapshots = {}
    today = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%d")
    snapshots[today] = round(used, 4)
    month_prefix = today[:7]
    month_spend = sum(v for k, v in snapshots.items() if k.startswith(month_prefix))
    snapshot_path.write_text(json.dumps(snapshots, indent=2, sort_keys=True), encoding="utf-8")
    print(f"=== [ship.sh] OpenRouter month-to-date (dispatch days): ${month_spend:.2f} / ${monthly_cap:.2f} cap ===")
    if month_spend >= monthly_cap:
        print(f"ERROR: Monthly dispatch spend (${month_spend:.2f}) reached MONTHLY_BUDGET_USD (${monthly_cap:.2f}). Aborting.")
        sys.exit(1)
except SystemExit:
    raise
except Exception as e:
    print(f"WARN: Could not verify OpenRouter spend ({e}); continuing.")
PY

cd "${ROOT_DIR}"

# Guardrail: verify the dispatch toolchain up front so a bad CLI/flag cannot
# silently burn all attempts doing nothing (see docs/LESSONS.md 2026-12-09).
if ! command -v opencode >/dev/null 2>&1; then
  echo "ERROR: opencode CLI not found on PATH — dispatch would silently no-op. Aborting."
  exit 1
fi
if [ "${AGENT}" = "codex" ]; then
  if ! command -v codex >/dev/null 2>&1; then
    echo "ERROR: agent=codex but codex CLI not found. Aborting."
    exit 1
  fi
  if ! codex exec --help 2>&1 | grep -q -- "--dangerously-bypass-approvals-and-sandbox"; then
    echo "ERROR: installed codex CLI lacks --dangerously-bypass-approvals-and-sandbox. Aborting."
    exit 1
  fi
fi

if [[ "$SHIP_TARGET" == main ]]; then
  (
    flock -x 200
    require_clean_main
    git fetch origin main >/dev/null 2>&1 || true
    git merge --ff-only origin/main >/dev/null 2>&1 || true
  ) 200>"$(merge_lock main)"
fi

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
  local final_agent="$4"
  local end_epoch
  end_epoch="$(date +%s)"
  local dur=$((end_epoch - START_EPOCH))
  python3 - "$LEDGER_FILE" "$TS" "$ISSUE_ID" "$SLUG" "$final_agent" "$status" "$attempts" "$dur" "$commit_sha" "$LOG_FILE" "$REPORT_FILE" << "PY"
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
  if [ "${ACTIVE_AGENT}" != "codex" ]; then
    "${ROOT_DIR}/scripts/inspect-run.py" --dir "${WT_DIR}" --out "${REPORT_FILE}" || true
    if [ -f "${REPORT_FILE}" ]; then
      ln -sfn "${REPORT_FILE}" "${LOG_DIR}/latest-report.md"
    fi
  fi
}

escalate_agent() {
  local current="$1"
  case "${current}" in
    builder-cheap)
      echo "codex"
      ;;
    builder)
      if command -v codex >/dev/null 2>&1; then echo "codex"; else echo "builder"; fi
      ;;
    *)
      echo "${current}"
      ;;
  esac
}

INITIAL_PROMPT="You are executing Issue #${ISSUE_ID} (${SLUG}) inside an isolated Git worktree.

Rules:
- Read AGENTS.md and load only the skills named in the spec below.
- Write Godot 4.4.1 GDScript with strict static typing and follow Call Down / Signal Up.
- Fix root causes cleanly (no band-aid hacks, gdlint:disable, or comment spam).
- Use ./scripts/fmt.sh to format GDScript and ./scripts/qa.sh to verify Stage 1 + Stage 2.
- Stop-on-Green: Once ./scripts/qa.sh exits 0 and all spec requirements are implemented, immediately output a concise summary and STOP. Do NOT write throwaway /tmp verification scripts.
- Do NOT run git commit or git push — ship.sh handles committing, merging, and pushing after QA passes.
- The spec is complete and self-contained — budget your steps for implementation, minimal exploration.
- Never modify, refactor, or restyle any file outside the spec's scope. If a change outside it seems necessary, note it in your summary instead of making it.
- Every gameplay code change ships with its test in the same run (ship.sh rejects gameplay diffs with no test delta).

Spec:
${SPEC_TEXT}"

QA_PASSED=0
QA_LOG=""
ATTEMPTS_USED=0
ACTIVE_AGENT="${AGENT}"

# Reasoning chains inflate the prompt snowball every step; only senior
# escalations need them (see docs/MODEL_ROUTING.md).
thinking_flags_for() {
  case "$1" in
    builder) echo "--thinking" ;;
    *) echo "" ;;
  esac
}

for ATTEMPT in $(seq 1 "${MAX_ATTEMPTS}"); do
  ATTEMPTS_USED="${ATTEMPT}"
  if [ "${ATTEMPT}" -gt 1 ]; then
    NEXT_AGENT="$(escalate_agent "${ACTIVE_AGENT}")"
    if [ "${NEXT_AGENT}" != "${ACTIVE_AGENT}" ]; then
      echo "=== [ship.sh] Auto-escalating ${ACTIVE_AGENT} -> ${NEXT_AGENT} to prevent thrashing ==="
      ACTIVE_AGENT="${NEXT_AGENT}"
    fi
  fi

  echo ""
  echo "=== [ship.sh] Attempt ${ATTEMPT}/${MAX_ATTEMPTS}: running agent=${ACTIVE_AGENT} ==="
  if [ "${ACTIVE_AGENT}" = "codex" ]; then
    if [ "${ATTEMPT}" -eq 1 ]; then
      set +e
      (cd "${WT_DIR}" && codex exec --dangerously-bypass-approvals-and-sandbox "${INITIAL_PROMPT}" < /dev/null)
      AGENT_RC=$?
      set -e
      echo "=== [ship.sh] agent exit code: ${AGENT_RC} ==="
    else
      TAIL_LOG="$(tail -n 120 "${QA_LOG}")"
      FIX_PROMPT="QA failed on attempt $((ATTEMPT - 1))/${MAX_ATTEMPTS}. First run git status --porcelain and git diff in the worktree to see what is already implemented from earlier attempts — complete or repair only what remains, never redo finished work (an earlier agent may have been truncated mid-edit). Then fix the root cause cleanly (no band-aids), use ./scripts/fmt.sh if formatting fails, re-run ./scripts/qa.sh until green, and STOP immediately once ./scripts/qa.sh passes. Do NOT run git commit or git push.

Failing QA output (last 120 lines):
${TAIL_LOG}"
      set +e
      (cd "${WT_DIR}" && codex exec --dangerously-bypass-approvals-and-sandbox "${FIX_PROMPT}" < /dev/null)
      AGENT_RC=$?
      set -e
      echo "=== [ship.sh] agent exit code: ${AGENT_RC} ==="
    fi
  elif [ "${ATTEMPT}" -eq 1 ]; then
    set +e
      (cd "${WT_DIR}" && opencode run --standalone --archived --agent "${ACTIVE_AGENT}" --auto $(thinking_flags_for "${ACTIVE_AGENT}") --title "Issue #${ISSUE_ID}: ${SLUG}" "${INITIAL_PROMPT}" < /dev/null)
      AGENT_RC=$?
      set -e
      echo "=== [ship.sh] agent exit code: ${AGENT_RC} ==="
  else
    TAIL_LOG="$(tail -n 120 "${QA_LOG}")"
    FIX_PROMPT="QA failed on attempt $((ATTEMPT - 1))/${MAX_ATTEMPTS}. First run git status --porcelain and git diff in the worktree to see what is already implemented from earlier attempts — complete or repair only what remains, never redo finished work (an earlier agent may have been truncated mid-edit). Then fix the root cause cleanly (no band-aids), use ./scripts/fmt.sh if formatting fails, re-run ./scripts/qa.sh until green, and STOP immediately once ./scripts/qa.sh passes. Do NOT run git commit or git push.

Failing QA output (last 120 lines):
${TAIL_LOG}"
    set +e
      (cd "${WT_DIR}" && opencode run --standalone --archived --agent "${ACTIVE_AGENT}" --auto $(thinking_flags_for "${ACTIVE_AGENT}") --title "Issue #${ISSUE_ID}: ${SLUG} (fix ${ATTEMPT})" "${FIX_PROMPT}" < /dev/null)
      AGENT_RC=$?
      set -e
      echo "=== [ship.sh] agent exit code: ${AGENT_RC} ==="
  fi

  if [ -z "$(git -C "${WT_DIR}" status --porcelain)" ]; then
    NEXT_ON_CRASH="$(escalate_agent "${ACTIVE_AGENT}")"
    if [ "${ATTEMPT}" -lt "${MAX_ATTEMPTS}" ] && [ "${NEXT_ON_CRASH}" != "${ACTIVE_AGENT}" ]; then
      echo "WARN: No file changes from ${ACTIVE_AGENT} — skipping QA and escalating to ${NEXT_ON_CRASH} on next attempt."
      LAST_QA_OUTPUT="Previous agent (${ACTIVE_AGENT}) produced no file changes; implement the spec cleanly from scratch."
      continue
    fi
    echo "ERROR: No file changes in ${WT_DIR} — the agent likely crashed (bad CLI flag or zero steps). Aborting without burning QA attempts."
    record_ledger "agent-crash" "${ATTEMPTS_USED}" "" "${ACTIVE_AGENT}"
    exit 1
  fi

  if [ "${ALLOW_QA_EDIT:-0}" != "1" ]; then
    for LOCKED in scripts/qa.sh scripts/fmt.sh .forgejo/workflows; do
      if ! git -C "${WT_DIR}" diff --quiet -- "${LOCKED}" 2>/dev/null; then
        echo "WARN: Reverting unauthorized builder edit to ${LOCKED} (set ALLOW_QA_EDIT=1 to override)."
        git -C "${WT_DIR}" checkout -- "${LOCKED}" || true
      fi
    done
  fi
  "${ROOT_DIR}/scripts/control-hook.sh" step "${CTRL_JOB_ID:-}" "Format" 50 || true
  echo "=== [ship.sh] Auto-format (fmt.sh) before QA ==="
  set +e
  bash "${WT_DIR}/scripts/fmt.sh" >/dev/null 2>&1
  FMT_RC=$?
  set -e
  if [ "${FMT_RC}" -ne 0 ]; then
    echo "WARN: fmt.sh exited ${FMT_RC}; continuing to QA for a full diagnostic."
  fi

  QA_LOG="${LOG_DIR}/qa-${ISSUE_ID}-attempt-${ATTEMPT}-${TS}.log"
  echo ""
  "${ROOT_DIR}/scripts/control-hook.sh" step "${CTRL_JOB_ID:-}" "QA (Attempt ${ATTEMPT}/${MAX_ATTEMPTS})" 70 || true
  echo "=== [ship.sh] Running ${WT_DIR}/scripts/qa.sh (attempt ${ATTEMPT}) ==="
  set +e
  "${WT_DIR}/scripts/qa.sh" 2>&1 | tee "${QA_LOG}"
  QA_RC="${PIPESTATUS[0]}"
  set -e

  if [ "${QA_RC}" -eq 0 ]; then
    GAMEPLAY_CHANGED="$(git -C "${WT_DIR}" status --porcelain | awk '{print $2}' | grep -E '^godot/(core|gameplay|ui)/.*\.gd$' || true)"
    TESTS_CHANGED="$(git -C "${WT_DIR}" status --porcelain | awk '{print $2}' | grep -E '^godot/tests/' || true)"
    if [ -n "${GAMEPLAY_CHANGED}" ] && [ -z "${TESTS_CHANGED}" ]; then
      echo "ERROR: Test-delta gate — gameplay code changed but no tests under godot/tests/. Aborting merge."
      exit 1
    fi
    VISUAL_CHANGED="$(git -C "${WT_DIR}" status --porcelain | awk '{print $2}' | grep -E '^godot/(scenes|ui|assets|gameplay/player|gameplay/weapons)/|^godot/project\.godot$' || true)"
    if [ -n "${VISUAL_CHANGED}" ] && [ -x "${WT_DIR}/scripts/snap.sh" ]; then
      echo "=== [ship.sh] Visual files changed — running Stage 3 Visual QA (snap.sh + muse-ember) ==="
      SNAP_OUT="${LOG_DIR}/snap-${ISSUE_ID}-${SLUG}-${TS}"
      set +e
      "${WT_DIR}/scripts/snap.sh" "${SNAP_OUT}" 2>&1 | tee -a "${QA_LOG}"
      SNAP_RC="${PIPESTATUS[0]}"
      if [ "${SNAP_RC}" -eq 0 ] && [ -x "${WT_DIR}/scripts/visual-qa.py" ]; then
        ln -sfn "${SNAP_OUT}" "${LOG_DIR}/snap-latest"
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
    "${ROOT_DIR}/scripts/control-hook.sh" step "${CTRL_JOB_ID:-}" "Review" 85 || true
    echo "=== [ship.sh] QA PASSED on attempt ${ATTEMPT}! ==="
    break
  fi
  echo "=== [ship.sh] QA FAILED (exit ${QA_RC}) on attempt ${ATTEMPT}/${MAX_ATTEMPTS} ==="
done

generate_report

if [ "${QA_PASSED}" -ne 1 ]; then
  echo "=== [ship.sh] ESCALATED: Failed ${MAX_ATTEMPTS} QA attempts. Worktree preserved at ${WT_DIR} for lead review. ==="
  record_ledger "escalated" "${ATTEMPTS_USED}" "" "${ACTIVE_AGENT}"
  exit 1
fi

echo "=== [ship.sh] Running fast Anti-Bandaid Diff Review (lint) ==="
DIFF_TEXT="$(git -C "${WT_DIR}" diff "$(git -C "${WT_DIR}" merge-base HEAD "$SHIP_TARGET")" | sed -n '1,350p')"
if [ -n "${DIFF_TEXT}" ]; then
  REVIEW_OUT="$( (cd "${WT_DIR}" && opencode run --standalone --archived --agent lint --auto "Inspect this git diff ONLY for: (1) band-aid workarounds/special-case hacks instead of fixing root causes, (2) duplicated logic that should share a helper, or (3) unnecessary/noisy comments. If clean, reply ONLY: CLEAN. If you find a real band-aid or duplication, reply: REJECT: <1-sentence reason>.

${DIFF_TEXT}" < /dev/null) 2>/dev/null || true )"
  echo "${REVIEW_OUT}"
  if echo "${REVIEW_OUT}" | grep -q "^REJECT:"; then
    echo "=== [ship.sh] Diff Review flagged band-aid/duplication; running one clean refactor pass ==="
    if [ "${ACTIVE_AGENT}" = "codex" ]; then
      (cd "${WT_DIR}" && codex exec --dangerously-bypass-approvals-and-sandbox "Refactor to fix this review finding cleanly (no band-aids), then re-run ./scripts/qa.sh:
${REVIEW_OUT}" < /dev/null) || true
    else
      (cd "${WT_DIR}" && opencode run --standalone --archived --agent "${ACTIVE_AGENT}" --auto $(thinking_flags_for "${ACTIVE_AGENT}") "Refactor to fix this review finding cleanly (no band-aids), then re-run ./scripts/qa.sh:
${REVIEW_OUT}" < /dev/null) || true
    fi
    "${WT_DIR}/scripts/qa.sh"
  fi
fi

echo ""
echo "=== [ship.sh] Committing worktree, squash-merging to $SHIP_TARGET, and pushing ==="
git -C "${WT_DIR}" add -A
git -C "${WT_DIR}" commit -m "feat(issue-${ISSUE_ID}): ${SLUG}"

merge_ticket() {
  pull_target "$SHIP_TARGET"
  if ! git merge --squash "$BRANCH"; then
    git reset --merge
    exit 42
  fi
  git commit -m "feat(issue-${ISSUE_ID}): ${SLUG}"
  if ! GIT_TERMINAL_PROMPT=0 git push origin "$SHIP_TARGET"; then
    [[ "$SHIP_TARGET" == main ]] || exit 1
    echo "WARN: Forgejo origin unreachable, continuing to GitHub fallback"
  fi
  if git remote get-url github >/dev/null 2>&1; then
    git push github "$SHIP_TARGET" || echo "WARN: github mirror push failed"
  fi
  git rev-parse --short HEAD >&3
}

attempt_locked_merge() (
  set -e
  flock -x 200
  cd "$ROOT_DIR"
  if [[ "$SHIP_TARGET" == main ]]; then
    require_clean_main
    merge_ticket
  else
    with_feature_checkout "$SHIP_TARGET" merge_ticket
  fi
) 200>"$(merge_lock "$SHIP_TARGET")" 3>&1 >&2

set +e
"${ROOT_DIR}/scripts/control-hook.sh" step "${CTRL_JOB_ID:-}" "Merge" 95 || true
COMMIT_SHA="$(attempt_locked_merge)"
MERGE_RC=$?
set -e

if [ "${MERGE_RC}" -eq 42 ]; then
  echo "=== [ship.sh] Merge conflict with latest $SHIP_TARGET; attempting clean rebase + re-QA ==="
  if ! git -C "${WT_DIR}" rebase "$SHIP_TARGET"; then
    git -C "${WT_DIR}" rebase --abort || true
    echo "=== [ship.sh] CONFLICT: Rebase failed; preserving worktree ${WT_DIR} for lead review ==="
    record_ledger "conflict" "${ATTEMPTS_USED}" "" "${ACTIVE_AGENT}"
    exit 1
  fi
  "${WT_DIR}/scripts/qa.sh"
  COMMIT_SHA="$(attempt_locked_merge)"
elif [ "${MERGE_RC}" -ne 0 ]; then
  exit "${MERGE_RC}"
fi

"${ROOT_DIR}/scripts/worktree.sh" clean "${ISSUE_ID}"
git -C "${ROOT_DIR}" branch -D "${BRANCH}"

record_ledger "shipped" "${ATTEMPTS_USED}" "${COMMIT_SHA}" "${ACTIVE_AGENT}"
if [ -x "${ROOT_DIR}/scripts/forgejo-issue.sh" ]; then
  delivery="Integrated into $SHIP_TARGET."
  if [[ "$SHIP_TARGET" == main ]]; then delivery="Forgejo CI is building & delivering to itch.io."; fi
  "${ROOT_DIR}/scripts/forgejo-issue.sh" close "${ISSUE_ID}" "Shipped in commit ${COMMIT_SHA} (agent: ${ACTIVE_AGENT}, attempts: ${ATTEMPTS_USED}). $delivery" || true
fi
echo "=== [ship.sh] SHIPPED ${COMMIT_SHA} to $SHIP_TARGET! Report: ${REPORT_FILE} ==="
