# Ahamkara — Master Feature Roadmap (Steps 1–6)

Living high-level feature roadmap kept in sync with `docs/DESIGN.md`. Active tasks live in **Forgejo Issues** (`./scripts/forgejo-issue.sh list`).
Every multi-feature milestone executes in **Wave 1 (Parallel Disjoint Modules)** -> **Wave 2 (Sequential Integration Gate -> itch.io Playtest)**.

---

## Step 1 — Combat Gym ("30 Seconds of Fun" on macOS)
- [x] **1.1 Core Loop & Input:** First-person movement, hand cannon `WeaponState`, firing/reload, controller look (`LookMath`), minimal HUD (`df7bc52`).
- [x] **1.2 First-Person Magnum Viewmodel:** Halo 5 Magnum-inspired 3D viewmodel, reciprocating slide, recoil/recovery, reload cant-and-dip, muzzle flash & tracers (`afe56e8`).
- [x] **1.2b Pause Menu, Controls & Saved Settings:** Controller-navigable pause overlay, Controls reference, live persistent settings (`PlayerSettings` + `SettingsStore`) (`3e3395b`).
- [x] **1.2c Magnum Smart-Link ADS & Controller UI Fix:** Hollow cyan micro-optic sight picture, FOV zoom, ADS sensitivity scaling, Hold/Toggle ADS, Cross/Circle UI navigation (`270c3e2`).
- [x] **1.3 Targets, Crits, Audio Juice & Low-Ammo Polish:**
  - *Wave 1a:* Respawning `CombatTarget`s + `HitboxZone`s (`150` HP, `1.5x` crit multiplier -> 3-tap Magnum crit kill) + strafing lane target.
  - *Wave 1b:* Procedural tactical `AudioSfx` synthesizer + `CombatAudio` player pool (shot, low-ammo tick, reload clicks, body thud, crit chime, kill ping).
  - *Wave 1c:* Auto-reload on empty (`0.12s` post-shot beat) + low-ammo (`<= 20%` mag) red optic dot & rear slide ammo strip.
  - *Wave 2 (Playtest Gate):* Wire raycast damage, gold/crimson crit hitmarkers, floating damage numbers, audio cues, and 4 gym targets into `combat_gym.tscn`.
- [x] **1.4 Second Weapon (Auto Rifle) & Weapon Switching:**
  - *Wave 1:* Data-driven `auto_rifle_proto.tres` + `auto_rifle_viewmodel.tscn` (distinct silhouette, automatic recoil/heat) + `WeaponLoadout` 2-slot swap state.
  - *Wave 2 (Playtest Gate):* `1`/`2`/Triangle/`Y` quick-swap animation, per-weapon ADS zoom & low-ammo sight, HUD active/holstered ammo readout.
- [ ] **1.5 Movement Tech & First Ability (Sprint, Slide & Grenade):**
  - *Wave 1:* `AbilityData` `.tres` + `AbilityState` cooldown machine + `GrenadeProjectile` arc/detonation VFX + sprint/slide movement state.
  - *Wave 2 (Playtest Gate):* Sprint (`Shift`/L3), crouch-slide (`Ctrl`/`C`/Circle), grenade (`G`/LB), sprint viewmodel tilt, HUD ability meter -> **Mac Feel Gate**.
- [ ] **1.6 Shielded AI Grunts (Step 1 Exit Gate):**
  - *Wave 1:* `EnemyData` `.tres`, breakable energy shield + health component, AI patrol/cover/burst-fire state machine.
  - *Wave 2 (15-Min Mac Playtest Gate):* `NavigationRegion3D` + 3 shielded AI grunts in `combat_gym.tscn` -> **15-minute macOS playtest before Step 2**.

---

## Step 2 — Networked Caligo Skirmish (Pass 2 Infra)
- [ ] **2.1 Dedicated 60 Hz Server & Netfox Prediction:**
  - Headless Godot 4.4.1 Linux dedicated server entry point, ENet transport, Netfox `RollbackSynchronizer` + server-authoritative hit validation.
- [ ] **2.2 Caligo Surface Ruins 3-Lane Greybox (`docs/caligo-map-plan.svg`):**
  - Modular CSG/FuncGodot blocks: Central Concourse, Collapsed Research Wing, Transformer Service Route, two cross-links, spawn rooms, cover heights & sightlines.
- [ ] **2.3 Multiplayer Soak & Visual QA Gate:**
  - Automated headless 6-bot soak test in CI + Stage 3 `xvfb` screenshot capture -> **3v3 Live Skirmish Playtest Gate**.

---

## Step 3 — Gather Phase
- [ ] **3.1 Contested Outposts & Resource Economy:**
  - 2 side outposts with capture rings, **Access Progress** (team unlock meter, 2x acceleration when holding both) and spendable **Intel Stock**.
- [ ] **3.2 Intel Spendables (Turrets & AI Squads):**
  - Spend Intel Stock at outpost terminals to deploy **1 automated defense turret** or **2 AI grunt reinforcements**; HUD phase tracker -> **Gather Loop Playtest Gate**.

---

## Step 4 — Boss Phase
- [ ] **4.1 Central Unlock & Opening Challenge:**
  - First team to 100% Access unlocks the central site with a bounded first-mover lead; timed opening challenge awards `+2` bonus drops.
- [ ] **4.2 Shared Mechanics Boss Encounter:**
  - Shared boss health pool with shield/immunity phases, weak-point mechanics, and capped damage stacks so rival ambush camping doesn't dominate -> **Boss Playtest Gate**.

---

## Step 5 — Evac Finale
- [ ] **5.1 Map Collapse & Intel Extraction Carry:**
  - Post-boss collapse timer, pick up remaining outpost Intel stock, carry back to home evac zone; death during Evac eliminates for the match (loses up to 4 unsecured drops).
- [ ] **5.2 Drop Math & Match Summary Screen:**
  - 5-base to 12-max drop calculation (`+1` positive stat lead, `+1` all goals, `+1` first unlock, `+2` boss kill, `+2` opening challenge; min 8 retained if eliminated) -> **Full Match Loop Gate**.

---

## Step 6 — Live Meta (`Wish`) & Artist Pass
- [ ] **6.1 External Rust `Wish` Service:** Accounts, fireteams, matchmaking, persistent credits, loot rarity, and faction standing (Consortium, SCREAM, Plymouth, Luminos).
- [ ] **6.2 Artist `.glb` & Audio Pass:** Replace greybox weapons/characters/Caligo blocks with final Blender models, PBR textures, and mastered SFX.
- [ ] **6.3 Scale to 6v6 & Betrayal Layer:** Scale server/client to 6v6, then evaluate match betrayal contracts (sabotage/defection) and 4-faction campaign routes.
