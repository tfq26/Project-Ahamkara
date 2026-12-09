# Project State

Living snapshot of where Ahamkara is right now. Rewritten at the end of every
agent session. Durable lessons live in [[LESSONS]], phase detail in
[[ROADMAP]], locked design in [[DESIGN]], agent routing in [[MODEL_ROUTING]].

## Now
- Phase 2 (Core Systems) gate passed. Feedback rounds all shipped: #26-#28
  (barrier shell, shield aura, HUD pass), #29 (billboarded target/damage-gated
  enemy bars), #30 (Quaternius humanoid targets with idle/walk, closed, CI all
  green on fab7fbc and delivered to itch.io).
- Cost-control system live: $8/day + $50/month dispatch caps, spend check
  via `./scripts/spend.sh`. Default work mode is lead-finish.
- Context system: this file is the session handoff. Vault root = repo root
  (Obsidian is local-only; `.obsidian/` is gitignored).

## Next
1. User playtest round 4 on itch.io (bars + humanoids) - build is LIVE now.
   Watch item: body-hit flash has no visual on the rig (only the crit
   head-sphere flashes); wiring the rig material is a small follow-up if
   hits feel dead.
2. Phase 3 (Caligo map greybox) - run the /grill-me interview in a FRESH
   session once playtest feedback lands (process: one session per
   wave/milestone).

## Watch / Constraints
- `combat_hud.gd` and `weapon_viewmodel.gd` are at the 20-public-method
  gdlint ceiling; `fps_controller.gd` must stay under 1000 lines.
- Shields do NOT bleed through: a shield must be broken before flesh damage
  counts (tests must kill with break-then-hit, not one big hit).
- Never push to `main` while CI stages are in flight on the previous push;
  invoke worktree QA by absolute path and read the `Testing:` banner.
- CI LFS: checkout's extraheader poisons git-lfs auth; the workflow's
  explicit LFS step (unset extraheader + token URL from the LFS_TOKEN
  secret) is the only working path. Any new binary asset rides that step.
- Quaternius assets: Standard (45 CC0 animations) covers the greybox and
  most of Phase 4; Pro ($9.99, full 120+) becomes worth it at Phase 4 for
  8-directional locomotion. Anonymous itch download:
  `POST <game-url>/file/<upload_id>?source=game_download&as_props=1`.
