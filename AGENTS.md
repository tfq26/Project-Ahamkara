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

## Workflow & Cost Guardrails
- Work in an isolated Git worktree (`git worktree add`). Keep PRs scoped to 1–3 files when possible.
- **3-Retry Hard Stop:** If local `gdlint`/GUT or CI fails 3 times on the same issue, stop immediately, log root cause in `docs/LESSONS.md`, and escalate to the Lead Agent (`lead`).
- Every bug fix must add a **failing GUT regression test first**, then the fix.

## Verification Commands
```sh
gdlint godot/
gdformat --check godot/
godot --headless --path godot --import --quit
godot --headless --path godot -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```
