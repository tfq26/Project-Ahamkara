# Game Design — Ahamkara

Status: Active Working Basis (Step 1: Combat Gym)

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
- **POV:** **First-Person** (locked for Steps 1–5 vertical slice).
- **Baseline:** Guns first, pairing *Destiny*-style gunplay feel & mechanics-driven boss encounters with *Halo 5: Warzone* outpost control/AI support and a *Titanfall*-style evacuation finale.
- **Input:** Native Mouse & Keyboard plus Gamepad/Controller support (radial deadzone, response curve, ADS multiplier, auto-switching HUD prompts).
- **Match Scale:** Two teams of 6 (20–25 min target), playtested at **3v3/4v4 + bots** first for early iteration.
- **Progression Boundary:** Persistent credits, loot, cosmetics, and faction standing with capped/sidegrade permanent power (implemented later via `Wish`).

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
- **Greybox Authoring:** Built directly in **Godot CSG / TrenchBroom (`FuncGodot`)** so cover heights, sightlines, and FOV are tuned in-engine before Blender art passes.

## 6-Step Feasibility Ladder
1. **Step 1 — Combat Gym (Current):** 1 greybox room (`combat_gym.tscn`), FP movement + controller look, 2 guns, 1 ability, 3 AI targets, 60 FPS on macOS.
2. **Step 2 — Networked Caligo Skirmish:** Dedicated 60 Hz Godot server + Netfox prediction; 3v3 shooting on Caligo 3-lane greybox.
3. **Step 3 — Gather Phase:** 2 side outposts generating Access Progress + spendable Intel Stock (1 turret or 2 AI grunts).
4. **Step 4 — Boss Phase:** Central site unlock -> opening challenge -> shared boss fight with shield/immunity window.
5. **Step 5 — Evac Finale:** Collapse timer -> grab outpost stock -> carry to home base -> extract + drop reward math.
6. **Step 6 — Live Meta (`Wish`) & Art Pass:** External Rust `Wish` service (credits/loot/factions), artist asset pass, scale to 6v6.

## Explicitly NOT in Step 1
- `Wish` backend, persistent accounts, matchmaking, or loot economy
- Betrayal contracts (resource gifts, sabotage, defection) or 4-faction campaign routes
- Final Blender character/weapon art or Blender MCP greyboxing
- Rust GDExtensions (keep client 100% pure GDScript for frictionless cross-exports)

## Open Design Questions (To Resolve Through Steps 2–5 Playtests)
- Shared vs. synchronized boss encounter tuning if ambush camping dominates in Step 4.
- Exact tie-breaker when both teams evacuate, carry cap for Intel stock, and boss-kill extraction requirement.
- Which stats qualify for personal positive-stat reward bonuses.
- When to layer in match betrayal contracts after Gather -> Boss -> Evac reads cleanly.
