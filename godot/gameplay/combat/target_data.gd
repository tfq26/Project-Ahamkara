class_name TargetData
extends Resource
## Data-driven tuning for a respawning combat target dummy.

@export var max_health: float = 150.0
@export var crit_multiplier: float = 1.5
@export var respawn_seconds: float = 2.0
@export var hit_flash_seconds: float = 0.1
@export var strafe_distance: float = 0.0
@export var strafe_speed: float = 0.0


func validate() -> PackedStringArray:
	var errors: PackedStringArray = []
	if max_health <= 0.0:
		errors.append("max_health must be > 0")
	if crit_multiplier < 1.0:
		errors.append("crit_multiplier must be >= 1")
	if respawn_seconds < 0.0:
		errors.append("respawn_seconds must be >= 0")
	if hit_flash_seconds < 0.0:
		errors.append("hit_flash_seconds must be >= 0")
	if strafe_distance < 0.0:
		errors.append("strafe_distance must be >= 0")
	if strafe_speed < 0.0:
		errors.append("strafe_speed must be >= 0")
	return errors
