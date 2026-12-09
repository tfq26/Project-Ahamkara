class_name AbilityState
extends RefCounted
## Pure simulation state machine for ability cooldown gating and ticking.

var data: AbilityData
var cooldown_remaining: float = 0.0


func _init(p_data: AbilityData = null) -> void:
	data = p_data if p_data != null else AbilityData.new()


func is_ready() -> bool:
	return data != null and cooldown_remaining <= 0.0


func try_trigger() -> bool:
	if not is_ready():
		return false
	cooldown_remaining = data.cooldown_seconds
	return true


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)


func get_cooldown_ratio() -> float:
	if cooldown_remaining <= 0.0:
		return 1.0
	if data == null or data.cooldown_seconds <= 0.0:
		return 1.0
	return clampf(1.0 - cooldown_remaining / data.cooldown_seconds, 0.0, 1.0)
