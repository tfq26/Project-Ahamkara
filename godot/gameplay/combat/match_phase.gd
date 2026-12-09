class_name MatchPhase
extends RefCounted
## Pure-data match phase contract. Holds the current phase enum value
## so Netfox synchronizers can operate on a single int. No scene dependency.

enum Phase { GATHER = 0, BOSS = 1, EVAC = 2 }

var current: int = Phase.GATHER


func _init(p_phase: int = Phase.GATHER) -> void:
	current = p_phase if is_valid(p_phase) else Phase.GATHER


func transition_to(next: int) -> bool:
	if not is_valid(next):
		return false
	if next == current:
		return true
	current = next
	return true


func is_active(phase: int) -> bool:
	return current == phase


static func is_valid(phase: int) -> bool:
	return phase == Phase.GATHER or phase == Phase.BOSS or phase == Phase.EVAC


static func label_for(phase: int) -> String:
	match phase:
		Phase.GATHER:
			return "GATHER"
		Phase.BOSS:
			return "BOSS"
		Phase.EVAC:
			return "EVAC"
		_:
			return "UNKNOWN"
