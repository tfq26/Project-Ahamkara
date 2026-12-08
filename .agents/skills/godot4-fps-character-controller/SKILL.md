# Skill: Godot 4 FPS Character Controller

## Rules
- Use `CharacterBody3D` with `1 unit = 1 meter`, `-Z` forward, `Y` up.
- Apply gravity using `get_gravity()` or project 3D gravity (`9.8` or tuned FPS gravity) on `delta`, capture mouse only when window focused, and clamp pitch to `[-85°, +85°]`.
- Keep movement tuning parameters (`walk_speed`, `sprint_speed`, `jump_velocity`, `air_control`) exported or in a `Resource` for fast macOS Inspector iteration.

## Do / Don't
- **Do** separate camera pivot rotation (local X) from body yaw rotation (local Y).
- **Don't** couple weapon firing logic directly into movement physics; communicate via signals or dedicated components.
