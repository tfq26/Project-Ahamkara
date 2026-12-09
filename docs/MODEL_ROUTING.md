# Model Routing — who does what, and when senior rates are justified

Baked from the 2026-12-09 retro (28 dispatches): senior models earn their cost
ONLY where integration ambiguity exists. Specs from /grill-me interviews remove
ambiguity — and with it, the reason to pay senior rates.

| Work class | Executor | Evidence / rationale |
|---|---|---|
| Bug fixes after lead root-cause | Lead-finish | Diagnosis is the hard part and is already done (#26, #27 shipped this way) |
| Spec-complete implementation | Lead-finish (or mid) | Senior burned a full run reading instead of building (#26 zero-edit run) |
| Tests, `.tres` data, small utilities | builder-cheap now / builder-local once Ollama is active | Junior 2/2 shipped; mechanical work |
| Self-contained gameplay modules | builder-v4pro or lead | Mid beat senior here: 78% vs 69% ship rate |
| Multi-module integration into shared scenes (Wave 2) | builder (senior), ONE issue at a time, user sign-off first | The ambiguity senior models exist for: live systems interacting |
| Second failure on the same issue | codex escalation | Proven on #28; never a third paid retry |
| Netfox / Phase 5 networking | builder (senior) | Novel, cross-cutting, high blast radius |

## Budget gates (enforced by ship.sh, dispatch spend only)
- DAILY_BUDGET_USD=8.0, MONTHLY_BUDGET_USD=50.0 (override via env vars).
- Lead turns and builder-local (free, local Ollama) bypass the caps.
- Monthly accumulator: logs/monthly-spend.json (latest authoritative daily
  figure per UTC day, summed per month).
