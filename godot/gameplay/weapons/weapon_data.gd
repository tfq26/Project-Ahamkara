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


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if weapon_id == &"":
		errors.append("weapon_id must not be empty")
	if damage <= 0.0:
		errors.append("damage must be > 0")
	if fire_rate_rps <= 0.0:
		errors.append("fire_rate_rps must be > 0")
	if mag_size <= 0:
		errors.append("mag_size must be > 0")
	if reload_seconds <= 0.0:
		errors.append("reload_seconds must be > 0")
	return errors
