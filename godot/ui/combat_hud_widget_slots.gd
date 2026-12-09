class_name CombatHudWidgetSlots
extends Control
## Wave 2 HUD call-down slots and pending-before-ready state for the vitals
## widget and element badge. Kept in a base class so CombatHud stays within the
## gdlint public-method budget; the inherited API is identical on the HUD.

var _vitals_widget: VitalsHudWidget
var _element_badge: ElementModeBadge
var _ability_stack: AbilityStackWidget
var _blind_flash_overlay: BlindFlashOverlay
var _vitals_current_shield: float = 80.0
var _vitals_max_shield: float = 80.0
var _vitals_current_health: float = 100.0
var _vitals_max_health: float = 100.0
var _vitals_shield_type: int = DamageType.Type.MECH
var _vitals_is_recharging: bool = false
var _element_damage_type: int = DamageType.Type.MECH
var _element_supports_toggle: bool = false
var _barrier_display_name: String = "BARRIER"
var _barrier_key_hint: String = "F / RB"
var _barrier_cooldown_remaining: float = 0.0
var _barrier_cooldown_total: float = 25.0
var _blind_flash_pending: bool = false
var _blind_flash_duration: float = BlindFlashOverlay.DEFAULT_DURATION_SECONDS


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
	if _ability_stack != null:
		_ability_stack.set_barrier_element(damage_type)


func on_barrier_changed(
	display_name: String,
	key_hint: String,
	cooldown_remaining: float,
	cooldown_total: float,
) -> void:
	_barrier_display_name = display_name
	_barrier_key_hint = key_hint
	_barrier_cooldown_remaining = cooldown_remaining
	_barrier_cooldown_total = cooldown_total
	if _ability_stack != null:
		_ability_stack.set_barrier_state(display_name, key_hint, cooldown_remaining, cooldown_total)


func on_blinded(_position: Vector3 = Vector3.ZERO, _radius: float = 0.0) -> void:
	on_blind_flash(BlindFlashOverlay.DEFAULT_DURATION_SECONDS)


func on_blind_flash(duration_seconds: float) -> void:
	_blind_flash_duration = maxf(duration_seconds, 0.001)
	if _blind_flash_overlay != null:
		_blind_flash_overlay.flash(_blind_flash_duration)
	else:
		_blind_flash_pending = true


func get_vitals_widget() -> VitalsHudWidget:
	return _vitals_widget


func get_element_badge() -> ElementModeBadge:
	return _element_badge


func get_ability_stack_widget() -> AbilityStackWidget:
	return _ability_stack


func get_blind_flash_overlay() -> BlindFlashOverlay:
	return _blind_flash_overlay


func _build_blind_flash_overlay() -> void:
	_blind_flash_overlay = BlindFlashOverlay.new()
	_blind_flash_overlay.name = "BlindFlashOverlay"
	add_child(_blind_flash_overlay)
	if _blind_flash_pending:
		_blind_flash_overlay.flash(_blind_flash_duration)
		_blind_flash_pending = false
