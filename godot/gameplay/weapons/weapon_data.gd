class_name WeaponData
extends Resource
## Data-driven definition for a firearm in the Combat Gym vertical slice.

@export var weapon_id: StringName = &"hand_cannon_proto"
@export var display_name: String = "Prototype Hand Cannon"
@export_range(1.0, 500.0, 0.5) var damage: float = 45.0
@export_range(0.1, 30.0, 0.1) var fire_rate_rps: float = 2.5
@export_range(1, 200, 1) var mag_size: int = 12
@export_range(0.1, 10.0, 0.05) var reload_seconds: float = 1.4
@export var is_automatic: bool = false
@export_range(0.0, 1.0, 0.05) var aim_assist_strength: float = 1.0
@export var damage_type: int = DamageType.Type.MECH
@export_range(1.0, 5.0, 0.05) var crit_multiplier: float = 1.75
@export var supports_element_toggle: bool = false
@export var alt_damage_type: int = DamageType.Type.DOPPLER
@export var supports_tertiary_element: bool = false
@export var tertiary_damage_type: int = DamageType.Type.DOPPLER
@export_range(0.1, 30.0, 0.1) var alt_fire_rate_rps: float = 7.5
@export_range(0.25, 3.0, 0.05) var alt_damage_scale: float = 1.25
@export_range(0.5, 3.0, 0.05) var alt_spread_scale: float = 1.35
@export var is_camera_gun: bool = false
@export var can_fire: bool = true
@export var has_ammo: bool = true
@export var has_viewmodel: bool = true
@export var has_weapon_hud: bool = true
@export_range(1.0, 8.0, 0.1) var min_zoom: float = 1.0
@export_range(1.0, 8.0, 0.1) var max_zoom: float = 1.0


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if weapon_id == &"":
		errors.append("weapon_id must not be empty")
	if is_camera_gun:
		if can_fire or has_ammo or has_viewmodel or has_weapon_hud:
			errors.append("camera gun cannot fire, carry ammo, or show weapon visuals")
		if damage != 0.0 or mag_size != 0:
			errors.append("camera gun damage and magazine must be zero")
		return errors
	if damage <= 0.0:
		errors.append("damage must be > 0")
	if fire_rate_rps <= 0.0:
		errors.append("fire_rate_rps must be > 0")
	if mag_size <= 0:
		errors.append("mag_size must be > 0")
	if reload_seconds <= 0.0:
		errors.append("reload_seconds must be > 0")
	if aim_assist_strength < 0.0 or aim_assist_strength > 1.0:
		errors.append("aim_assist_strength must be between 0 and 1")
	if not DamageType.is_valid(damage_type):
		errors.append("damage_type must be a valid DamageType.Type value")
	if crit_multiplier < 1.0:
		errors.append("crit_multiplier must be >= 1.0")
	if min_zoom < 1.0 or max_zoom < min_zoom or max_zoom > 8.0:
		errors.append("zoom range must be between 1x and 8x")
	if supports_element_toggle:
		if not DamageType.is_valid(alt_damage_type):
			errors.append("alt_damage_type must be a valid DamageType.Type value")
		if alt_fire_rate_rps <= 0.0:
			errors.append("alt_fire_rate_rps must be > 0")
		if alt_damage_scale <= 0.0:
			errors.append("alt_damage_scale must be > 0")
		if alt_spread_scale <= 0.0:
			errors.append("alt_spread_scale must be > 0")
	if supports_tertiary_element:
		if not supports_element_toggle:
			errors.append("tertiary element requires element cycling")
		if not DamageType.is_valid(tertiary_damage_type):
			errors.append("tertiary_damage_type must be a valid DamageType.Type value")
	return errors
