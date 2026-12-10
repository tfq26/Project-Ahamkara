---
name: agent-learn-and-ratchet
description: Rules for logging 3-retry failures in docs/LESSONS.md and converting each lesson into a durable CI or GUT guard as part of the /learn protocol.
---

# Skill: Agent Learn & Ratchet (/learn Protocol)

## Rules
Whenever a worker hits the 3-retry cap, repeats a mistake twice, or receives a human correction:
1. Log a 3-line entry in `docs/LESSONS.md` (Issue -> Root Cause -> System Upgrade).
2. Convert the lesson into the strongest durable guard possible:
   - **Preferred:** Add a Stage 1 CI lint/grep check or a GUT regression invariant.
   - **Fallback:** Add at most 1–2 crisp *Do / Don't* lines to the single owning `SKILL.md`.
3. During Friday Retro, prune any obsolete rule so `AGENTS.md` and skills stay short and sharp.
