class_name OptionHoldTracker
extends RefCounted
## Classifies Option button holds into taps and long presses.

enum HoldKind { NONE, TAP, LONG_PRESS }

const LONG_PRESS_SECONDS: float = 0.6

var _held_seconds: float = 0.0
var _is_pressed: bool = false


func press() -> void:
	_is_pressed = true
	_held_seconds = 0.0


func advance(delta: float) -> void:
	if not _is_pressed:
		return
	_held_seconds += maxf(delta, 0.0)


func release() -> HoldKind:
	if not _is_pressed:
		return HoldKind.NONE
	_is_pressed = false
	var kind: HoldKind = HoldKind.TAP
	if _held_seconds >= LONG_PRESS_SECONDS:
		kind = HoldKind.LONG_PRESS
	_held_seconds = 0.0
	return kind


func is_pressed() -> bool:
	return _is_pressed


func held_seconds() -> float:
	return _held_seconds
