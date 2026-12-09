#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${ROOT_DIR}/.env"
if [ -f "${ENV_FILE}" ]; then
  set -a
  # shellcheck disable=SC1090
  source "${ENV_FILE}"
  set +a
fi

TOKEN="${FORGEJO_API_TOKEN:-${FORGEJO_TOKEN:-}}"
if [ -z "${TOKEN}" ]; then
  echo "ERROR: FORGEJO_API_TOKEN is not set in ${ENV_FILE} or environment." >&2
  exit 1
fi

export FORGEJO_RESOLVED_TOKEN="${TOKEN}"
export FORGEJO_API_BASE="${FORGEJO_API_BASE:-https://git.2helix.org/api/v1}"
export FORGEJO_REPO="${FORGEJO_REPO:-taufeeq26/Project-Ahamkara}"

python3 - "$@" << 'PY'
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path

BASE = os.environ["FORGEJO_API_BASE"].rstrip("/")
REPO = os.environ["FORGEJO_REPO"]
TOKEN = os.environ["FORGEJO_RESOLVED_TOKEN"]

def api(method: str, path: str, payload: dict | None = None):
    url = f"{BASE}/repos/{REPO}{path}"
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {
        "Authorization": f"token {TOKEN}",
        "User-Agent": "Ahamkara-Forgejo-CLI/1.0",
        "Accept": "application/json",
    }
    if data is not None:
        headers["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=15) as resp:
            raw = resp.read().decode("utf-8")
            return json.loads(raw) if raw.strip() else {}
    except urllib.error.HTTPError as e:
        body = e.read().decode("utf-8", errors="replace")
        print(f"Forgejo API error {e.code} on {method} {path}: {body}", file=sys.stderr)
        sys.exit(1)

args = sys.argv[1:]
cmd = args[0] if args else "help"

if cmd == "list":
    state = args[1] if len(args) > 1 else "open"
    items = api("GET", f"/issues?state={state}&limit=50")
    if not items:
        print(f"No {state} issues.")
    for it in items:
        if "pull_request" in it and it["pull_request"]:
            continue
        print(f"#{it['number']} [{it['state']}] {it['title']}")
elif cmd == "view":
    num = args[1]
    it = api("GET", f"/issues/{num}")
    print(f"#{it['number']} [{it['state']}] {it['title']}\nURL: {it.get('html_url', '')}\n\n{it.get('body', '')}")
elif cmd == "create":
    title = args[1]
    body_arg = args[2] if len(args) > 2 else ""
    body = Path(body_arg).read_text(encoding="utf-8") if body_arg and Path(body_arg).is_file() else body_arg
    it = api("POST", "/issues", {"title": title, "body": body})
    print(f"Created issue #{it['number']}: {it.get('html_url', '')}")
elif cmd == "comment":
    num = args[1]
    text = args[2]
    body = Path(text).read_text(encoding="utf-8") if Path(text).is_file() else text
    api("POST", f"/issues/{num}/comments", {"body": body})
    print(f"Commented on issue #{num}")
elif cmd == "close":
    num = args[1]
    if len(args) > 2 and args[2]:
        api("POST", f"/issues/{num}/comments", {"body": args[2]})
    api("PATCH", f"/issues/{num}", {"state": "closed"})
    print(f"Closed issue #{num}")
else:
    print("Usage: forgejo-issue.sh <list [open|closed|all] | view <id> | create <title> <body-or-file> | comment <id> <text> | close <id> [comment]>")
    sys.exit(1)
PY
