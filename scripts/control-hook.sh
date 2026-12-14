#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
set -a; [ -f "${ROOT_DIR}/.env" ] && source "${ROOT_DIR}/.env"; set +a
CTRL="${AHAMKARA_CONTROL_URL:-}"
[ -z "$CTRL" ] && exit 0

case "${1:-}" in
  check)
    MODE=$(curl -fsS --max-time 2 "${CTRL}/control" 2>/dev/null | python3 -c 'import sys,json; print(json.load(sys.stdin).get("mode","auto"))' 2>/dev/null || echo "auto")
    echo "$MODE"
    ;;
  start)
    JOB_ID="$2"; ISSUE_ID="$3"; SLUG="$4"; AGENT="$5"
    curl -fsS --max-time 2 -X POST "${CTRL}/jobs/start" -H "Content-Type: application/json" \
      -d "{\"job_id\":\"${JOB_ID}\",\"issue_id\":\"${ISSUE_ID}\",\"slug\":\"${SLUG}\",\"agent\":\"${AGENT}\"}" >/dev/null 2>&1 || true
    ;;
  watch)
    JOB_ID="$2"; TARGET_PID="$3"
    while kill -0 "$TARGET_PID" 2>/dev/null; do
      ABORT=$(curl -fsS --max-time 2 "${CTRL}/jobs/status?id=${JOB_ID}" 2>/dev/null | python3 -c 'import sys,json; print("1" if json.load(sys.stdin).get("abort") else "0")' 2>/dev/null || echo "0")
      if [ "$ABORT" = "1" ]; then
        echo "=== [control-hook] Remote Stop/Paused received; terminating ship.sh (PID $TARGET_PID) ===" >&2
        pkill -TERM -P "$TARGET_PID" 2>/dev/null || true
        kill -TERM "$TARGET_PID" 2>/dev/null || true
        exit 0
      fi
      sleep 8
    done
    ;;
  finish)
    JOB_ID="$2"; ISSUE_ID="$3"; SLUG="$4"; AGENT="$5"; RC="$6"
    curl -fsS --max-time 2 -X POST "${CTRL}/jobs/finish" -H "Content-Type: application/json" \
      -d "{\"job_id\":\"${JOB_ID}\",\"issue_id\":\"${ISSUE_ID}\",\"slug\":\"${SLUG}\",\"agent\":\"${AGENT}\",\"rc\":${RC}}" >/dev/null 2>&1 || true
    ;;
esac
