class_name AbilityData
extends Resource
## Data-driven definition for a throwable player ability (Step 1.5 frag grenade).

@export var ability_id: StringName = &"frag_grenade"
@export var display_name: String = "FRAG"
@export_range(0.5, 60.0, 0.25) var cooldown_seconds: float = 8.0
@export_range(1.0, 500.0, 1.0) var max_damage: float = 120.0
@export_range(0.5, 20.0, 0.25) var blast_radius: float = 5.5
@export_range(0.1, 10.0, 0.05) var fuse_seconds: float = 1.25
@export_range(1.0, 50.0, 0.5) var throw_speed: float = 19.5
@export_range(0.0, 15.0, 0.25) var upward_boost: float = 3.2
@export_range(0.0, 1.0, 0.05) var bounce_damping: float = 0.45
@export_range(0, 5, 1) var max_bounces: int = 1
@export var detonate_on_target_hit: bool = true
@export var allows_self_damage: bool = false
@export_range(0.0, 2.0, 0.05) var self_damage_scale: float = 0.0
@export var damage_type: int = DamageType.Type.MECH


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if ability_id == &"":
		errors.append("ability_id must not be empty")
	if display_name == "":
		errors.append("display_name must not be empty")
	if cooldown_seconds <= 0.0:
		errors.append("cooldown_seconds must be > 0")
	if max_damage <= 0.0:
		errors.append("max_damage must be > 0")
	if blast_radius <= 0.0:
		errors.append("blast_radius must be > 0")
	if fuse_seconds <= 0.0:
		errors.append("fuse_seconds must be > 0")
	if throw_speed <= 0.0:
		errors.append("throw_speed must be > 0")
	if upward_boost < 0.0:
		errors.append("upward_boost must be >= 0")
	if bounce_damping < 0.0 or bounce_damping > 1.0:
		errors.append("bounce_damping must be between 0.0 and 1.0")
	if max_bounces < 0:
		errors.append("max_bounces must be >= 0")
	if self_damage_scale < 0.0:
		errors.append("self_damage_scale must be >= 0")
	if not DamageType.is_valid(damage_type):
		errors.append("damage_type must be a valid DamageType.Type value")
	return errors
