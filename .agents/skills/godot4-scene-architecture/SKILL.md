---
name: godot4-scene-architecture
description: Rules for keeping Godot scenes and resources text-based, small, and modular with Call Down / Signal Up and data-driven tuning.
---

# Skill: Godot 4 Scene Architecture

## Rules
- Keep `.tscn` and `.tres` files in **text format** and **small/modular** (one scene per weapon, character, HUD widget, or room).
- Follow **Call Down, Signal Up**: parents invoke typed methods on children; children emit typed `signal` declarations upward.
- Store tunable gameplay numbers in `.tres` `Resource` files under `godot/data/`, never hardcoded inside `.gd` scripts.

## Do / Don't
- **Do** keep scene tree changes minimal when editing `.gd` scripts to avoid `.tscn` merge conflicts.
- **Don't** duplicate shared logic across scenes; extract a reusable script or child scene.
