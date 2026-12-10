---
name: godot4-fps-character-controller
description: Rules for building a Godot 4 first-person CharacterBody3D controller with metric scale, gravity, headless-safe mouse capture, and tuned look input.
---

# Skill: Godot 4 FPS Character Controller

## Rules
- Use `CharacterBody3D` with `1 unit = 1 meter`, `-Z` forward, `Y` up.
- Apply gravity using `get_gravity()` on `delta`, capture mouse only when non-headless (`DisplayServer.get_name() != "headless"`), and clamp pitch to `[-85°, +85°]`.
- Keep movement and stick tuning parameters exported or in a `Resource` for fast macOS Inspector iteration.
- Use `LookMath.apply_stick_curve(raw, deadzone, exponent)` (`res://gameplay/player/look_math.gd`) for right-stick look radial deadzone + response curve.

## Godot 4.4.1 `project.godot` InputMap Event Format
- Mouse button: `Object(InputEventMouseButton,"resource_local_to_scene":false,"resource_name":"","device":-1,"window_id":0,"alt_pressed":false,"shift_pressed":false,"ctrl_pressed":false,"meta_pressed":false,"button_mask":0,"position":Vector2(0, 0),"global_position":Vector2(0, 0),"factor":1.0,"button_index":1,"canceled":false,"pressed":false,"double_click":false,"script":null)`
- Joypad button: `Object(InputEventJoypadButton,"resource_local_to_scene":false,"resource_name":"","device":-1,"button_index":2,"pressure":0.0,"pressed":false,"script":null)`
- Joypad axis: `Object(InputEventJoypadMotion,"resource_local_to_scene":false,"resource_name":"","device":-1,"axis":5,"axis_value":1.0,"script":null)`

## Do / Don't
- **Do** separate camera pivot rotation (local X) from body yaw rotation (local Y).
- **Don't** couple UI logic directly into movement physics; emit typed signals (`ammo_changed`, `shot_fired`) upward to HUD nodes.
