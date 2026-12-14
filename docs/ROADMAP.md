# Ahamkara — Master Feature Roadmap (Phases 1–7)

Living high-level feature roadmap kept in sync with `docs/DESIGN.md`. Active tasks live in **Forgejo Issues** (`./scripts/forgejo-issue.sh list`).
Every multi-feature milestone executes in **Wave 1 (Parallel Disjoint Modules)** -> **Wave 2 (Sequential Integration Gate -> itch.io Playtest)**, keeping **1 core capability per milestone** and testing new combat mechanics in `combat_gym.tscn` first before porting to Caligo.

---

## Phase 1 — Combat Gym Core Feel (Complete)
- [x] **1.1 Core Loop & Input:** First-person movement, hand cannon `WeaponState`, firing/reload, controller look (`LookMath`), minimal HUD (`df7bc52`).
- [x] **1.2 First-Person Magnum Viewmodel:** Halo 5 Magnum-inspired 3D viewmodel, reciprocating slide, recoil/recovery, reload cant-and-dip, muzzle flash & tracers (`afe56e8`).
- [x] **1.2b Pause Menu, Controls & Saved Settings:** Controller-navigable pause overlay, Controls reference, live persistent settings (`PlayerSettings` + `SettingsStore`) (`3e3395b`).
- [x] **1.2c Magnum Smart-Link ADS & Controller UI Fix:** Hollow cyan micro-optic sight picture, FOV zoom, ADS sensitivity scaling, Hold/Toggle ADS, Cross/Circle UI navigation (`270c3e2`).
- [x] **1.3 Targets, Crits, Audio Juice & Low-Ammo Polish:** Respawning `CombatTarget`s (`150` HP, `1.5x` crit), procedural `AudioSfx` + `CombatAudio`, auto-reload on empty (`0.12s`), low-ammo red optics, gold/crimson hitmarkers & auto-fading damage numbers (`2a81760`, `873bec4`).
- [x] **1.4 Second Weapon (Auto Rifle) & Weapon Switching:** Data-driven `auto_rifle_proto.tres`, `auto_rifle_viewmodel.tscn`, `WeaponLoadout` 2-slot quick-swap, per-weapon ADS/low-ammo, active/holstered HUD, Destiny-style aim assist (`579a197`).
- [x] **1.5 Movement Tech, First Ability & Dynamic Reticle:** Sprint (`Shift`/L3), crouch-slide (`C`/`Ctrl`/Circle) with mid-slide ADS/fire, Frag Grenade (`G`/LB), `DynamicReticle` (per-weapon silhouettes, live bloom, Halo red target hover), bottom-left `AbilityHudWidget`, distinct Auto Rifle + Grenade SFX (`f0c3b7a`).

---

## Phase 2 — Core Systems Foundation (Next)
*Harden core architecture one focused system at a time before multiplying enemy types, maps, or multiplayer.*
- [x] **2.1 Damage Matrix (`Mech`/`Photon`/`Doppler`), Player Vitals & AR Element Toggle (`5befbe4`, `4135ec7`, `950eafa`, `1855b44`):**
  - *Wave 1:* `DamageType` matrix (`2.0x` match / `0.8x` mismatch / `1.05x` Mech flesh), `HealthShieldComponent` + `PlayerVitals` (Active Vent/Siphon), `AbilityData` self-damage radius hook, AR `Photon`/`Doppler` viewmodel flip animation + audio.
  - *Wave 2 (Playtest Gate):* `V` / Hold-Reload AR element toggle, Photon-, Doppler- & Mech-shielded Gym targets, Doppler AoC shockwave, player HUD health/shield bar & element indicator, HazardPad vitals test loop (229/229 tests green, Visual QA passed).
- [ ] **2.2 Deployable Element Barriers & Controller Decomposition:**
  - *Wave 1:* Split `FpsController` into modular components (`WeaponRig`, `AbilityRunner`, `InputLockout`), build `DeployableBarrier` (`Mech` high-HP + ricochet, `Photon` fast deploy + blind-on-break, `Doppler` slow deploy + AoE knockback re-triggered by Doppler hits), plus `TeamId` & `MatchPhase` contracts.
  - *Wave 2 (Core Systems Hardening Gate):* Wire deployable barrier controls/preview & verify in `combat_gym.tscn` -> **Mac Core Systems Gate**.

---

## Phase 3 — Environment & Map Design (Caligo Surface Ruins)
- [ ] **3.1 Caligo 3-Lane Greybox (`docs/caligo-map-plan.svg`):** Modular CSG/FuncGodot layout: Central Concourse, Collapsed Research Wing, Transformer Service Route, two cross-links, home bases, cover heights & jump/slide lanes.
- [ ] **3.2 Sightlines, Landmarks & Lighting Pass:** Color-coded lane callouts, sky/fog/lighting mood pass, outpost & boss arena sightline tuning -> **Solo Walk-Test Gate**.

---

## Milestone 3.5 — Presentation & Front-End
*Game-feel and front-door work that makes the Caligo build playable for others. Runs after the Walk-Test gate, before Phase 4.*
- [ ] **3.5a Title, Map Select & Loading Flow:** Title screen (Play, Settings, Quit) -> map select (Caligo / Combat Gym) -> loading screen with progress bar and tip text. Game boots to the title, F8 stays as the gym shortcut.
- [ ] **3.5b Character Menu:** Rotating preview of the player model, weapon slot and ability loadout, element choice. No stats or progression (Wish, Phase 7).
- [ ] **3.5c Controller Rumble:** Haptics on hits, crits, shield breaks, grenade blasts and shots, with a Settings intensity slider (default 50%) and an off switch.

---

## Phase 4 — Enemies, Bosses & AI
*Prototype and tune each enemy behavior in `combat_gym.tscn` first, then deploy to Caligo.*
- [ ] **4.1 Shielded AI Grunts & Navigation (Combat Gym):** `EnemyData` `.tres`, `NavigationRegion3D`, patrol/cover/burst-fire state machine, and 3 **Photon-shield peeker** grunts (patrol between covers, peek-and-burst, stagger on crit) in `combat_gym.tscn` -> **15-Min Mac AI Feel Gate**.
- [ ] **4.2 Enemy Archetypes & Defense Turrets:** Distinct AI roles (Rushers, Snipers, Automated Outpost Turrets) tuned against our weapon effectiveness matrix.
- [ ] **4.3 Shared Boss Encounter:** Central boss with shield/immunity phases, weak-point mechanics, and capped damage stacks -> **Boss Combat Playtest Gate**.

---

## Modes (direction): Dynamo (main, 8v8 to 12v12) and Cistern (arena, 4v4 and 6v6). Classes: Support, Tactical, Assault, Scout. See `docs/DESIGN.md`.

## Phase 4.5 — Movement & First-Person Feel
*Runs after Phase 4 so enemies are fighting back before movement is locked. Movement is tuned against Titanfall 2 acceleration and Destiny weapon feel. Arms rig source: WRAD ARMS (CC0, IK) to start, with the Quaternius-style clip set to be decided.*
- [ ] **4.5a Titanfall-style Movement Tuning:** Faster acceleration and stopping, momentum carried through slides and jumps, less camera jitter on landing.
- [ ] **4.5b First-Person Arms Rig & Clips:** Import a CC0 arms rig, retarget it to the viewmodel, and add keyframed clips for reload, weapon swap, sprint pose and ADS over the existing procedural sway and recoil.

---

## Phase 5 — Networking, Objectives & Mechanics Tuning
- [ ] **5.1 Dedicated 60 Hz Server & Netfox Prediction:** Headless Godot 4.4.1 Linux dedicated server, ENet transport, Netfox `RollbackSynchronizer`, server-authoritative hit/damage validation, and 6-bot CI soak test.
- [ ] **5.2 Gather Phase (Outposts & Intel Economy):** 2 contested side outposts generating **Access Progress** (`2x` when holding both) and spendable **Intel Stock** (1 turret or 2 AI grunts).
- [ ] **5.3 Boss Unlock & Evac Finale:** Central site unlock + timed opening challenge (`+2` drops), post-boss map collapse timer, Intel carry to home evac zone, elimination rules, and 5–12 drop reward math.
- [ ] **5.4 Match Pacing & Mechanics Tuning Freeze:** Dedicated playtest & tuning pass across 3v3/4v4 + bots -> **Full Match Loop Gate**.

---

## Phase 6 — UI Overhaul / Pass
*Complete visual and UX overhaul once all gameplay, AI, and objective mechanics are locked.*
- [ ] **6.1 Combat HUD & Objective Trackers:** Outpost capture rings, Access/Intel meters, phase banners, boss health/shield/immunity bar, and Evac countdown.
- [ ] **6.2 Match Summary, Menus & Input Polish:** Post-match drop breakdown screen, kill/event feed, refined Pause/Settings UI, and auto-switching M&K / Controller glyph prompts -> **UI Polish Gate**.

---

## Phase 7 — Live Meta (`Wish`) & Final Art/Audio Pass
- [ ] **7.1 External Rust `Wish` Service:** Accounts, fireteams, matchmaking, persistent credits, loot rarity, and faction standing (Consortium, SCREAM, Plymouth, Luminos).
- [ ] **7.2 Artist `.glb` & Audio Pass:** Replace greybox weapons/characters/Caligo blocks with final Blender models, PBR textures, and mastered SFX.
- [ ] **7.3 Scale to 6v6 & Betrayal Layer:** Scale server/client to 6v6, then evaluate match betrayal contracts (sabotage/defection) and 4-faction campaign routes.

---

## Team & Map Strategy (decided 2026-12-14)

**Keep one repo for now.** Splitting maps into their own repos would duplicate gameplay code and delay every gameplay change behind version bumps. Split a map repo only when its asset pipeline (Blender sources, large LFS files) or release cadence needs it, and have it depend on a versioned game kit, not copies of the code.

**Fix over-indexing with scope, not repos:**
- Every ticket lists its allowed files. Builders touching files outside the list get rejected.
- Each ticket loads only its area skill (1–2 max): `gunplay` for weapons, `level-design` for maps.
- Maps are data: a scene plus a manifest (spawns, zones, objectives, nav). The game loads any map from its manifest, so map work never needs gameplay code.

**Studio disciplines, each with one owner and a written contract:**
1. Gameplay: weapons, movement, camera, abilities (`godot/gameplay/player`, `weapons`).
2. Systems: damage, vitals, objectives, match phases, networking later. Owns the shared contracts (`TeamId`, `MatchPhase`, `DamageType`).
3. Enemies & AI: grunts, archetypes, bosses. Prototype in the gym, then port.
4. Level design: Caligo and later maps, lighting, nav, sightlines. Works only in map folders against the manifest.
5. UI & presentation: HUD, menus, title flow, rumble. Consumes signals, never reaches into gameplay.
6. Tech & pipeline: CI, QA gates, dev builds for Mac, Windows and web.
7. Art & audio: asset imports and mastering (Phase 7).

**Integration rules:**
- Contracts (signals and `Resource` schemas) are written before anyone builds against them.
- Each milestone ends with a gym playtest. Maps get a headless check: spawns reachable, nav baked, objectives resolve.
- One ticket, one discipline, one area. Two agents never edit the same file in parallel.

**Roadmap additions:** the first-person camera fix (#74–#77) and reload arms (#75) belong under 4.5b. The map manifest contract is the first item before 3.1.
