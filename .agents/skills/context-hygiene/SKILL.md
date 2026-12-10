---
name: context-hygiene
description: Rules for keeping tokens and cost lean by searching before reading, capping noisy output, and stopping once QA passes.
---

# Skill: Context Hygiene (Keep Tokens & Cost Lean)

## Rules
- **Search before reading:** Use `rg -n` to locate exact lines before reading files; read only the target slice (`sed -n '1,120p'`), never `cat` huge files or logs.
- **Pipe noisy commands:** Always cap verbose outputs (`| tail -n 60`, `| head -n 40`) instead of dumping full container or test logs into context.
- **Stop-on-Green:** Once `./scripts/qa.sh` passes, stop immediately — never run extra exploratory probes.
