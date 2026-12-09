# Project State

Living snapshot of where Ahamkara is right now. Rewritten at the end of every
agent session. Durable lessons live in [[LESSONS]], phase detail in
[[ROADMAP]], locked design in [[DESIGN]], agent routing in [[MODEL_ROUTING]].

## Now
- Phase 2 gate passed. Playtest round 4 PASSED ("build feels great, all fixes
  addressed"). #26-#30 all shipped and closed; CI green on fab7fbc.
- Milestone 3 (Caligo) + refinement wave KICKED OFF. Wave 1 dispatched in
  parallel:
  - #31 (builder): enemy identity pass — remove head ball, real-head 1.5x
    crits, crimson + white emissive eyes/core light, state-reactive mesh-fit
    shield rim glow (flare on hit / dim with drain / pop on break), Hit/Death
    flinches from Standard clips.
  - #32 (builder): player body — same Quaternius rig in cool slate, FP-hidden,
    Idle/Walk/Jog/Sprint from velocity; Destiny-style over-shoulder third-
    person camera, F5 / DPad-up toggle, OS.is_debug_build() guard only.
  - #33 (builder-v4pro): Caligo 3-lane greybox per caligo-map-plan.svg, CSG,
    mid-size (~35-45s base-to-base), color-coded zone identity, both-home
    spawns. GREYBOX ONLY — lighting/mood is Wave 2.

## Next
1. Review Wave 1 outputs as they land (lead review; worktree QA by absolute
   path; read the `Testing:` banner).
2. Wave 2 (sequential, one integration issue): wire player + enemies into
   Caligo, sightlines/lighting/mood pass (ROADMAP 3.2) -> Solo Walk-Test
   Milestone Gate -> itch.io playtest round 5.
3. Phase 4 note: buy Quaternius Pro ($9.99, CC0) then for turn-in-place and
   8-directional clips (user decision: defer turning animations to Phase 4;
   Standard tier has none).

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
- glTF import strips the `_Loop` suffix (Idle_Loop -> Idle; loop_mode baked).
- User decisions locked this session: headshot crits on the real head (no
  marker); state-reactive shield rim glow; crimson enemies with white
  emissive eyes + core light; slate player placeholder; third-person dev POV
  is debug-only and never ships; Caligo is mid-size.
