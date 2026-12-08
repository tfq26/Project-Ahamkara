# Skill: GUT Headless Unit & Invariant Testing

## Rules
- Place unit tests under `godot/tests/unit/test_*.gd` extending `GutTest`.
- Test **behavioral invariants** (state transitions, edge cases, resource validation), not trivial constant equality.
- Every bug fix must start with a **failing GUT test** before applying the fix.
- Validate all `.tres` data resources under `godot/data/` via their `.validate()` method in tests.

## Commands
```sh
godot --headless --path godot -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```
