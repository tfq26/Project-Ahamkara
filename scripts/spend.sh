#!/usr/bin/env bash
# Quick OpenRouter spend status: live daily figure vs cap + month-to-date.
set -euo pipefail
DAILY_CAP="${DAILY_BUDGET_USD:-8.0}"
MONTHLY_CAP="${MONTHLY_BUDGET_USD:-50.0}"
SNAPSHOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/logs/monthly-spend.json"

python3 - "${DAILY_CAP}" "${MONTHLY_CAP}" "${SNAPSHOT}" <<'PY'
import datetime, json, sys, urllib.request
from pathlib import Path

daily_cap, monthly_cap = float(sys.argv[1]), float(sys.argv[2])
snap_path = Path(sys.argv[3])
auth_path = Path.home() / ".local/share/opencode/auth.json"
key = ""
if auth_path.exists():
    auth = json.loads(auth_path.read_text(encoding="utf-8"))
    key = (auth.get("openrouter") or {}).get("key") or (auth.get("openrouter") or {}).get("apiKey") or ""

live = None
if key:
    try:
        req = urllib.request.Request(
            "https://openrouter.ai/api/v1/key", headers={"Authorization": f"Bearer {key}"}
        )
        with urllib.request.urlopen(req, timeout=10) as r:
            live = float(json.loads(r.read().decode("utf-8")).get("data", {}).get("usage_daily") or 0.0)
    except Exception as e:
        print(f"WARN: live daily figure unavailable ({e})")

month_prefix = datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m")
month_spend = 0.0
per_day = {}
if snap_path.exists():
    try:
        per_day = {
            k: v
            for k, v in json.loads(snap_path.read_text(encoding="utf-8")).items()
            if k.startswith(month_prefix)
        }
        month_spend = sum(per_day.values())
    except (json.JSONDecodeError, OSError):
        pass

print("=== OpenRouter spend ===")
if live is not None:
    print(f"Today (live):     ${live:.2f} / ${daily_cap:.2f} daily cap")
if per_day:
    for day in sorted(per_day):
        print(f"  {day}: ${per_day[day]:.2f}")
print(f"Month-to-date:    ${month_spend:.2f} / {monthly_cap:.2f} monthly cap")
remaining = max(monthly_cap - month_spend, 0.0)
print(f"Monthly headroom: ${remaining:.2f} (dispatch spend only; lead + local are free)")
PY
