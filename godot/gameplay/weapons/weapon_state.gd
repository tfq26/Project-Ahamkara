class_name WeaponState
extends RefCounted
## Pure simulation state machine for weapon magazine, fire cadence, and reload.

const AUTO_RELOAD_DELAY_SECONDS: float = 0.12
const LOW_AMMO_RATIO_THRESHOLD: float = 0.2

var data: WeaponData
var ammo_in_mag: int = 0
var cooldown_remaining: float = 0.0
var reload_remaining: float = 0.0
var is_reloading: bool = false
var auto_reload_pending: bool = false
var auto_reload_remaining: float = 0.0
var active_element_slot: int = 0


func _init(p_data: WeaponData) -> void:
	data = p_data
	ammo_in_mag = p_data.mag_size


func tick(delta: float) -> void:
	if delta <= 0.0:
		return
	cooldown_remaining = maxf(0.0, cooldown_remaining - delta)
	if is_reloading:
		reload_remaining = maxf(0.0, reload_remaining - delta)
		if reload_remaining <= 0.0:
			is_reloading = false
			ammo_in_mag = data.mag_size
	if auto_reload_pending and not is_reloading:
		auto_reload_remaining -= delta
		if auto_reload_remaining <= 0.0:
			auto_reload_pending = false
			start_reload()


func can_fire() -> bool:
	return not is_reloading and cooldown_remaining <= 0.0 and ammo_in_mag > 0


func try_fire() -> bool:
	if not can_fire():
		return false
	ammo_in_mag -= 1
	cooldown_remaining = 1.0 / get_effective_fire_rate_rps()
	if ammo_in_mag == 0:
		auto_reload_pending = true
		auto_reload_remaining = AUTO_RELOAD_DELAY_SECONDS
	return true


func start_reload() -> bool:
	if is_reloading or ammo_in_mag >= data.mag_size:
		return false
	auto_reload_pending = false
	auto_reload_remaining = 0.0
	is_reloading = true
	reload_remaining = data.reload_seconds
	return true


func is_low_ammo(threshold: float = LOW_AMMO_RATIO_THRESHOLD) -> bool:
	return (
		data != null
		and data.mag_size > 0
		and float(ammo_in_mag) / float(data.mag_size) <= threshold
	)


func toggle_element() -> bool:
	if data == null or not data.supports_element_toggle:
		return false
	var element_count: int = 3 if data.supports_tertiary_element else 2
	active_element_slot = (active_element_slot + 1) % element_count
	return true


func is_alt_element_active() -> bool:
	return data != null and data.supports_element_toggle and active_element_slot != 0


func get_active_damage_type() -> int:
	if data != null and data.supports_tertiary_element and active_element_slot == 2:
		return data.tertiary_damage_type
	if is_alt_element_active():
		return data.alt_damage_type
	return data.damage_type if data != null else DamageType.Type.MECH


func get_effective_fire_rate_rps() -> float:
	if is_alt_element_active():
		return data.alt_fire_rate_rps
	return data.fire_rate_rps if data != null else 0.0


func get_effective_damage() -> float:
	if is_alt_element_active():
		return data.damage * data.alt_damage_scale
	return data.damage if data != null else 0.0


func get_effective_spread_scale() -> float:
	if is_alt_element_active():
		return data.alt_spread_scale
	return 1.0


func get_effective_crit_multiplier() -> float:
	return data.crit_multiplier if data != null else 1.0
