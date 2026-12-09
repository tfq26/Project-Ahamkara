# Project State

Living snapshot of where Ahamkara is right now. Rewritten at the end of every
agent session. Durable lessons live in [[LESSONS]], phase detail in
[[ROADMAP]], locked design in [[DESIGN]], agent routing in [[MODEL_ROUTING]].

## Now
- Phase 2 (Core Systems) gate passed; feedback waves #26-#28 and enemy bar
  overhaul #29 are shipped, CI-green and delivered to itch.io.
- Cost-control system live: $8/day + $50/month dispatch caps (ship.sh),
  spend check via `./scripts/spend.sh`. Default work mode is lead-finish;
  dispatches need routing-table justification (see [[MODEL_ROUTING]]).
- Context system: this file is the session handoff. Vault root = repo root
  (Obsidian on the user's machine only; `.obsidian/` is gitignored).

## Next
1. #30 - Quaternius humanoid greybox swap: download Universal Animation
   Library Standard zip (itch cookie-jar GET + POST `<game-url>/download_url`
   flow, CC0), commit GLBs under `godot/assets/models/enemies/quaternius/`
   with git LFS + credits, swap the capsule/sphere in `combat_target.tscn`
   for the rig mannequin, wire idle (stationary) / walk (strafing).
2. User playtest round 4 (bars + humanoids) on itch.io.
3. Phase 3 (Caligo map greybox) - run the /grill-me interview in a FRESH
   session (context discipline: this file is the handoff, not chat history).

## Watch / Constraints
- `combat_hud.gd` and `weapon_viewmodel.gd` are at the 20-public-method
  gdlint ceiling; `fps_controller.gd` must stay under 1000 lines.
- Shields do NOT bleed through: a shield must be broken before flesh damage
  counts (tests must kill with break-then-hit, not one big hit).
- Never push to `main` while CI stages are in flight on the previous push.
- Quaternius rig naming matches the Universal Base Characters kit - Phase 4
  mesh upgrade can reuse the Animation Library animations.
