class_name BarrierAbilityState
extends RefCounted
## Typed cooldown state for the single deployable-barrier ability slot.
## Kept separate from AbilityState because barrier tuning lives in BarrierData.

var data: BarrierData
var cooldown_remaining: float = 0.0


func _init(p_data: BarrierData = null) -> void:
	data = p_data if p_data != null else BarrierData.new()


func is_ready() -> bool:
	return data != null and cooldown_remaining <= 0.0


func try_trigger() -> bool:
	if not is_ready():
		return false
	cooldown_remaining = maxf(data.cooldown_seconds, 0.0)
	return true


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)


func reset() -> void:
	cooldown_remaining = 0.0


func set_data(p_data: BarrierData) -> void:
	if p_data == null:
		return
	data = p_data


func get_cooldown_ratio() -> float:
	if cooldown_remaining <= 0.0:
		return 1.0
	if data == null or data.cooldown_seconds <= 0.0:
		return 1.0
	return clampf(1.0 - cooldown_remaining / data.cooldown_seconds, 0.0, 1.0)
