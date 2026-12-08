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
