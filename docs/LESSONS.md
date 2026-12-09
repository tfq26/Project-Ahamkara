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
