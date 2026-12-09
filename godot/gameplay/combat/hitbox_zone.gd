class_name HitboxZone
extends StaticBody3D
## Collision zone that forwards projectile/hitscan damage to its CombatTarget.

@export var is_crit: bool = false
@export var damage_multiplier: float = 1.0

var _target: CombatTarget = null


func configure_target(target: CombatTarget) -> void:
	_target = target


func take_hit(base_damage: float, hit_position: Vector3 = Vector3.ZERO) -> Dictionary:
	var result: Dictionary = {
		"accepted": false,
		"damage": 0.0,
		"is_crit": is_crit,
		"killed": false,
		"remaining_health": 0.0,
	}
	if not is_instance_valid(_target) or not _target.is_alive():
		return result
	return _target.apply_hit(base_damage, is_crit, damage_multiplier, hit_position)
