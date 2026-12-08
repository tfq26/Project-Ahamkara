# Architecture — Ahamkara

Status: Active (Pass 1)

## Scene & Code Boundaries
- `godot/core/` — Autoloads, input/settings, typed event bus, config.
- `godot/gameplay/` — Generic systems (`fps_controller.gd`, `weapon_state.gd`, abilities, AI).
- `godot/data/` — Data-driven `.tres` resources (`WeaponData`, `AbilityData`, `EnemyData`).
- `godot/ui/` — HUD, menus, reticles, hitmarkers.
- `godot/scenes/qa/` — Permanent `combat_gym.tscn` and visual QA scenes.
- `godot/tests/` — GUT unit, invariant, and soak tests.

## Core Contracts
1. **Call Down, Signal Up:** No `get_parent().get_parent()` chains. Cross-system events emit through typed signals.
2. **Data Validation:** Every custom `Resource` class under `godot/gameplay/` implements `validate() -> PackedStringArray` tested in GUT.
3. **Server Authority Readiness:** Gameplay state transitions (`WeaponState`, damage, cooldowns) live in pure `RefCounted` or server-authoritative components so Netfox/Dedicated Server integration in Step 2 requires no rewrite.
4. **Future `Wish` Boundary (Step 6):** `Wish` runs as an external Rust service over versioned HTTP/WebSocket. Godot owns 60 Hz simulation; `Wish` owns identity, fireteams, matchmaking, and persistent economy.
