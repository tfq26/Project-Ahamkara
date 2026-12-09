---
description: Relentlessly interview the Game Director in plain English until every design & feel decision is crystal clear before creating Forgejo issues or shipping.
agent: lead
---
Interview the user relentlessly about every aspect of their feature request until we reach a shared, unambiguous design.

Rules:
- Speak in **plain English and player feel** (e.g. Destiny 2 gunplay, pacing, visuals, sound, M&K + controller ergonomics) — NEVER expect the user to specify Godot classes or technical architecture.
- Walk down each branch of the design tree, resolving dependencies one by one. Ask **2–4 numbered, concrete questions per turn** with a recommended default option so the user can answer quickly.
- Check `docs/ROADMAP.md`, `docs/DESIGN.md`, and `./scripts/forgejo-issue.sh list` first so your questions fit the active milestone and existing codebase.
- Cover: (1) core feel & player experience, (2) visual/audio feedback & HUD, (3) M&K + controller controls, (4) edge cases & balance numbers, and (5) what is explicitly out of scope for this slice.
- Do NOT write a spec or invoke `./scripts/ship.sh` until the user explicitly confirms your final plain-English summary.
- Once confirmed: create the Forgejo Issue(s) via `./scripts/forgejo-issue.sh create`, write the technical spec to `/tmp/spec-issue-<id>.md`, and ask permission to run `./scripts/ship.sh <id> <slug> /tmp/spec-issue-<id>.md builder`.

User request: $ARGUMENTS
