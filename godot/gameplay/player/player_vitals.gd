class_name PlayerVitals
extends RefCounted
## Ahamkara player health & shield wrapper with Active Vent / Siphon defaults.
##
## Wraps a HealthShieldComponent configured for the player archetype:
##   100 Core HP / 80 Capacitor Shield / MECH default / bleedthrough ON.
##
## On-hit shaves the shield recharge delay. On-kill heals a portion of Core HP
## (no passive health regen — shield only).

signal vitals_changed(
	current_shield: float,
	max_shield: float,
	current_health: float,
	max_health: float,
	shield_type: int,
	is_recharging: bool,
)

const CORE_HEALTH_MAX: float = 100.0
const CAPACITOR_SHIELD_MAX: float = 80.0
const SHIELD_RECHARGE_DELAY: float = 2.5
const SHIELD_RECHARGE_RATE: float = 40.0
const DEFAULT_SHIELD_TYPE: int = DamageType.Type.MECH
const HIT_SHAVE_SECONDS: float = 0.4
const BREAK_SHAVE_SECONDS: float = 1.2
const KILL_HEAL_AMOUNT: float = 25.0

var component: HealthShieldComponent

var _last_shield: float = 0.0
var _last_max_shield: float = 0.0
var _last_health: float = 0.0
var _last_max_health: float = 0.0
var _last_shield_type: int = -1
var _last_is_recharging: bool = false
var _has_synced: bool = false


func _init() -> void:
	component = HealthShieldComponent.new()
	(
		component
		. configure(
			CORE_HEALTH_MAX,
			CAPACITOR_SHIELD_MAX,
			DEFAULT_SHIELD_TYPE,
			SHIELD_RECHARGE_DELAY,
			SHIELD_RECHARGE_RATE,
			true,  # allow_shield_bleedthrough
		)
	)


func take_damage(
	amount: float, attack_type: int = DamageType.Type.MECH, is_crit: bool = false
) -> Dictionary:
	return component.apply_damage(amount, attack_type, is_crit)


func on_enemy_hit(shield_broken: bool, killed: bool) -> void:
	if killed:
		component.heal_health(KILL_HEAL_AMOUNT)
		# Kill also grants a bigger shield delay shave.
		component.shave_recharge_delay(BREAK_SHAVE_SECONDS)
		return

	if shield_broken:
		component.shave_recharge_delay(BREAK_SHAVE_SECONDS)
	else:
		component.shave_recharge_delay(HIT_SHAVE_SECONDS)


func step(delta: float) -> void:
	component.step(delta)


func reset() -> void:
	component.reset()


func get_shield() -> float:
	return component.current_shield


func get_max_shield() -> float:
	return component.max_shield


func get_health() -> float:
	return component.current_health


func get_max_health() -> float:
	return component.max_health


func get_shield_type() -> int:
	return component.shield_type


func is_alive() -> bool:
	return component.is_alive()


func is_recharging() -> bool:
	return component.is_recharging()


func sync_snapshot(force: bool = false) -> void:
	var current_shield: float = get_shield()
	var max_shield: float = get_max_shield()
	var current_health: float = get_health()
	var max_health: float = get_max_health()
	var shield_type: int = get_shield_type()
	var recharging: bool = is_recharging()
	if not force and _has_synced:
		var unchanged: bool = (
			is_equal_approx(current_shield, _last_shield)
			and is_equal_approx(max_shield, _last_max_shield)
			and is_equal_approx(current_health, _last_health)
			and is_equal_approx(max_health, _last_max_health)
			and shield_type == _last_shield_type
			and recharging == _last_is_recharging
		)
		if unchanged:
			return
	_last_shield = current_shield
	_last_max_shield = max_shield
	_last_health = current_health
	_last_max_health = max_health
	_last_shield_type = shield_type
	_last_is_recharging = recharging
	_has_synced = true
	(
		vitals_changed
		. emit(
			current_shield,
			max_shield,
			current_health,
			max_health,
			shield_type,
			recharging,
		)
	)
