---
description: Summarize recent ship runs, failure patterns, and latest QA reports
agent: lead
---
Run a quick read-only summary (do not edit code):
1. Summarize the last 15 entries in `logs/runs.jsonl` (shipped vs failed, attempt-1 rate, average duration, by agent).
2. For any failed/crashed runs in the last 10 entries, read only the last 30 lines of their `log_file` / `report_file` to state the exact root cause.
3. List open Forgejo issues (`./scripts/forgejo-issue.sh list`) and give a concise 5–10 bullet status + recommended next step.
