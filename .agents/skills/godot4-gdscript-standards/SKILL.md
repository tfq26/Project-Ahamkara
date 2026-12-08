# Skill: Godot 4.4.1 GDScript Standards

## Rules
- Target **Godot 4.4.1** APIs only (`CharacterBody3D`, `move_and_slide()`, `Input.get_vector()`, `Tween`, typed `Array[T]`).
- **Strict typing everywhere:** Every variable, parameter, and return type must be explicitly annotated (`var speed: float = 7.5`, `func fire() -> bool:`).
- Prefer pure `RefCounted` classes for testable state machines (`WeaponState`, `CooldownTracker`) and thin `Node` wrappers for scene tree glue.
- Always run `gdlint godot/` and `gdformat --check godot/` before finishing.

## Do / Don't
- **Do** use `@export` with type hints on `Resource` and `Node` properties.
- **Don't** use `get_parent().get_parent()`, untyped `Variant` returns, or Godot 3 `KinematicBody` / `yield` / `export var` syntax.
