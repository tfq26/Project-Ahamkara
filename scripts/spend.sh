#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
set -a
[ -f "${ROOT_DIR}/.env" ] && source "${ROOT_DIR}/.env"
set +a

python3 - "${ROOT_DIR}/logs/runs.jsonl" << "PY"
import json, os, sys, urllib.request
from collections import defaultdict
from pathlib import Path

key = os.environ.get("OPENROUTER_API_KEY", "")
if not key:
    auth_file = Path.home() / ".local/share/opencode/auth.json"
    if auth_file.exists():
        try:
            auth = json.loads(auth_file.read_text())
            key = auth.get("openrouter", {}).get("key", "") or auth.get("openrouter", {}).get("apiKey", "")
        except Exception:
            pass
if key:
    req = urllib.request.Request(
        "https://openrouter.ai/api/v1/key",
        headers={"Authorization": f"Bearer {key}"},
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as r:
            d = json.loads(r.read()).get("data", {})
        print("=== OPENROUTER LIVE SPEND ===")
        print(f"  Today     : ${float(d.get('usage_daily', 0) or 0):.4f}")
        print(f"  This Week : ${float(d.get('usage_weekly', 0) or 0):.4f}")
        print(f"  This Month: ${float(d.get('usage_monthly', 0) or 0):.4f}")
        rem = d.get("limit_remaining")
        if rem is not None:
            print(f"  Remaining : ${float(rem):.4f} (limit ${float(d.get('limit', 0) or 0):.2f})")
    except Exception as e:
        print(f"OpenRouter /key check failed: {e}")
else:
    print("OPENROUTER_API_KEY not set (skipped live API check).")

runs_path = Path(sys.argv[1])
if runs_path.exists():
    stats = defaultdict(lambda: {"total": 0, "shipped": 0, "att1": 0, "dur": 0, "cost": 0.0})
    for line in runs_path.read_text().splitlines():
        if not line.strip():
            continue
        row = json.loads(line)
        ag = row.get("agent", "unknown")
        st = stats[ag]
        st["total"] += 1
        if row.get("status") == "shipped":
            st["shipped"] += 1
            if row.get("attempts") == 1:
                st["att1"] += 1
        st["dur"] += int(row.get("duration_sec", 0) or 0)
        st["cost"] += float(row.get("cost_usd", 0) or 0)
    print("\n=== RUNS BY AGENT ===")
    for ag, st in sorted(stats.items()):
        avg = st["dur"] // st["total"] if st["total"] else 0
        cost_str = f" | logged=${st['cost']:.3f}" if st["cost"] > 0 else ""
        print(f"  {ag:15s}: {st['shipped']}/{st['total']} shipped ({st['att1']} on att-1) | avg {avg}s{cost_str}")
PY
