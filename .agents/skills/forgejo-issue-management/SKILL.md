---
name: forgejo-issue-management
description: Rules for treating Forgejo Issues as the single source of truth, with required goal, files allowed, skills, tier, and acceptance criteria.
---

# Skill: Forgejo Issue Management

## Rules
- Forgejo Issues are the single source of truth for tasks, priority, and acceptance criteria.
- Every actionable issue must include: **Goal** (1–2 sentences), **Files Allowed** (1–3 files), **Skills** (1–2 names), **Tier Label** (`tier:ergo` | `tier:lint` | `tier:lead`), and **Acceptance Criteria + Tests**.
- Reference the Forgejo issue (`Closes #<id>`) in every PR description.
