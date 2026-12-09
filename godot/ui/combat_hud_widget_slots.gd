class_name CombatHudWidgetSlots
extends Control
## Wave 2 HUD call-down slots and pending-before-ready state for the vitals
## widget and element badge. Kept in a base class so CombatHud stays within the
## gdlint public-method budget; the inherited API is identical on the HUD.

var _vitals_widget: VitalsHudWidget
var _element_badge: ElementModeBadge
var _vitals_current_shield: float = 80.0
var _vitals_max_shield: float = 80.0
var _vitals_current_health: float = 100.0
var _vitals_max_health: float = 100.0
var _vitals_shield_type: int = DamageType.Type.MECH
var _vitals_is_recharging: bool = false
var _element_damage_type: int = DamageType.Type.MECH
var _element_supports_toggle: bool = false


func on_vitals_changed(
	current_shield: float,
	max_shield: float,
	current_health: float,
	max_health: float,
	shield_type: int,
	is_recharging: bool,
) -> void:
	_vitals_current_shield = current_shield
	_vitals_max_shield = max_shield
	_vitals_current_health = current_health
	_vitals_max_health = max_health
	_vitals_shield_type = shield_type
	_vitals_is_recharging = is_recharging
	if _vitals_widget != null:
		(
			_vitals_widget
			. set_vitals(
				current_shield,
				max_shield,
				current_health,
				max_health,
				shield_type,
				is_recharging,
			)
		)


func on_element_changed(damage_type: int, supports_toggle: bool) -> void:
	_element_damage_type = damage_type
	_element_supports_toggle = supports_toggle
	if _element_badge != null:
		_element_badge.set_element_state(damage_type, supports_toggle)


func get_vitals_widget() -> VitalsHudWidget:
	return _vitals_widget


func get_element_badge() -> ElementModeBadge:
	return _element_badge
