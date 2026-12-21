# Project State

Living snapshot of where Ahamkara is right now. Rewritten at the end of every
agent session. Durable lessons live in [[LESSONS]], phase detail in
[[ROADMAP]], locked design in [[DESIGN]], agent routing in [[MODEL_ROUTING]].

## Now
- #82 maps key 3 to the sniper and key 4 to the camera. GUT advances a frame
  after each simulated press to isolate input edges.
- #76 camera layout eye at head height — `_reparent_magnum_viewmodel` now
  centralizes camera/hand attachment changes and position reset; dev POV
  viewmodel signal connections use one guarded loop. `./scripts/qa.sh` exit 0;
  all 432 GUT tests pass.
- #75 reload arms play pistol reload match — `PlayerRig._weapon_rig()` now
  centralizes the sibling `WeaponRig` lookup used by reload duration and
  animation-track setup. `./scripts/qa.sh` exit 0; all 432 GUT tests pass.
- #73 dev build delivery and pull workflow — butler pushes share one build
  version variable, and the pull script reports the ready build from one
  shared path after either fetching or confirming it is current. QA passes.
- #71 first-person full-body camera — first-person magnum uses the animated
  head and right-hand attachments. The equipped check requires an actual magnum
  viewmodel, preserving camera and rig behavior for controllers without one.
  `_ready()` owns the single initial body sync; weapon-ref changes resync later.
  `./scripts/qa.sh` exit 0; all 429 GUT tests pass.
- #70 player rig animation lookup review — shared the default/library-prefix
  resolver between player and combat rigs; pistol idle now uses the glTF-stripped
  clip name. `./scripts/qa.sh` exit 0; all 428 GUT tests pass.
- #63 first-person arms rendering — grip placement now resolves from the held
  `ArmData` resource via a scene-selected grip profile, removing duplicate
  scene-level offset values. QA exit 0; all 422 GUT tests pass.
- #58 sniper implementation from #53 — public zoom access now routes through
  `WeaponRig.get_zoom_access()` to a stable `SniperZoom` state object; FOV
  updates use its typed `zoom_changed` signal. QA exit 0, all 420 GUT tests pass.
- #56 aim-assist nearest-in-cone targeting — implemented, QA exit 0.
  - `AimAssist.compute_assist_scale` centralizes weapon strength and distance
    falloff; candidate selection and reticle tracking both call it.
  - GUT coverage checks combined scaling and clamps strength to `[0, 1]`.
- #43 Caligo Gulag pit — IMPLEMENTED, QA exit 0. Awaiting ship.sh.
  - `godot/gameplay/arena/caligo_pit.gd`: CaligoPit (Node3D, class_name) with
    typed signals player_trapped, trap_released, rise_started; Call Down
    (register_player, register_enemy, begin_rise, step_cycle, step_rise).
  - `godot/scenes/maps/zones/caligo_pit.tscn`: 12 m diameter circular bowl,
    5 m deep, CSG ring walls, rim, floor with 4 pillars + 4 cover pieces.
  - `godot/tests/unit/test_caligo_pit.gd`: 7 tests covering trap on entry,
    kill-release, 4 s floor cycle period, rising mode one-way transition,
    no-trap-without-enemy, no-re-trap-after-release, rise-clears-trap.
  - Data: `godot/data/maps/caligo_material_pit.tres`.
  - Integration wiring (caligo_surface.tscn) deferred to a later issue.

## Next
- Verify #82 during the next keyboard playtest.
1. User runs `./scripts/ship.sh` to commit, merge, and push #40.
2. Ship #34 after #40 lands; then user Solo Walk-Test Milestone Gate → itch.io playtest round 5.
3. Finish QA and ship #42 UI zoom fix.
4. Phase 4 note: buy Quaternius Pro ($9.99, CC0) for turn-in-place and
   8-directional clips (turning deferred to Phase 4).

## Queued (not dispatched)
- #35 Bullet impact marks on walls/floors (builder-v4pro). Walls, floor,
  cover and props only (no enemy marks). ~12s fade, ~50 cap with smooth
  oldest-fade, element sparks (Mech cyan / Photon amber / Doppler violet).
  DEPENDS ON #34 landing first. Dispatch after the Caligo integration.

## Watch / Constraints
- #82 preserves the existing camera API for callers of `switch_weapon(2)`.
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
