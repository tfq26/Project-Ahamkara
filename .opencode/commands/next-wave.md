---
description: Batch-plan disjoint multi-track issues and ship parallel waves (add "goal" for full milestone)
agent: lead
---
Read `docs/ROADMAP.md` and check open Forgejo issues (`./scripts/forgejo-issue.sh list`) plus `logs/runs.jsonl`.

Argument: `$ARGUMENTS`

Mode selection:
- If `$ARGUMENTS` contains `goal`: **Milestone Goal Mode** — loop wave-by-wave until the target milestone in `docs/ROADMAP.md` is complete (or a blocker/`DAILY_BUDGET_USD` hits).
- Otherwise: **Single Wave Mode** — plan and ship 1 multi-track parallel wave, then stop.

Planning & Dispatch Rules:
1. **Batch-create disjoint Forgejo issues upfront** before launching workers. Split work into 3–4 non-overlapping tracks with explicit file/folder ownership so worktrees merge cleanly:
   - Track A (Gameplay / Player / Weapons): e.g. `godot/gameplay/player/`, `weapons/` -> `codex`
   - Track B (Map / Greybox / Lighting): e.g. `godot/scenes/maps/`, `godot/data/maps/` -> `builder-v4pro` (or `builder-fast` once configured)
   - Track C (Enemies / AI / Boss): e.g. `godot/gameplay/ai/`, `godot/data/enemies/` -> `codex` or `builder-v4pro`
   - Track D (Data / HUD / GUT Tests / Docs): e.g. `godot/data/`, `godot/ui/`, `godot/tests/unit/` -> `builder-cheap`
2. Run `scout` first so every `/tmp/spec-<id>.md` has exact `file:line` targets and an explicit `owns:` / `do-not-touch:` list.
3. Dispatch all tracks together with `./scripts/ship-wave.sh <id1>:<agent1> <id2>:<agent2> ...`.
4. Run `./scripts/retro.sh` after each wave. Stop immediately and ping Discord if any ticket fails after `codex` escalation, `DAILY_BUDGET_USD` is hit, or the target milestone is complete.
