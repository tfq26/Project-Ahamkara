# Project State

Living snapshot of where Ahamkara is right now. Rewritten at the end of every
agent session. Durable lessons live in [[LESSONS]], phase detail in
[[ROADMAP]], locked design in [[DESIGN]], agent routing in [[MODEL_ROUTING]].

## Now
- #38 review follow-up: dev POV arms signal wiring uses the controller's
  typed viewmodel references and WeaponViewmodel.set_third_person(), which
  delegates to its typed FirstPersonArms reference. Both weapon scenes include
  the arms node; regression coverage uses the production arms class. QA exits 0.
- #40 Caligo target clearance — IMPLEMENTED, QA exit 0. Ten obstructed
  targets moved, regression coverage added, and `caligo-overview.svg`
  regenerated with `targets_inside_geometry=0`. The clearance test now uses
  the `walkable_surfaces` group instead of a platform name check. QA passes;
  awaiting `ship.sh`.
- #34 (Caligo Wave 2: player integration + dusk mood + target placement) —
  IMPLEMENTED, QA exit 0. Awaiting ship.sh for commit/merge/push.
  - Player integration: single `Player` (FpsController) at HomeBaseA replacing
    the old `PlayerA`/`PlayerB` placeholders. Identical structure to combat_gym
    (CameraPivot → Camera3D → MagnumViewmodel + AutoRifleViewmodel,
    CombatAudio, HUD+CanvasLayer, PauseMenu).
  - Dusk mood: WorldEnvironment with cool fog (density 0.0065), warm fog
    light (0.65,0.38,0.72), dim ambient (0.28,0.20,0.26). DirectionalLight3D
    repositioned low-sun (50,30,40), warm orange (0.95,0.55,0.18).
  - 10 crimson CombatTargets placed: 2 per lane (Concourse, ResearchWing,
    TransformerRoute), 2 CentralObjective guards, 1 per outpost. Mixed
    shields (Mech/Photon/Doppler) verified by test.
  - Boot flow: main scene now `caligo_surface.tscn`. F8 debug scene-swap via
    `debug_scene_switcher.gd` (swaps Caligo ↔ combat_gym, debug-only).
    combat_gym.tscn got the switcher node added (minimal change).
  - fps_controller.gd: NO changes (697 lines, well under 1000). combat_hud.gd
    and weapon_viewmodel.gd: NO changes (method ceilings respected).
  - Sightline: no zone changes needed — cover positions adequate per spec.
- Phase 2 gate passed. Playtest round 4 PASSED. #26-#30 all shipped.
- Milestone 3 Wave 1 COMPLETE — #31, #32, #33 shipped to main.

## Next
1. User runs `./scripts/ship.sh` to commit, merge, and push #40.
2. Ship #34 after #40 lands; then user Solo Walk-Test Milestone Gate → itch.io playtest round 5.
3. Pending amendment from #34 (NOT implemented this session): UI scaling
   fix — HUD auto-fits canvas, UI Scale slider 50-200%. Deferred to a
   follow-up issue (no code changes to combat_hud.gd or weapon_viewmodel.gd
   allowed this session per the 20-method ceiling).
4. Phase 4 note: buy Quaternius Pro ($9.99, CC0) for turn-in-place and
   8-directional clips (turning deferred to Phase 4).

## Queued (not dispatched)
- #35 Bullet impact marks on walls/floors (builder-v4pro). Walls, floor,
  cover and props only (no enemy marks). ~12s fade, ~50 cap with smooth
  oldest-fade, element sparks (Mech cyan / Photon amber / Doppler violet).
  DEPENDS ON #34 landing first. Dispatch after the Caligo integration.
- UI Scaling fix (#34 amendment): HUD auto-fits canvas, UI Scale slider.

## Watch / Constraints
- BUDGET REALITY (Dec 9): true month-to-date from OpenRouter
  `/api/v1/key` (usage_monthly $35.60 of $50 key cap → $14.40 API spend
  left until 2027-01-01). The key cap is the binding constraint.
- `combat_hud.gd` and `weapon_viewmodel.gd` are at the 20-public-method
  gdlint ceiling; `fps_controller.gd` at 697 lines (cap 1000).
- Shields do NOT bleed through.
- Never push to `main` while CI stages are in flight.
- CI LFS: checkout's extraheader poisons git-lfs auth; explicit LFS step
  required.
- glTF import strips `_Loop` suffix.
- User decisions locked: headshot crits on real head; state-reactive shield
  rim glow; crimson enemies with white emissive eyes + core light; slate
  player placeholder; third-person dev POV debug-only; Caligo mid-size.
