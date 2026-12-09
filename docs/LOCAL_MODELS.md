# Local Model Tier (free workers on RTX 4060 8GB)

Dormant config, activated whenever you want: `ship.sh <id> <slug> <spec> builder-local`
or `ship-wave.sh <id>:builder-local`. Costs nothing but electricity; bypasses
the OpenRouter budget caps entirely.

## One-time activation
1. Install Ollama: https://ollama.com/download (macOS/Linux/Windows).
2. Pull the default worker: `ollama pull qwen2.5-coder:7b` (~4.7GB VRAM at Q4).
   Optional upgrades: `qwen2.5-coder:14b` (~9GB, streams partially to CPU RAM —
   slower but noticeably smarter) or `qwen3:8b` (generalist with reasoning).
3. Verify: `curl http://localhost:11434/v1/models` returns the model list.
4. Dispatch: `./scripts/ship.sh <issue> <slug> <spec-file> builder-local`.

## Honest lane for 7-8B local models
DO: test suites, `.tres` data definitions, small utilities, formatting/doc tasks.
DON'T: Netfox/multiplayer, Wave-2 shared-file integration, novel 3D systems.
If a local run fails twice, escalate to lead-finish — do not burn attempts.

## Routing rules
See docs/MODEL_ROUTING.md for which tier (or lead) gets what class of work.
