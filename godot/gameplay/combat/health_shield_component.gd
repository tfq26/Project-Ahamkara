class_name HealthShieldComponent
extends RefCounted
## Pure-logic shield + health component with damage-type matrix lookup,
## recharge mechanics, bleedthrough, and ricochet hints.
##
## Call step(delta) every frame; call apply_damage(...) when the owner is hit.

signal health_changed(current: float, maximum: float)
signal shield_changed(current: float, maximum: float)
signal shield_hit(damage: float)
signal shield_broken

const NEUTRAL_MULTIPLIER_F: float = 1.0

var max_health: float = 150.0
var current_health: float = 150.0
var max_shield: float = 0.0
var current_shield: float = 0.0
var shield_type: int = DamageType.Type.MECH
var recharge_delay_seconds: float = 2.5
var recharge_rate_per_sec: float = 40.0
var recharge_delay_remaining: float = 0.0
var allow_shield_bleedthrough: bool = false
var is_immune: bool = false


func configure(
	p_max_health: float,
	p_max_shield: float,
	p_shield_type: int = DamageType.Type.MECH,
	p_recharge_delay: float = 2.5,
	p_recharge_rate: float = 40.0,
	p_bleedthrough: bool = false,
) -> void:
	max_health = p_max_health
	current_health = p_max_health
	max_shield = p_max_shield
	current_shield = p_max_shield
	shield_type = p_shield_type
	recharge_delay_seconds = p_recharge_delay
	recharge_rate_per_sec = p_recharge_rate
	allow_shield_bleedthrough = p_bleedthrough
	recharge_delay_remaining = 0.0
	is_immune = false
	health_changed.emit(current_health, max_health)
	shield_changed.emit(current_shield, max_shield)


func apply_damage(
	base_damage: float,
	attack_type: int = DamageType.Type.MECH,
	is_crit: bool = false,
	crit_multiplier: float = 1.5,
) -> Dictionary:
	var result: Dictionary = {
		"accepted": false,
		"shield_damage": 0.0,
		"health_damage": 0.0,
		"total_damage": 0.0,
		"shield_broken": false,
		"shield_type": shield_type,
		"attack_type": attack_type,
		"multiplier_applied": NEUTRAL_MULTIPLIER_F,
		"is_crit": is_crit,
		"ricochet_hint": false,
		"killed": false,
		"remaining_shield": current_shield,
		"remaining_health": current_health,
		"immune": false,
	}

	if not is_alive() or is_immune:
		result["immune"] = is_immune
		return result

	if base_damage <= 0.0:
		# Non-positive damage is rejected but not flagged as immune.
		return result

	# Reset recharge delay on any accepted hit.
	recharge_delay_remaining = recharge_delay_seconds

	if current_shield > 0.0:
		# --- Shield active ---
		var mult: float = DamageType.multiplier_for(attack_type, shield_type, true)
		var effective: float = base_damage * mult
		var absorbed: float = minf(current_shield, effective)
		current_shield -= absorbed
		var shield_depleted: bool = current_shield <= 0.0

		result["shield_damage"] = absorbed
		result["total_damage"] = absorbed
		result["shield_broken"] = shield_depleted
		result["multiplier_applied"] = mult
		result["ricochet_hint"] = (
			shield_type == DamageType.Type.MECH
			and attack_type == DamageType.Type.MECH
			and not shield_depleted
		)

		var health_damage: float = 0.0
		if allow_shield_bleedthrough and effective > absorbed:
			# Overflow damage spills through to health.
			var overflow: float = effective - absorbed
			var flesh_mult: float = DamageType.multiplier_for(attack_type, shield_type, false)
			# Scale overflow back through the flesh multiplier to avoid double-scaling.
			health_damage = (overflow / maxf(mult, 0.001)) * flesh_mult
			current_health = maxf(current_health - health_damage, 0.0)
			result["health_damage"] = health_damage
			result["total_damage"] = absorbed + health_damage

		var killed: bool = current_health <= 0.0
		result["killed"] = killed
		result["accepted"] = true
		result["remaining_shield"] = current_shield
		result["remaining_health"] = current_health

		shield_hit.emit(absorbed)
		shield_changed.emit(current_shield, max_shield)
		if health_damage > 0.0:
			health_changed.emit(current_health, max_health)
		if shield_depleted:
			shield_broken.emit()

		return result

	# --- No shield active — direct health damage ---
	var mult: float = DamageType.multiplier_for(attack_type, shield_type, false)
	var crit_scale: float = maxf(crit_multiplier, 1.0) if is_crit else 1.0
	var health_damage: float = base_damage * mult * crit_scale
	current_health = maxf(current_health - health_damage, 0.0)

	result["health_damage"] = health_damage
	result["total_damage"] = health_damage
	result["multiplier_applied"] = mult
	result["killed"] = current_health <= 0.0
	result["accepted"] = true
	result["remaining_health"] = current_health
	result["remaining_shield"] = current_shield

	health_changed.emit(current_health, max_health)
	return result


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	if not is_alive():
		return
	if max_shield <= 0.0 or current_shield >= max_shield:
		return

	recharge_delay_remaining -= delta
	if recharge_delay_remaining <= 0.0:
		current_shield = minf(max_shield, current_shield + recharge_rate_per_sec * delta)
		shield_changed.emit(current_shield, max_shield)


func shave_recharge_delay(seconds: float) -> void:
	recharge_delay_remaining = maxf(0.0, recharge_delay_remaining - maxf(seconds, 0.0))


func heal_health(amount: float) -> float:
	if amount <= 0.0 or not is_alive():
		return 0.0
	var missing: float = max_health - current_health
	var healed: float = minf(missing, amount)
	current_health += healed
	return healed


func is_alive() -> bool:
	return current_health > 0.0


func has_shield() -> bool:
	return max_shield > 0.0


func is_recharging() -> bool:
	return (
		max_shield > 0.0
		and current_shield < max_shield
		and recharge_delay_remaining <= 0.0
		and is_alive()
	)


func reset() -> void:
	current_health = max_health
	current_shield = max_shield
	recharge_delay_remaining = 0.0
	is_immune = false
	health_changed.emit(current_health, max_health)
	shield_changed.emit(current_shield, max_shield)
