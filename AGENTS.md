# Ahamkara — Godot 4.4.1 Agent Constitution

## Pinned Stack
- **Engine:** Godot `4.4.1` (Forward+ desktop, Compatibility web). Never generate Godot 3 APIs.
- **Language:** 100% GDScript with **strict static typing** (`var x: int = 0`, `func foo() -> void:`).
- **Multiplayer Target:** Headless Godot 4 Dedicated Server (60 Hz) + Netfox (Pass 2); `Wish` Rust service later.
- **Work Tracking:** Forgejo Issues is the single source of truth. No markdown TODO lists.

## Non-Negotiable Architecture Rules
1. **Call Down, Signal Up:** Parents call typed methods on children; children emit typed signals upward. Never use `get_parent().get_parent()`.
2. **Systems vs. Data:** Generic logic lives in `.gd` scripts; tuning lives in validated `.tres` `Resource` files under `godot/data/`.
3. **Text-Only Scenes:** Save `.tscn` and `.tres` as text. Keep scenes small and modular.
4. **Skill Loading Rule:** Load **only** the 1–2 `.agents/skills/<name>/SKILL.md` files tagged on the active issue.

## Session Protocol (Context Engineering)
- Session start: read `docs/STATE.md`, then only the docs/issues the task needs.
- Session end: rewrite `docs/STATE.md` (now / next / watch) before stopping.
- One session per wave or milestone; never carry old threads forward.
- Route codebase research through subagents; keep exploration out of lead context.

## Workflow, Model Tiers & Cost Guardrails
- **Agent Routing (model IDs in `opencode.json`):** `lead` (specs/review) -> `builder` (Senior) / `builder-v4pro` (Mid) / `builder-cheap` (Junior) -> `lint` -> `qa`.
- Work in an isolated Git worktree (`./scripts/worktree.sh new <id> <slug>`). Keep PRs scoped to 1–3 files when possible.
- **Stop-on-Green:** Once `./scripts/qa.sh` exits 0 and all spec items are complete, immediately output a concise summary and STOP. Do not write throwaway `/tmp` scripts or run manual `docker run` probes.
- **3-Retry Hard Stop:** If `./scripts/qa.sh` or CI fails 3 times on the same issue, stop immediately, log root cause in `docs/LESSONS.md`, and escalate to `lead`.
- Every bug fix must add a **failing GUT regression test first**, then the fix.

## Verification & Inspection Commands
```sh
./scripts/fmt.sh                                  # Format GDScript cleanly inside container
./scripts/qa.sh                                   # Stage 1 + Stage 2 CI parity check
./scripts/inspect-run.py --out logs/report.md     # Inspect latest OpenCode turns, cost & thinking
```

## Anti-Bandaid & Clean Diff Rules
- **No Bandaid Fixes:** Fix the root cause, never stack special-case `if` patches, `gdlint:disable` pragmas, or `HACK`/`WORKAROUND` comments. If a similar bug appears twice, extract/refactor the shared helper.
- **No Comment Spam:** Only add concise docstrings on public classes/methods and brief *why* comments for non-obvious invariants. Never narrate obvious code or leave apologetic/temporary comments.
- Read `docs/REPO_MAP.txt` first for class/signal/func locations before running multi-file searches.
- Visual/gameplay verification: for player/camera/weapon/arms/HUD/map tickets, run `python3 -u scripts/analyze-gameplay.py godot/tools/scenarios/fp_arms_gym.json` (and `fp_arms_caligo.json` for Caligo); add new JSON scenarios under `godot/tools/scenarios/` for new mechanics.
