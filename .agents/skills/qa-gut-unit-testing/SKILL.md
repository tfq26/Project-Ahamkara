---
name: qa-gut-unit-testing
description: Rules for GUT headless unit and invariant testing covering test layout, behavior-focused assertions, and resource validation.
---

# Skill: GUT Headless Unit & Invariant Testing

## Rules
- Place unit tests under `godot/tests/unit/test_*.gd` extending `GutTest`.
- Test **behavioral invariants** (state transitions, edge cases, resource validation), not trivial constant equality.
- Every bug fix must start with a **failing GUT test** before applying the fix.
- Validate all `.tres` data resources under `godot/data/` via their `.validate()` method in tests.
- Run `./scripts/fmt.sh` before `./scripts/qa.sh` on every edit cycle so `gdformat --check` never fails.
- Do not pair `add_child_autofree(node)` with nodes that call `queue_free()`—remove and `.free()` explicitly after asserting `is_queued_for_deletion()` so GUT reports zero orphan/unfreed warnings.

## GUT 9.3.1 Quick Reference (No Need to Probe `/opt/gut`)
- Signal watching & assertions:
  - `watch_signals(obj)`
  - `assert_signal_emitted(obj, "signal_name")`
  - `assert_signal_emitted_with_parameters(obj, "signal_name", [arg1, arg2])`
  - `get_signal_emit_count(obj, "signal_name")`
- Scene/node lifecycle cleanup:
  - `add_child_autofree(node)` (automatically frees nodes after the test)
  - `autofree(obj)`

## Commands
```sh
./scripts/qa.sh
```
