# Ahamkara — Milestone Feature Roadmap

Living high-level feature roadmap kept in sync with `docs/DESIGN.md`. Active tasks live in **Forgejo Issues** (`./scripts/forgejo-issue.sh list`).

## Step 1 — Combat Gym ("30 Seconds of Fun" on macOS)
- [x] **1.1 Core Loop & Input:** First-person movement, hand cannon `WeaponState`, firing/reload, controller look (`LookMath`), minimal HUD (`Issue #1`, `df7bc52`).
- [ ] **1.2 First-Person Weapon Feel & Viewmodel:** Visible 3D hand cannon viewmodel, procedural recoil kick/recovery, reload animation, muzzle flash & tracer feedback.
- [ ] **1.3 Targets, Crits & Audio Juice:** Respawning targets with body/headshot multipliers (3-tap hand cannon TTK), hitmarker/crit visual + audio feedback, damage numbers.
- [ ] **1.4 Second Weapon & ADS:** Data-driven Auto Rifle `.tres`, weapon switching (`1`/`2`/button), ADS zoom & sensitivity scaling.
- [ ] **1.5 Movement Tech & First Ability:** Sprint/slide (or jump glide) + 1 grenade/ability backed by `AbilityData` `.tres` + HUD cooldown meter.
- [ ] **1.6 Shielded AI Grunts:** `NavigationRegion3D` + 3 patrolling/shooting AI grunts with breakable shields -> 15-min playtest gate before Step 2.

## Step 2 — Networked Caligo Skirmish (Pass 2 Infra)
- [ ] Netfox 60 Hz dedicated server + client-side prediction & lag-compensated hits.
- [ ] Caligo Surface Ruins 3-lane CSG/TrenchBroom greybox (`docs/caligo-map-plan.svg`).
- [ ] Headless multiplayer soak test + Stage 3 `xvfb` screenshot QA in Forgejo CI.

## Step 3 — Gather Phase
- [ ] 2 contested side outposts generating Access Progress + spendable Intel Stock (1 turret or 2 AI grunts).

## Step 4 — Boss Phase
- [ ] Central unlock -> opening challenge -> shared boss health pool with shield/immunity windows.

## Step 5 — Evac Finale
- [ ] Collapse timer -> retrieve outpost Intel stock -> carry to home base -> extract + 5-to-12 drop summary screen.

## Step 6 — Live Meta (`Wish`) & Artist Pass
- [ ] External Rust `Wish` backend (accounts, fireteams, matchmaking, persistent credits/loot/factions), artist `.glb` replacement, scale to 6v6, then evaluate betrayal contracts & campaign routes.
