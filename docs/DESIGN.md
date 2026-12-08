# Game Design — Ahamkara Vertical Slice

Status: Active (Step 1: Combat Gym)

## Locked Core Decisions
- **POV:** First-Person (locked for vertical slice).
- **Core Loop:** **Gather -> Boss -> Evac** (6v6 target; playtest 3v3/4v4 + bots first).
- **Boss Model:** One shared boss health pool with mechanic-driven shield/vulnerability windows.
- **Greybox Tool:** Godot CSG / TrenchBroom (`FuncGodot`) directly in Godot. Save Blender for final art.

## 6-Step Feasibility Ladder
1. **Step 1 — Combat Gym (Current):** 1 greybox room (`combat_gym.tscn`), FP movement, 2 guns, 1 ability, 3 AI targets, 60 FPS on macOS.
2. **Step 2 — Networked Caligo Skirmish:** Dedicated server + Netfox prediction; 3v3 shooting on Caligo 3-lane greybox.
3. **Step 3 — Gather Phase:** 2 side outposts generating Access Progress + spendable Intel Stock (1 turret or 2 AI grunts).
4. **Step 4 — Boss Phase:** Central site unlock -> opening challenge -> shared boss fight with immunity window.
5. **Step 5 — Evac Finale:** Map collapse timer -> retrieve outpost stock -> carry to home base -> extract + match rewards.
6. **Step 6 — Live Meta (`Wish`) & Art Pass:** Persistent credits/loot/factions, artist asset replacement, scale to 6v6.

## Explicitly NOT in Step 1
- `Wish` backend, persistent accounts, matchmaking, or loot economy
- Betrayal contracts or 4-faction campaign story routes
- Final Blender character/weapon art or custom shaders
- Rust GDExtensions (keep client 100% pure GDScript for frictionless cross-exports)
