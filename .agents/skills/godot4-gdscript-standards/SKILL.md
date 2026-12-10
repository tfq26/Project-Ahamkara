---
name: godot4-gdscript-standards
description: Rules for Godot 4.4.1 GDScript style covering strict static typing, pure RefCounted state classes, 100-character lines, and required class member ordering.
---

# Skill: Godot 4.4.1 GDScript Standards

## Rules
- Target **Godot 4.4.1** APIs only (`CharacterBody3D`, `move_and_slide()`, `Input.get_vector()`, `Tween`, typed `Array[T]`).
- **Strict typing everywhere:** Every variable, parameter, and return type must be explicitly annotated (`var speed: float = 7.5`, `func fire() -> bool:`).
- Prefer pure `RefCounted` classes for testable state machines (`WeaponState`, `LookMath`) and thin `Node` wrappers for scene tree glue.
- Max line length is **100 characters**. Format code using `./scripts/fmt.sh` (never hand-roll `docker run gdformat`).
- Follow `gdlint 4.3.3` **`class-definitions-order`** strictly from top to bottom:
  1. `@tool`
  2. `class_name`
  3. `extends`
  4. class docstring (`## ...`)
  5. `signal`
  6. `enum`
  7. `const`
  8. `static var`
  9. `@export` variables
  10. public `var`
  11. private `_var`
  12. `@onready` variables
  13. methods (`func`)

## Do / Don't
- **Do** use `@export` with type hints on `Resource` and `Node` properties.
- **Don't** put leading underscores on local function variables (except loop variables like `_i`) — `gdlint` rejects them (`function-variable-name`).
- **Don't** use `get_parent().get_parent()`, untyped `Variant` returns, or Godot 3 `KinematicBody` / `yield` / `export var` syntax.

## Vector3.reflect vs Vector3.bounce
- `reflect(n)` mirrors a vector already pointing AWAY from the plane; feeding it an incoming direction returns it unchanged when head-on. For deflecting an incoming hit/bullet direction, always use `bounce(n)`.
