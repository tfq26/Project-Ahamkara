#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/.local/bin:$HOME/.opencode/bin:$PATH"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

RUNS="$(tail -n 20 logs/runs.jsonl 2>/dev/null || echo 'No runs recorded yet.')"
LATEST_REPORT="$(head -n 120 logs/latest-report.md 2>/dev/null || echo 'No report yet.')"
LESSONS="$(tail -n 60 docs/LESSONS.md 2>/dev/null || true)"

PROMPT="Run our weekly Retro & Prune pass using .agents/skills/agent-learn-and-ratchet/SKILL.md.
Review the recent runs, friction flags, and lessons below, and propose AT MOST 3 concrete upgrades (e.g. 1 CI check, 1 SKILL.md edit, and 1 obsolete rule to prune). Keep output concise and actionable.

Recent logs/runs.jsonl:
${RUNS}

Latest run report excerpt:
${LATEST_REPORT}

Recent docs/LESSONS.md:
${LESSONS}"

opencode run --agent lead "${PROMPT}" < /dev/null
