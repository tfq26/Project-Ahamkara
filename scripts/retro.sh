#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

SCORECARD="$(python3 - << 'PY'
import json
from collections import defaultdict
from pathlib import Path

ledger = Path("logs/runs.jsonl")
if not ledger.exists():
    print("No runs recorded yet.")
    raise SystemExit(0)

stats = defaultdict(lambda: {"total": 0, "shipped": 0, "first_try": 0, "dur": 0})
for line in ledger.read_text(encoding="utf-8").splitlines():
    if not line.strip():
        continue
    r = json.loads(line)
    a = r.get("agent", "unknown")
    stats[a]["total"] += 1
    stats[a]["dur"] += int(r.get("duration_sec", 0))
    if r.get("status") == "shipped":
        stats[a]["shipped"] += 1
        if int(r.get("attempts", 0)) == 1:
            stats[a]["first_try"] += 1

for a, s in sorted(stats.items()):
    avg_s = s["dur"] // max(1, s["total"])
    print(f"- {a}: {s['shipped']}/{s['total']} shipped ({s['first_try']} on attempt 1), avg {avg_s}s")
PY
)"

RUNS="$(tail -n 20 logs/runs.jsonl 2>/dev/null || echo 'No runs recorded yet.')"
LATEST_REPORT="$(head -n 120 logs/latest-report.md 2>/dev/null || echo 'No report yet.')"
LESSONS="$(tail -n 60 docs/LESSONS.md 2>/dev/null || true)"

PROMPT="Run our weekly Retro & Prune pass using .agents/skills/agent-learn-and-ratchet/SKILL.md.
Do NOT read raw logs/ship-*.log files — use only the pre-digested scorecard and summary below.
Review the Agent Tier Scorecard, recent runs, friction flags, and lessons below.
1. Propose AT MOST 3 concrete upgrades (e.g., 1 CI check, 1 SKILL.md edit, 1 obsolete rule to prune).
2. Recommend any Senior/Mid/Junior model promotions or demotions based on 1st-attempt pass rates.

Agent Tier Scorecard:
${SCORECARD}

Recent logs/runs.jsonl:
${RUNS}

Latest run report excerpt:
${LATEST_REPORT}

Recent docs/LESSONS.md:
${LESSONS}"

opencode run --agent lead "${PROMPT}" < /dev/null
