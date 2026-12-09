# Lessons & Escalation Ledger

Record any 3-retry escalation or repeated mistake here (max 3 lines per entry), then convert it into a CI check, GUT test, or 2-line `SKILL.md` rule.

## Template
- **Date / Issue:** `#<id> <short title>`
- **Root Cause:** What failed and why the worker hit it.
- **System Upgrade:** `[CI check | GUT invariant | SKILL.md update]` added to prevent recurrence.

## 2026-12-08 — Forgejo Actions Artifact Upload
- **Date / Issue:** `Pass 1 CI` Forgejo artifact step (`actions/upload-artifact@v4`)
- **Root Cause:** `actions/upload-artifact@v4` rejects Forgejo with `GHESNotSupportedError`.
- **System Upgrade:** `[SKILL.md update]` Switched workflow to `forgejo/upload-artifact@v4` / `forgejo/download-artifact@v4` and recorded rule in `.agents/skills/forgejo-ci-godot-exports/SKILL.md`.

## 2026-12-09 — Issue #1 Forensic Run Audit (`ses_da65f7c60ffe3jIWFtkzkXVWdN`)
- **Date / Issue:** `Issue #1` (`combat-gym-hand-cannon`, `df7bc52`)
- **Root Cause:** Worker spent 17 of 30 turns (~60% of \$0.23 cost) probing `/opt/gut` in Docker, reverse-engineering `gdlint` `class-definitions-order`, hand-running `gdformat`, and writing `/tmp` probes *after* `./scripts/qa.sh` already passed at Turn 23.
- **System Upgrade:** `[SKILL.md + AGENTS.md + scripts/]` Added `scripts/fmt.sh`, `scripts/inspect-run.py`, Stop-on-Green rule in `AGENTS.md`/`ship.sh`, GUT `9.3.1` & InputMap cheat sheets in skills, and `gdlint 4.3.3` `class-definitions-order` in `godot4-gdscript-standards`.

## 2026-12-09 — ship.sh shipped a step-limit-truncated Wave 2 run (Issue #19)
- `builder` (30 steps) ran out mid-integration on the large Wave 2 spec; its handoff note clearly listed ~80% of requirements as "Remaining", yet `ship.sh` proceeded to QA → green (no tests existed for unwritten features) → squash-merge → closed issue.
- Fixes: (1) `ship.sh` now detects "Maximum steps" in agent output, resumes once with `--continue`, and hard-stops without shipping if truncated twice; (2) `builder` step budget raised to 60; (3) huge integration specs should state explicitly what is already on `main` so resumed/re-dispatched builders don't redo or skip work.
- Rule of thumb: a green QA suite only proves the code that exists — it says nothing about spec completeness. Completion must be verified by the agent's own declaration plus the truncation guard, not by exit codes.
