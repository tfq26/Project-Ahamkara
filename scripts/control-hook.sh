#!/usr/bin/env bash
# Fail-open OpenMonitor Tasks hook for Project Ahamkara.
set -uo pipefail

RAW_URL="${OPENMONITOR_URL:-${AHAMKARA_CONTROL_URL:-http://100.127.143.71:9099}}"
BASE_URL="${RAW_URL%/}"
BASE_URL="${BASE_URL%/api}"

if [ -z "$BASE_URL" ]; then
  if [ "${1:-}" = "check" ]; then
    printf 'auto
'
  fi
  exit 0
fi

cmd="${1:-}"
shift || true

post_json() {
  local endpoint="$1"
  local payload="$2"
  curl -fsS --max-time 2     -X POST "${BASE_URL}${endpoint}"     -H "Content-Type: application/json"     -d "$payload" >/dev/null 2>&1 || true
}

case "$cmd" in
  check)
    body="$(curl -fsS --max-time 2 "${BASE_URL}/control" 2>/dev/null || true)"
    if [ -n "$body" ]; then
      python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(d.get("effective_mode", d.get("mode", "auto")))' "$body" 2>/dev/null || printf 'auto
'
    else
      printf 'auto
'
    fi
    ;;

  start)
    job_id="${1:-}"; issue_id="${2:-}"; slug="${3:-}"; agent="${4:-}"
    step="${5:-Init}"; pct="${6:-10}"
    [ -n "$job_id" ] || exit 0
    payload="$(python3 -c '
import json, sys
print(json.dumps({"job_id":sys.argv[1],"issue_id":sys.argv[2],"slug":sys.argv[3],"agent":sys.argv[4],"step":sys.argv[5],"pct":int(float(sys.argv[6]))}))
' "$job_id" "$issue_id" "$slug" "$agent" "$step" "$pct")"
    post_json "/jobs/start" "$payload"
    ;;

  step)
    job_id="${1:-}"; label="${2:-}"; pct="${3:-0}"
    [ -n "$job_id" ] || exit 0
    payload="$(python3 -c '
import json, sys
print(json.dumps({"job_id":sys.argv[1],"step":sys.argv[2],"pct":int(float(sys.argv[3]))}))
' "$job_id" "$label" "$pct")"
    post_json "/jobs/step" "$payload"
    ;;

  watch)
    job_id="${1:-}"; target_pid="${2:-}"; interval="${3:-5}"
    [ -n "$job_id" ] && [ -n "$target_pid" ] || exit 0
    while kill -0 "$target_pid" 2>/dev/null; do
      body="$(curl -fsS --max-time 2 "${BASE_URL}/jobs/status?id=${job_id}" 2>/dev/null || true)"
      if [ -n "$body" ]; then
        should_abort="$(python3 -c 'import json,sys; print("1" if json.loads(sys.argv[1]).get("abort") else "0")' "$body" 2>/dev/null || echo 0)"
        if [ "$should_abort" = "1" ]; then
          kill -TERM "$target_pid" 2>/dev/null || true
          sleep 5
          kill -KILL "$target_pid" 2>/dev/null || true
          exit 0
        fi
      fi
      sleep "$interval"
    done
    ;;

  finish)
    job_id="${1:-}"; issue_id="${2:-}"; slug="${3:-}"; agent="${4:-}"
    rc="${5:-1}"; reason="${6:-}"; attempts="${7:-0}"; duration_sec="${8:-0}"
    [ -n "$job_id" ] || exit 0
    payload="$(python3 -c '
import json, sys
rc = int(sys.argv[5])
reason = sys.argv[6] or ("success" if rc == 0 else f"exit-{rc}")
print(json.dumps({"job_id":sys.argv[1],"issue_id":sys.argv[2],"slug":sys.argv[3],"agent":sys.argv[4],"rc":rc,"reason":reason,"attempts":int(float(sys.argv[7] or 0)),"duration_sec":int(float(sys.argv[8] or 0))}))
' "$job_id" "$issue_id" "$slug" "$agent" "$rc" "$reason" "$attempts" "$duration_sec")"
    post_json "/jobs/finish" "$payload"
    ;;

  dismiss)
    job_id="${1:-}"
    [ -n "$job_id" ] || exit 0
    payload="$(python3 -c 'import json,sys; print(json.dumps({"job_id":sys.argv[1]}))' "$job_id")"
    post_json "/jobs/dismiss" "$payload"
    ;;
esac
