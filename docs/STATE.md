# Project State

Living snapshot of where Ahamkara is right now. Rewritten at the end of every
agent session. Durable lessons live in [[LESSONS]], phase detail in
[[ROADMAP]], locked design in [[DESIGN]], agent routing in [[MODEL_ROUTING]].

## Now
- Phase 2 gate passed. Playtest round 4 PASSED ("build feels great, all fixes
  addressed"). #26-#30 all shipped and closed; CI green on fab7fbc.
- Milestone 3 Wave 1 COMPLETE — all three issues shipped to main Dec 9
  evening, Forgejo issues closed, CI delivering to itch.io:
  - #31 enemy identity (597c2ae; codex, 2 attempts; lead-completed after a
    ship.sh lint-stage crash, root-caused and fixed).
  - #32 player body + third-person dev POV (1cfaada; codex, 2 attempts).
  - #33 Caligo 3-lane greybox (cef79ea; builder-v4pro, first attempt).

## Next
1. Dispatch #34 (Caligo Wave 2 integration, builder) — specced, issue
   created, DISPATCH IS MANUAL (user chose spec-only tonight; daily counter
   resets 00:00 UTC). Run: `DAILY_BUDGET_USD` per gate state +
   `./scripts/ship-wave.sh 34:builder`.
2. User Solo Walk-Test Milestone Gate -> itch.io playtest round 5.
   #34 locks: dusk/fog mood (low sun, cool fog, warm emissive outpost/
   objective accents), ~10 crimson targets (per lane + objective guards +
   outpost, mixed shields), boot into Caligo with F8 debug swap to gym,
   sightline tweaks only — no lane re-flow. ALSO in #34 (amendment comment):
   UI scaling fix — HUD auto-fits the window (canvas stretch), UI Scale slider
   scales all 2D UI, range 50-200% with 100% neutral, saved 1.5 migrates to 1.0.
3. Phase 4 note: buy Quaternius Pro ($9.99, CC0) for turn-in-place and
   8-directional clips (decision: turning deferred to Phase 4; Standard
   tier has none).

## Queued (not dispatched)
- #35 Bullet impact marks on walls/floors (builder-v4pro). Walls, floor,
  cover and props only (no enemy marks). ~12s fade, ~50 cap with smooth
  oldest-fade, element sparks (Mech cyan / Photon amber / Doppler violet).
  DEPENDS ON #34 landing first. Dispatch after the Caligo integration.

## Watch / Constraints
- BUDGET REALITY (Dec 9): true month-to-date comes from OpenRouter
  `/api/v1/key` (usage_monthly $35.60 of $50 key cap -> $14.40 API spend
  left until 2027-01-01; Wave 1 cost ~$2.30 of key spend). The key cap —
  not the credits wallet ($35.24 after the user's Dec 9 top-up) — is the
  binding constraint for the rest of December, including Wave 2 +
  playtest fixes. logs/monthly-spend.json showed a mirage $0.00 because
  gate-blocked dispatches never capture figures.
- `combat_hud.gd` and `weapon_viewmodel.gd` are at the 20-public-method
  gdlint ceiling; `fps_controller.gd` must stay under 1000 lines.
- Shields do NOT bleed through: a shield must be broken before flesh damage
  counts (tests must kill with break-then-hit, not one big hit).
- Never push to `main` while CI stages are in flight on the previous push;
  invoke worktree QA by absolute path and read the `Testing:` banner.
- CI LFS: checkout's extraheader poisons git-lfs auth; the workflow's
  explicit LFS step (unset extraheader + token URL from the LFS_TOKEN
  secret) is the only working path. Any new binary asset rides that step.
- glTF import strips the `_Loop` suffix (Idle_Loop -> Idle; loop_mode baked).
- User decisions locked this session: headshot crits on the real head (no
  marker); state-reactive shield rim glow; crimson enemies with white
  emissive eyes + core light; slate player placeholder; third-person dev POV
  is debug-only and never ships; Caligo is mid-size.
