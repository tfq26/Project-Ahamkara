---
description: Plan and ship the next parallel wave (or an entire milestone with "goal")
agent: lead
---
Read `docs/ROADMAP.md` and check open Forgejo issues (`./scripts/forgejo-issue.sh list` or `curl` Forgejo API) plus `logs/runs.jsonl` summary.

Argument: `$ARGUMENTS`

Mode selection:
- If `$ARGUMENTS` contains `goal`: run in **Milestone Goal Mode** for the target milestone (or the current active milestone in `docs/ROADMAP.md` if none is specified). Loop wave-by-wave until every item in that single milestone is shipped, then stop and notify.
- Otherwise: run **Single Wave Mode** (plan and ship 1 wave of 2-3 independent tickets, then stop).

For each wave:
1. Pick 2-3 independent, non-overlapping items from the target milestone (avoid touching the same scene/script in parallel).
2. Create/update Forgejo issues and write concise specs in `/tmp/spec-<id>.md`.
3. Route each ticket deliberately:
   - small/.tres/test/HUD tweaks -> `builder-cheap`
   - standard gameplay features -> `builder`
   - complex multiplayer/state-machine work -> `codex`
4. Run `./scripts/ship-wave.sh` with `<id>:<agent>` pairs.
5. After the wave finishes, run `./scripts/retro.sh`.
6. Stop immediately (and run `./scripts/notify.sh` with the status) if:
   - Any ticket fails after `codex` escalation,
   - `DAILY_BUDGET_USD` is reached, or
   - The target milestone is complete.
Do NOT start the next milestone without user playtest approval.
