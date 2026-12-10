# Game Design — Ahamkara

Status: Active Working Basis (Phase 2: Core Systems Foundation)

## Wider Game Frame & Factions
Ahamkara is a **PvPvE corporate-caper bounty game**: rival companies send contractors into the same hostile world under a cold rivalry between the **Government** and the **Empire**. The tone is an adventurous corporate caper, not a grim military story.

| Employer | Story Role |
|---|---|
| **Consortium** | Rebellion seeking a more equal future; coerced alliance with Luminos |
| **SCREAM** | Research organization pursuing knowledge; joins Plymouth after Luminos sabotage |
| **Plymouth** | Government-backed military seeking order; leader holds a private agenda |
| **Luminos** | Weapons and security manufacturer supplying the Empire; profits from managed conflict |

*(4-faction campaign entry routes and post-war story expansions are deferred until the core multiplayer match loop is validated.)*

## Combat Direction
- **POV:** **First-Person** (locked for Phases 1–6 vertical slice).
- **Baseline:** Guns first, pairing *Destiny*-style gunplay feel & mechanics-driven boss encounters with *Halo 5: Warzone* outpost control/AI support and a *Titanfall*-style evacuation finale.
- **Input:** Native Mouse & Keyboard plus Gamepad/Controller support (radial deadzone, response curve, ADS multiplier, auto-switching HUD prompts).
- **Match Scale:** Two teams of 6 (20–25 min target), playtested at **3v3/4v4 + bots** first for early iteration.
- **Progression Boundary:** Persistent credits, loot, cosmetics, and faction standing with capped/sidegrade permanent power (implemented later via `Wish`).

### Damage Types, Shields & Barriers
- **3 Core Weapon Damage Types:**
  - **`Mech` (Ballistic/Kinetic):** Unmatched against energy shields (`1.0x`), deals **`1.05x` base damage** vs unshielded targets/health, higher stagger/armor-pierce. `Mech` shields carry higher health pools and allow **`Mech` bullets to ricochet**.
  - **`Photon` (Focused Thermal Light):** **`2.0x`** vs Photon shields, **`0.8x`** vs Doppler shields, **`1.0x`** vs unshielded; triggers thermal overheat/mark on shield pop. `Photon` deployable barriers deploy fastest and **blind nearby enemies when destroyed**.
  - **`Doppler` (Acoustic/Wave AoC):** **`2.0x`** vs Doppler shields, **`0.8x`** vs Photon shields, **`1.0x`** vs unshielded; louder low-end audio, wider spread, slower punchy cadence (450 RPM vs 600 RPM Photon on AR), & Area-of-Consequence shockwave pulse; mode-toggleable weapons show distinct visual hardware/glow states. `Doppler` deployable barriers take longest to deploy, emit a **massive AoE knockback on deploy**, and **repeat the knockback** when charged by enough `Doppler` shots.
- **Player Health & Shields:**
  - *Default (Active Vent/Siphon):* `100` Core Plating HP (restored via kills/healing/stations, not passive regen) + `80` Active Capacitor Shield (`2.5s` delay, shaved down by hitting/breaking enemy shields).
  - *Alternate Playstyle (Future Variant — Momentum Surge):* Low passive shield (`60`) + decaying **Over-Shield segments** earned from crits, slides, and kills.

### Deployable Element Barriers (Phase 2.2 — Locked Design)
- **Deploy:** Quick-cast at the player's feet (`F` M&K / `RB / R1` controller) with a fast raise animation — Titan Barricade muscle memory.
- **Economy:** One cooldown slot (~`25s` recharge, grenade-style ability). Barriers persist in the world after death; the cooldown resets fresh on respawn.
- **Cover:** Full cover for now (blocks movement + bullets, destructible, visible HP pool); per-element blocking rules arrive with Phase 4 AI (e.g. one-way cover variants).
- **Element stance:** One kit, element-swappable — the barrier deploys in the AR's current element stance (`V` / hold-reload flips both together, one button, one mental model).
- **HUD:** One shared tabbed ability widget (bottom-left) that swaps between grenade and barrier pages, tinted to each ability's element.

## Match Premise: Gather -> Boss -> Evac

| Phase | Core Gameplay Loop |
|---|---|
| **1. Gather** | Capture contested side outposts to generate **Access Progress** (unspendable progress toward central unlock) and **Intel Stock** (spendable support budget for defenses/AI grunts, or saved for extraction). Controlling both outposts accelerates generation. |
| **2. Boss** | First team to unlock the central objective triggers the encounter with a bounded first-mover lead; the rival can keep gathering and join. Includes a short opening challenge (bonus drops) followed by a **shared boss pool** with shield/immunity mechanics and capped damage stacks. |
| **3. Evac** | After the boss dies, the map begins collapsing. Teams retrieve remaining outpost Intel stock, carry it to home base, and survive until extraction. Eliminated players during Evac are out for the match and lose up to 4 unsecured drops. |

### Provisional Evac & Reward Math
- **Base:** 5 drops.
- **Bonuses:** `+1` leading a positive stat, `+1` meeting all positive-stat goals, `+1` first Boss unlock, `+2` boss kill, `+2` opening challenge (adds 2 drops, does not multiply other drops). **Max: 12 drops** (at least 8 retained if eliminated during Evac; rarity tracked separately).

## First Map: Caligo Surface Ruins
- **Top-Down Plan:** See [`caligo-map-plan.svg`](caligo-map-plan.svg).
- **3-Lane Layout:** Central concourse, collapsed research wing, and transformer service route connected by two cross-links.
- **Objectives:** Two contested outposts on side routes, central boss site where lanes converge (with multiple approaches to discourage passive ambushes), clue sites, and Evac return routes to home bases.
- **Mood (Locked):** Hunger Games-style curated arena meets Halo Infinite's *Recharge* / *Live Fire* / *Fragmentation* — a luscious, living landscape where corporate buildings, functioning labs, and active science experiments surround the firefight.
- **Traversal & Secrets (Locked):** Balanced verticality tuned per zone — each area has a distinct, readable identity so knowing *where* an enemy is tells you *how* to fight them. Includes secret passages and tunnels whose entrances must be **shot open first**, unlockable doors, and areas that unlock when a match phase completes. Wall-running layered onto slide/movement tech is planned future tech (post-Phase-3 movement phase).
- **Greybox Authoring:** Built directly in **Godot CSG / TrenchBroom (`FuncGodot`)** so cover heights, sightlines, and FOV are tuned in-engine before Blender art passes.

## 7-Phase Feasibility Ladder
1. **Phase 1 — Combat Gym Core Feel (Complete):** 1 greybox room (`combat_gym.tscn`), FP movement + sprint/slide, controller look + aim assist, 2 guns, Frag Grenade, dynamic reticle, 60 FPS on macOS.
2. **Phase 2 — Core Systems Foundation (Current):** Unified `HealthShieldComponent`, weapon-vs-enemy effectiveness hooks, modular player components (`PlayerVitals`, `WeaponRig`, `AbilityRunner`), and server-ready match/team contracts.
3. **Phase 3 — Environment & Map Design (Caligo Ruins):** 3-lane greybox (`caligo-map-plan.svg`), cover heights, jump/slide lanes, sightlines, and lighting mood pass.
4. **Phase 4 — Enemies, Bosses & AI:** Shielded Grunts (Gym first) -> Enemy archetypes & defense turrets -> Shared Boss with shield/immunity & weak-point mechanics.
5. **Phase 5 — Networking, Objectives & Mechanics Tuning:** Dedicated 60 Hz Godot server + Netfox prediction, Gather (outposts/Access/Intel) -> Boss unlock -> Evac collapse & drop math + full tuning pass.
6. **Phase 6 — UI Overhaul / Pass:** Objective HUD, boss bars, phase banners, match summary/drop breakdown, menus, and M&K / controller glyph prompts.
7. **Phase 7 — Live Meta (`Wish`) & Final Art/Audio Pass:** External Rust `Wish` service (credits/loot/factions), `.glb` artist pass, mastered SFX, and scale to 6v6.

## Explicitly NOT in Step 1
- `Wish` backend, persistent accounts, matchmaking, or loot economy
- Betrayal contracts (resource gifts, sabotage, defection) or 4-faction campaign routes
- Final Blender character/weapon art or Blender MCP greyboxing
- Rust GDExtensions (keep client 100% pure GDScript for frictionless cross-exports)

## Open Design Questions (To Resolve Through Phases 3–5 Playtests)
- Shared vs. synchronized boss encounter tuning if ambush camping dominates in Step 4.
- Exact tie-breaker when both teams evacuate, carry cap for Intel stock, and boss-kill extraction requirement.
- Which stats qualify for personal positive-stat reward bonuses.
- When to layer in match betrayal contracts after Gather -> Boss -> Evac reads cleanly.

## Game Modes & Map Pool (Direction — Locked by Director, Dec 2026)

- **Dynamo** (internal name, main mode): large team battle, 8v8 then 12v12. Maps are huge, blending Warzone-scale distances, Battlefield 6 sectors and big-team-battle objectives. Gather -> Boss -> Evac premise still applies.
- **Cistern** (arena mode): small-team rounds, 4v4 on small/medium maps and 6v6 on bigger maps. Team play and solo play both supported.
- **Classes (both modes):** Support, Tactical, Assault, Scout. Each class fills a role on the team; builds are crafted around roles rather than raw stats.
- **Map pool (14 to start):** 10 Cistern maps and 4 Dynamo maps. Four Cistern maps are cut from Dynamo maps (modified or opened up). The rest are dedicated Cistern maps.
- **Caligo** is the first Dynamo map. It is designed in sections, each suited to a play style (e.g. Scouts gain in one area, Assaults burst through another) and with dedicated lanes. Layout and balance are settled by playing the map, not by spec alone.

## Caligo Outpost Objectives (Direction — Locked Dec 2026)

- **Layout:** the Research and Transformer routes are removed. Each spawn gets a bridge to its outpost. The central platform floats in the sky above the middle of the map. Outposts are larger and wider and extend outward.
- **Flag capture:** each outpost has a flag. Stand on it for 12 seconds to capture it. A progress bar shows in the HUD while capturing. Default: the bar pauses while enemies are on the flag and does not reset.
- **Teleporter:** each captured outpost has a distinct teleporter structure. After capture, 10 kills at that outpost (from any teammate) activate the teleporter to the other outpost. Kills reset when the outpost is lost.
- **Lever:** a lever sits at each outpost. It stays locked until both teleporters are active. Any player presses it to send the team to the other outpost or to the central platform.
- **Central platform:** reachable only through the lever. Bridges connect spawns to outposts.
- **Enemy density:** about 30 enemy targets spread across the map (outposts, central, bridge approaches, and the floating platform edges).

### Caligo Objective Rules (locked answers, Dec 2026)

- **Enemy split (~33 targets):** 6 per outpost (12), 12 on the central platform, 3 on each spawn bridge (6), 3 spread across the map.
- **Capture progress is one shared value with an owner.** Only the team standing alone on the flag gains progress, taking 12 seconds from empty to full.
- **Contest rule:** if an enemy and a teammate are both on the flag, the bar says "Contested" and progress halts until it's no longer contested.
- **Progress loss:** if the team's capturer leaves and an enemy is alone on the flag, the team's progress is lost and the enemy starts capturing from zero.
- **Dependency:** enemy capture needs enemies that stand and capture. Today's enemies are stationary targets, so enemy capture waits for Phase 4.1 (AI grunts). Until then, the contest and halt rules are testable, but enemy capture is not.

### Sequencing (decided Dec 2026)
1. **Caligo layout rebuild:** outposts widened, research/transformer routes removed, floating central platform, spawn bridges, ~33 enemy targets placed around geometry, CC0 asset pass. Does not depend on AI.
2. **Phase 4.1 grunts:** navigation, cover, peeking, and the capture behavior. Needs its own interview before a spec.
3. **Outpost objectives:** flag capture with the 12-second bar and contest rules, kill-gated teleporters, and the lever. Ships with 4.1 so enemies can capture.

## Caligo Cross Layout (direction from user, Dec 2026, pending confirmations)

- **Shape:** a + (cross). Two prongs are the spawns (west and east). Two prongs are the outposts (north and south). All four meet at a four-way intersection in the middle.
- **Ground phase:** the intersection sits on the ground and the four prongs connect through it.
- **Activation:** once both outposts are activated, the intersection rises from the middle into the sky.
- **Access after rising:** the teleporters are the only way up to the intersection.
- **Asset kit:** Quaternius Modular Sci-Fi Megakit and KayKit Space Base Bits (both CC0, glTF). Sand, flags, and glass still need sources.
- **UI:** browser-style zoom. One scale grows or shrinks all 2D UI and text together, and it stays inside the screen.

Open confirmations: (1) whether the ground four-way is walkable before activation, (2) whether the lever still exists, since the lever was previously the only way to the centre.

### Confirmed (Dec 2026)
- **Centre is walkable on the ground.** It is a recessed circular pit, a fighting-pit bowl built for close-quarters combat.
- **Levers are removed.** Teleporters are the only way to reach the raised intersection.

### Pit rules (locked Dec 2026)
- **Depth:** 5 metres.
- **Entry:** no ramps. Players slide down the pit edges.
- **Trap:** a player who jumps into the pit stays inside until an enemy in the pit is killed.
- **Release:** after a kill, the pit floor slowly raises and lowers, so the player can time a jump out.
- **Cover:** low walls and pillars, no open lanes through the middle (recommended default, confirmed).
- **Rising phase:** when both outposts activate, only the pit floor rises into the sky and leaves a hole in the ground.
- **Reference:** the Warzone Gulag, a CQC pit.
- **Duel:** the Gulag is a 1v1. The trapped player fights one enemy in the pit until one dies.
- **Timing:** the floor raises and lowers on a fixed cycle of about 4 seconds, so the player times the jump out.
- **Dependency:** a real duel needs AI grunts (Phase 4.1). Until then, a stationary target can stand in as the enemy, and the release rule works the same.
